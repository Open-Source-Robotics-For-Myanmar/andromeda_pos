import 'dart:convert';
import 'dart:io';

import 'package:andromeda_pos/auth/local_auth_service.dart';
import 'package:andromeda_pos/data/backup_files_io.dart';
import 'package:andromeda_pos/data/backup_service.dart';
import 'package:andromeda_pos/data/file_json_storage.dart';
import 'package:andromeda_pos/data/json_pos_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

class _FailingStorage extends MemoryJsonStorage {
  bool fail = false;
  @override
  Future<void> write(String json) async {
    if (fail) throw const FileSystemException('Full disk');
    await super.write(json);
  }
}

void main() {
  late Directory root;
  late LocalBackupFiles files;
  late FileJsonStorage db;
  late JsonPosRepository repository;
  late BackupService service;
  late DateTime now;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pos-backup-test-');
    files = LocalBackupFiles(directory: '${root.path}/json_backup');
    now = DateTime(2026, 12, 19, 9, 30);
    db = FileJsonStorage(File('${root.path}/pos_data.json'));
    repository = await JsonPosRepository.open(db);
    service = BackupService(
      repository,
      files,
      MemoryJsonStorage(),
      now: () => now,
    );
  });

  tearDown(() async {
    service.dispose();
    await root.delete(recursive: true);
  });

  test(
    'legacy backups stay readable while new files go to persistent storage',
    () async {
      final oldName = await files.write('old', now);
      final current = LocalBackupFiles(
        directory: '${root.path}/data/json_backup',
        legacyDirectory: '${root.path}/json_backup',
      );
      final newName = await current.write(
        'new',
        now.add(const Duration(days: 1)),
      );
      expect(await current.list(), [newName, oldName]);
      expect(await current.read(oldName), 'old');
      expect(await current.read(newName), 'new');
      expect(await files.list(), [oldName]);
    },
  );

  test(
    'a database with accounts cannot be replaced by a setup-only backup',
    () async {
      await service.backupNow();
      final empty = service.lastFile!;
      await repository.save('users', {
        '_id': 'admin',
        'role': 'admin',
        'name': 'Owner',
        'email': 'owner@example.com',
      });
      final current = await repository.exportJson();
      await service.restore(empty);
      expect(service.error, contains('owner'));
      expect(await db.read(), current);
      expect(await files.list(), [empty]);
    },
  );

  test(
    'timestamped backups restore accounts and records with a safety copy',
    () async {
      await LocalAuthService(repository).createFirstAdmin(
        name: 'Owner',
        email: 'owner@shop.com',
        password: 'pw-example',
      );
      await repository.save('products', {'_id': 'p', 'name': 'Tea'});
      await service.backupNow();
      expect(service.error, isNull);
      final original = (await files.list()).single;
      expect(original, startsWith('pos_2026-12-19_09-30-00'));
      expect(original, endsWith('.json'));
      expect(
        (await File('${root.path}/json_backup/$original').stat()).mode & 0x3f,
        0,
      );
      await repository.save('products', {'_id': 'p', 'name': 'Coffee'});
      final before = await repository.exportJson();
      await service.restore(original);
      expect(service.error, isNull);
      expect(await files.list(), hasLength(2));
      expect(await files.read(service.lastFile!), before);
      expect((await repository.list('products')).single['name'], 'Tea');
      final reopened = await JsonPosRepository.open(db);
      expect(await reopened.exportJson(), await files.read(original));
      expect(
        (await LocalAuthService(
          reopened,
        ).signIn(email: 'owner@shop.com', password: 'pw-example')).isAdmin,
        isTrue,
      );
    },
  );

  test(
    'malformed, incomplete or unsafe backups do not replace live data',
    () async {
      await repository.save('products', {'_id': 'p', 'name': 'Tea'});
      final before = await repository.exportJson();
      final duplicate = jsonDecode(before);
      duplicate['collections']['products'].add({'_id': 'p'});
      for (final invalid in [
        '{',
        '{}',
        '{"schemaVersion":1,"revision":1,"collections":{}}',
        jsonEncode(duplicate),
      ]) {
        final name = await files.write(invalid, now);
        await service.restore(name);
        expect(service.error, isNotNull);
        expect(await db.read(), before);
        expect(await repository.exportJson(), before);
      }
      final folder = '${root.path}/json_backup';
      await Link('$folder/link.json').create(db.file.path);
      await File('$folder/unfinished.tmp').create();
      expect(await files.list(), hasLength(4));
      await expectLater(files.read('../pos_data.json'), throwsFormatException);
      await expectLater(
        files.read('link.json'),
        throwsA(isA<FileSystemException>()),
      );
    },
  );

  test(
    'restore does not publish changes on database or safety-copy failure',
    () async {
      final storage = _FailingStorage();
      final repo = await JsonPosRepository.open(storage);
      final old = await repo.exportJson();
      await repo.save('products', {'_id': 'p', 'name': 'Tea'});
      final current = await repo.exportJson();
      await expectLater(
        repo.restoreJson(
          old,
          saveCurrent: (_) async => throw StateError('disk full'),
        ),
        throwsStateError,
      );
      expect(await repo.exportJson(), current);
      storage.fail = true;
      await expectLater(
        repo.restoreJson(
          old,
          saveCurrent: (json) async {
            expect(json, current);
          },
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(await repo.exportJson(), current);
      expect(storage.value, current);
    },
  );

  test(
    'missed daily schedule is caught up only once across restarts',
    () async {
      final schedule = FileJsonStorage(
        File('${root.path}/backup_schedule.json'),
      );
      Future<BackupService> restart() async {
        final next = BackupService(repository, files, schedule, now: () => now);
        addTearDown(next.dispose);
        await next.start();
        return next;
      }

      final first = await restart();
      await first.schedule(enabled: true, minutes: 10 * 60 + 15);
      expect(first.nextBackup, DateTime(2026, 12, 19, 10, 15));
      now = DateTime(2026, 12, 21, 11);
      final restarted = await restart();
      expect(restarted.nextBackup, DateTime(2026, 12, 22, 10, 15));
      expect(await files.list(), hasLength(1));
      final again = await restart();
      expect(await files.list(), hasLength(1));
      await again.schedule(enabled: false, minutes: again.minutes);
      now = DateTime(2027, 1, 1);
      expect((await restart()).nextBackup, isNull);
      expect(await files.list(), hasLength(1));
    },
  );
}
