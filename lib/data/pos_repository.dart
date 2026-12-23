typedef PosDocument = Map<String, Object?>;

abstract interface class JsonStorage {
  Future<String?> read();

  Future<void> write(String json);
}

abstract interface class PosRepository {
  Future<List<PosDocument>> list(String collection);

  Future<PosDocument?> findById(String collection, String id);

  Future<void> save(String collection, PosDocument document);

  Future<bool> delete(String collection, String id);

  /// Applies a group of upserts and deletions with a single durable write.
  Future<void> applyChanges({
    Map<String, List<PosDocument>> upserts = const {},
    Map<String, List<String>> deletions = const {},
  });

  /// Clears every collection while retaining the specified administrator.
  Future<void> factoryResetKeepingAdmin(String adminUserId);
}
