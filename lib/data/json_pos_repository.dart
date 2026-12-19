import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'pos_repository.dart';

const posCollections = <String>[
  'users',
  'products',
  'categories',
  'brands',
  'suppliers',
  'stock_movements',
  'sales',
  'sale_items',
  'expenses',
  'settings',
  'photos',
];

class JsonPosRepository implements PosRepository {
  JsonPosRepository._(this._storage, this._database);

  static const schemaVersion = 1;

  final JsonStorage _storage;
  Map<String, Object?> _database;
  Future<void> _writeTail = Future<void>.value();

  static Future<JsonPosRepository> open(JsonStorage storage) async {
    late final Map<String, Object?> database;
    final storedJson = await storage.read();
    if (storedJson != null) {
      final decoded = jsonDecode(storedJson);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('POS database must be a JSON object.');
      }
      database = _validateAndNormalize(decoded);
    } else {
      database = _emptyDatabase();
      await storage.write(jsonEncode(database));
    }

    return JsonPosRepository._(storage, database);
  }

  int get revision => _database['revision'] as int;

  @override
  Future<List<PosDocument>> list(String collection) async {
    await _writeTail;
    final documents = _documents(collection);
    return documents.map(_copyDocument).toList(growable: false);
  }

  @override
  Future<PosDocument?> findById(String collection, String id) async {
    await _writeTail;
    for (final document in _documents(collection)) {
      if (document['_id'] == id) return _copyDocument(document);
    }
    return null;
  }

  @override
  Future<void> save(String collection, PosDocument document) {
    final id = document['_id'];
    if (id is! String || id.trim().isEmpty) {
      throw ArgumentError.value(id, '_id', 'A non-empty string is required.');
    }

    return _enqueue(() async {
      final before = _copyDatabase(_database);
      final collections = _collections;
      final documents = _documents(collection);
      final index = documents.indexWhere((item) => item['_id'] == id);
      final copied = _copyDocument(document);
      if (index < 0) {
        documents.add(copied);
      } else {
        documents[index] = copied;
      }
      collections[collection] = documents;
      _database['revision'] = revision + 1;

      try {
        await _persist();
      } catch (_) {
        _database = before;
        rethrow;
      }
    });
  }

  @override
  Future<bool> delete(String collection, String id) {
    return _enqueue(() async {
      final documents = _documents(collection);
      final index = documents.indexWhere((item) => item['_id'] == id);
      if (index < 0) return false;

      final before = _copyDatabase(_database);
      documents.removeAt(index);
      _collections[collection] = documents;
      _database['revision'] = revision + 1;
      try {
        await _persist();
      } catch (_) {
        _database = before;
        rethrow;
      }
      return true;
    });
  }

  @override
  Future<void> applyChanges({
    Map<String, List<PosDocument>> upserts = const {},
    Map<String, List<String>> deletions = const {},
  }) {
    return _enqueue(() async {
      final before = _copyDatabase(_database);
      try {
        for (final entry in upserts.entries) {
          final documents = _documents(entry.key);
          for (final document in entry.value) {
            final id = document['_id'];
            if (id is! String || id.trim().isEmpty) {
              throw ArgumentError.value(
                id,
                '_id',
                'A non-empty string is required.',
              );
            }
            final index = documents.indexWhere((item) => item['_id'] == id);
            final copied = _copyDocument(document);
            if (index < 0) {
              documents.add(copied);
            } else {
              documents[index] = copied;
            }
          }
          _collections[entry.key] = documents;
        }
        for (final entry in deletions.entries) {
          final documents = _documents(entry.key);
          for (final id in entry.value) {
            documents.removeWhere((item) => item['_id'] == id);
          }
          _collections[entry.key] = documents;
        }
        _database['revision'] = revision + 1;
        await _persist();
      } catch (_) {
        _database = before;
        rethrow;
      }
    });
  }

  Future<String> exportJson() async {
    await _writeTail;
    return jsonEncode(_database);
  }

  List<PosDocument> _documents(String collection) {
    final value = _collections[collection];
    if (value == null) return <PosDocument>[];
    if (value is! List) {
      throw FormatException('Collection "$collection" is not a JSON array.');
    }
    return value.map((item) {
      if (item is! Map<String, dynamic>) {
        throw FormatException(
          'Collection "$collection" contains a non-document value.',
        );
      }
      return Map<String, Object?>.from(item);
    }).toList();
  }

  Map<String, Object?> get _collections =>
      _database['collections'] as Map<String, Object?>;

  Future<void> _persist() => _storage.write(jsonEncode(_database));

  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final result = Completer<T>();
    _writeTail = _writeTail.then((_) async {
      try {
        result.complete(await operation());
      } catch (error, stackTrace) {
        result.completeError(error, stackTrace);
      }
    });
    return result.future;
  }

  static Map<String, Object?> _emptyDatabase() => {
    'schemaVersion': schemaVersion,
    'revision': 0,
    'collections': {
      for (final collection in posCollections) collection: <PosDocument>[],
    },
  };

  static Map<String, Object?> _validateAndNormalize(
    Map<String, dynamic> input,
  ) {
    final version = input['schemaVersion'];
    if (version != schemaVersion) {
      throw FormatException(
        'Unsupported POS JSON schema version: $version '
        '(expected $schemaVersion).',
      );
    }

    final rawCollections = input['collections'];
    if (rawCollections is! Map<String, dynamic>) {
      throw const FormatException('POS database has no collections object.');
    }

    final collections = <String, Object?>{
      for (final name in posCollections) name: <PosDocument>[],
    };
    for (final entry in rawCollections.entries) {
      if (entry.value is! List) {
        throw FormatException('Collection "${entry.key}" must be an array.');
      }
      final documents = <PosDocument>[];
      for (final value in entry.value as List) {
        if (value is! Map<String, dynamic> || value['_id'] is! String) {
          throw FormatException(
            'Collection "${entry.key}" contains an invalid document.',
          );
        }
        documents.add(Map<String, Object?>.from(value));
      }
      collections[entry.key] = documents;
    }

    final revisionValue = input['revision'];
    return {
      'schemaVersion': schemaVersion,
      'revision': revisionValue is int ? revisionValue : 0,
      'collections': collections,
    };
  }

  static PosDocument _copyDocument(PosDocument document) =>
      Map<String, Object?>.from(
        jsonDecode(jsonEncode(document)) as Map<String, dynamic>,
      );

  static Map<String, Object?> _copyDatabase(Map<String, Object?> database) =>
      Map<String, Object?>.from(
        jsonDecode(jsonEncode(database)) as Map<String, dynamic>,
      );
}

String newDocumentId() {
  final random = Random.secure();
  final suffix = List<int>.generate(
    12,
    (_) => random.nextInt(256),
  ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}-$suffix';
}
