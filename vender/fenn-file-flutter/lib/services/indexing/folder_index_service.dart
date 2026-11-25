import '../../models/fs_entry.dart';
import '../../persistence/fenn_db/fenn_database.dart';

class FolderIndexService {
  FolderIndexService({FennDatabaseManager? manager})
    : _manager = manager ?? FennDatabaseManager.instance;

  final FennDatabaseManager _manager;

  Future<void> indexFolder({
    required String folderPath,
    required List<FsEntry> entries,
  }) async {
    final db = await _manager.open(folderPath);
    final indexedAtMs = DateTime.now().millisecondsSinceEpoch;
    final filtered = entries
        .where((entry) => entry.name != FennDatabase.fennDirName)
        .toList(growable: false);
    final rows = filtered
        .map((entry) => FileIndexRow.fromFsEntry(entry, indexedAtMs))
        .toList(growable: false);

    await db.syncFileIndexIncremental(rows);
    await db.upsertSummary(_buildSummary(filtered), indexedAtMs);
  }

  FolderSummarySnapshot _buildSummary(List<FsEntry> entries) {
    var fileCount = 0;
    var directoryCount = 0;
    var totalFileSize = 0;
    final extCount = <String, int>{};

    for (final entry in entries) {
      if (entry.isDirectory) {
        directoryCount += 1;
        continue;
      }
      fileCount += 1;
      totalFileSize += entry.size;
      final ext = FileIndexRow.fromFsEntry(entry, 0).ext;
      if (ext.isNotEmpty) {
        extCount.update(ext, (value) => value + 1, ifAbsent: () => 1);
      }
    }

    final topExtensions = extCount.entries.toList()
      ..sort((a, b) {
        if (a.value != b.value) {
          return b.value.compareTo(a.value);
        }
        return a.key.compareTo(b.key);
      });

    final topExtText = topExtensions
        .take(5)
        .map((entry) => '${entry.key}:${entry.value}')
        .join(',');

    return FolderSummarySnapshot(
      fileCount: fileCount,
      directoryCount: directoryCount,
      totalFileSize: totalFileSize,
      topExtensions: topExtText,
    );
  }
}
