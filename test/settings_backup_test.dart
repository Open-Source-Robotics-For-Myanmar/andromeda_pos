import 'package:andromeda_pos/auth/local_auth_service.dart';
import 'package:andromeda_pos/data/backup_service.dart';
import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/screens/settings_page.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:andromeda_pos/widgets/floating_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

class _Files implements BackupFiles {
  final contents = <String, String>{};
  @override
  Future<List<String>> list() async => contents.keys.toList();
  @override
  Future<String> read(String name) async => contents[name]!;
  @override
  Future<String> write(String json, DateTime timestamp) async {
    final name = 'backup-${contents.length}.json';
    contents[name] = json;
    return name;
  }
}

void main() {
  testWidgets(
    'settings toggle persists and disables the keyboard after a restart',
    (tester) async {
      final preferences = MemoryJsonStorage();
      final repo = await createMemoryRepository();
      Future<void> open() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildPosTheme(),
            builder: (context, child) =>
                FloatingKeyboardHost(preferences: preferences, child: child!),
            home: Scaffold(
              body: SettingsPage(
                service: PosService(repo, userId: '1', userName: 'Owner'),
                authService: LocalAuthService(repo),
                currentUser: const LocalUser(
                  id: '1',
                  name: 'Owner',
                  email: 'owner@example.com',
                  role: 'admin',
                ),
                onRestored: () {},
                onDataChanged: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await open();
      final field = find.byKey(const Key('setting-name'));
      final toggle = find.byKey(const Key('keyboard-enabled'));
      final panel = find.byKey(const Key('floating-keyboard'));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await open();
      await tester.showKeyboard(field);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.showKeyboard(field);
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
    },
  );

  testWidgets('manual backup, schedule, cancellation and confirmed restore', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = await createMemoryRepository();
    final files = _Files();
    var now = DateTime(2026, 12, 19, 17, 59, 50);
    final service = BackupService(
      repo,
      files,
      MemoryJsonStorage(),
      now: () => now,
    );
    var restored = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        home: Scaffold(
          body: SettingsPage(
            backups: service,
            service: PosService(repo, userId: '1', userName: 'Owner'),
            authService: LocalAuthService(repo),
            currentUser: const LocalUser(
              id: '1',
              name: 'Owner',
              email: 'owner@example.com',
              role: 'admin',
            ),
            onRestored: () {
              restored = true;
            },
            onDataChanged: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.byKey(const Key('backup-now')));
    expect(files.contents, hasLength(1));
    final daily = find.byKey(const Key('backup-daily'));
    await tap(daily);
    await tap(find.text('OK'));
    expect(service.nextBackup, DateTime(2026, 12, 19, 18));
    now = DateTime(2026, 12, 19, 18);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(files.contents, hasLength(2));
    expect(service.nextBackup, DateTime(2026, 12, 20, 18));
    await tap(daily);
    expect(service.nextBackup, isNull);
    await repo.save('products', {'_id': 'p', 'name': 'Tea'});
    final restore = find.byKey(const Key('restore-database'));
    await tap(restore);
    await tap(find.text('backup-0.json'));
    await tap(find.text('Cancel'));
    expect(await repo.list('products'), hasLength(1));
    await tap(restore);
    await tap(find.text('backup-0.json'));
    await tap(find.text('Restore'));
    expect(restored, isTrue);
    expect(files.contents, hasLength(3));
    expect(await repo.list('products'), isEmpty);
    service.dispose();
  });
}
