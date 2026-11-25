import '../../persistence/fenn_db/fenn_database.dart';

class IndexQueryService {
  IndexQueryService({FennDatabaseManager? manager})
    : _manager = manager ?? FennDatabaseManager.instance;

  final FennDatabaseManager _manager;

  Future<List<FileIndexRow>> queryFolder({
    required String folderPath,
    FileIndexQuery query = const FileIndexQuery(),
  }) async {
    final db = await _manager.open(folderPath);
    return db.queryFiles(query);
  }
}
