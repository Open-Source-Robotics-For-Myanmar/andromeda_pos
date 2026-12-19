import 'dart:convert';
import 'dart:io';

import 'package:andromeda_pos/data/file_json_storage.dart';
import 'package:andromeda_pos/data/json_pos_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('JsonPosRepository', () {
    late Directory directory;
    late File databaseFile;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('andromeda-pos-test-');
      databaseFile = File('${directory.path}/store/pos_data.json');
    });

    tearDown(() async {
      await directory.delete(recursive: true);
    });

    test(
      'creates a versioned database and persists document changes',
      () async {
        var repository = await JsonPosRepository.open(
          FileJsonStorage(databaseFile),
        );
        expect(repository.revision, 0);
        expect(await repository.list('products'), isEmpty);

        await repository.save('products', {
          '_id': 'product-1',
          'name': 'Tea',
          'salePriceMinor': 1500,
          'categories': ['hot-drinks'],
        });
        expect(repository.revision, 1);

        final detached = (await repository.list('products')).single;
        (detached['categories']! as List<Object?>).add('mutated-copy');
        expect(
          (await repository.findById('products', 'product-1'))!['categories'],
          ['hot-drinks'],
        );

        repository = await JsonPosRepository.open(
          FileJsonStorage(databaseFile),
        );
        expect((await repository.list('products')).single['name'], 'Tea');
        expect(repository.revision, 1);

        expect(await repository.delete('products', 'product-1'), isTrue);
        expect(await repository.delete('products', 'product-1'), isFalse);
        expect(await repository.list('products'), isEmpty);
      },
    );

    test('exports Mongo-friendly collection documents as JSON', () async {
      final repository = await JsonPosRepository.open(
        FileJsonStorage(databaseFile),
      );
      await repository.save('categories', {
        '_id': 'category-1',
        'name': 'Drinks',
      });

      final backup =
          jsonDecode(await repository.exportJson()) as Map<String, dynamic>;
      expect(backup['schemaVersion'], JsonPosRepository.schemaVersion);
      expect((backup['collections'] as Map<String, dynamic>)['categories'], [
        {'_id': 'category-1', 'name': 'Drinks'},
      ]);
    });

    test('rejects unsupported database schema versions', () async {
      await databaseFile.parent.create(recursive: true);
      await databaseFile.writeAsString(
        jsonEncode({'schemaVersion': 999, 'collections': {}}),
      );

      expect(
        () => JsonPosRepository.open(FileJsonStorage(databaseFile)),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
