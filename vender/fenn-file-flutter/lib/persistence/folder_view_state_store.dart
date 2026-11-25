import 'dart:convert';
import 'dart:io';

import '../models/enums.dart';
import 'fenn_db/fenn_database.dart';

class FolderViewStateSnapshot {
  const FolderViewStateSnapshot({
    required this.viewMode,
    required this.listSortColumn,
    required this.listSortAscending,
  });

  final FolderViewMode viewMode;
  final FolderListSortColumn listSortColumn;
  final bool listSortAscending;
}

class FolderViewStateStore {
  static const String _fileName = 'folder_view_state.json';

  Future<FolderViewStateSnapshot?> read(String folderPath) async {
    try {
      final file = File(_filePathFor(folderPath));
      if (!await file.exists()) {
        return null;
      }
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map<String, dynamic>) {
        return null;
      }
      return FolderViewStateSnapshot(
        viewMode: _viewModeFromName(raw['viewMode'] as String?),
        listSortColumn: _sortColumnFromName(raw['listSortColumn'] as String?),
        listSortAscending: raw['listSortAscending'] is bool
            ? raw['listSortAscending'] as bool
            : true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> write({
    required String folderPath,
    required FolderViewStateSnapshot snapshot,
  }) async {
    try {
      final directory = FennDatabase.metadataDirectoryForFolder(
        folderPath,
        createIfMissing: true,
      );
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      final file = File(_filePathFor(folderPath));
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(<String, Object>{
          'viewMode': snapshot.viewMode.name,
          'listSortColumn': snapshot.listSortColumn.name,
          'listSortAscending': snapshot.listSortAscending,
        }),
      );
    } catch (_) {
      // Ignore persistence failures to avoid breaking navigation.
    }
  }

  String _filePathFor(String folderPath) {
    final metadataDir = FennDatabase.metadataDirectoryForFolder(folderPath);
    return '${metadataDir.path}${Platform.pathSeparator}$_fileName';
  }

  FolderViewMode _viewModeFromName(String? raw) {
    return FolderViewMode.values.firstWhere(
      (value) => value.name == raw,
      orElse: () => FolderViewMode.list,
    );
  }

  FolderListSortColumn _sortColumnFromName(String? raw) {
    return FolderListSortColumn.values.firstWhere(
      (value) => value.name == raw,
      orElse: () => FolderListSortColumn.name,
    );
  }
}
