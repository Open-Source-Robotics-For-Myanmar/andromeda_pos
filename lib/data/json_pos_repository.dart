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

  @override
  Future<void> factoryResetKeepingAdmin(String adminUserId) {
    return _enqueue(() async {
      final before = _copyDatabase(_database);
      try {
        final users = _documents('users');
        final admin = users.where((user) => user['_id'] == adminUserId);
        if (admin.length != 1 ||
            admin.single['role'] != 'admin' ||
            admin.single['active'] == false) {
          throw StateError('An active administrator is required for reset.');
        }

        final collections = <String, Object?>{
          for (final name in _collections.keys) name: <PosDocument>[],
        };
        for (final name in posCollections) {
          collections.putIfAbsent(name, () => <PosDocument>[]);
        }
        collections['users'] = [_copyDocument(admin.single)];
        _database['collections'] = collections;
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

  /// Serialize the safety copy and replacement with the normal write queue.
  /// Publish the new state only after the storage write has succeeded.
  Future<void> restoreJson(
    String source, {
    required Future<void> Function(String current) saveCurrent,
  }) => _enqueue(() async {
    final input = jsonDecode(source);
    if (input is! Map<String, dynamic>) {
      throw const FormatException('Expected a POS database.');
    }
    final restored = _validateAndNormalize(input);
    final collections = input['collections'] as Map<String, dynamic>;
    if (!posCollections.every(collections.containsKey) ||
        input['revision'] is! int) {
      throw const FormatException('Incomplete POS database.');
    }
    for (final entry in collections.entries) {
      final ids = <String>{};
      for (final document in entry.value as List) {
        final id = document['_id'] as String;
        if (id.trim().isEmpty || !ids.add(id)) {
          throw FormatException('Invalid or duplicate ID in ${entry.key}.');
        }
      }
    }
    final users = (collections['users'] as List).cast<PosDocument>();
    if (users.any(
      (user) =>
          user['email'] is! String ||
          user['name'] is! String ||
          user['role'] is! String,
    )) {
      throw const FormatException('Invalid user details in backup.');
    }
    if ((_documents('users').isNotEmpty || users.isNotEmpty) &&
        !users.any(_hasOwnerCredentials)) {
      throw const FormatException('Backup has no active owner account.');
    }
    final replacement = jsonEncode(restored);
    await saveCurrent(jsonEncode(_database));
    await _storage.write(replacement);
    _database = restored;
  });

  static bool _hasOwnerCredentials(PosDocument user) {
    final password = user['password'];
    if (user['role'] != 'admin' ||
        user['active'] == false ||
        (user['email'] as String).trim().isEmpty ||
        password is! Map ||
        password['salt'] is! String ||
        password['hash'] is! String) {
      return false;
    }
    return base64Decode(password['salt']).isNotEmpty &&
        base64Decode(password['hash']).length == 32;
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
