import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:fenn_files/persistence/fenn_db/fenn_database.dart';
import 'package:fenn_files/persistence/folder_view_state_store.dart';
import 'package:fenn_files/models/enums.dart';

void main() {
  test('metadata directory uses local .fenn for writable folders', () async {
    final folder = await Directory.systemTemp.createTemp('fenn-db-local-');

    try {
      final metadataDir = FennDatabase.metadataDirectoryForFolder(
        folder.path,
        createIfMissing: true,
      );

      expect(
        metadataDir.path,
        FennDatabase.localMetadataDirectoryPath(folder.path),
      );
      expect(await metadataDir.exists(), isTrue);
    } finally {
      if (folder.existsSync()) {
        await folder.delete(recursive: true);
      }
    }
  });

  test(
    'metadata directory falls back when local .fenn cannot be created',
    () async {
      const folderPath = '/dev/null';
      final fallbackDir = Directory(
        FennDatabase.fallbackMetadataDirectoryPath(folderPath),
      );

      try {
        final metadataDir = FennDatabase.metadataDirectoryForFolder(
          folderPath,
          createIfMissing: true,
        );

        expect(
          metadataDir.path,
          FennDatabase.fallbackMetadataDirectoryPath(folderPath),
        );
        expect(
          metadataDir.path,
          isNot(FennDatabase.localMetadataDirectoryPath(folderPath)),
        );
        expect(await fallbackDir.exists(), isTrue);
      } finally {
        if (fallbackDir.existsSync()) {
          await fallbackDir.delete(recursive: true);
        }
      }
    },
  );

  test(
    'folder view state store reads from fallback metadata directory',
    () async {
      const folderPath = '/dev/null';
      final store = FolderViewStateStore();
      final fallbackDir = Directory(
        FennDatabase.fallbackMetadataDirectoryPath(folderPath),
      );

      try {
        if (!fallbackDir.existsSync()) {
          await fallbackDir.create(recursive: true);
        }
        final stateFile = File('${fallbackDir.path}/folder_view_state.json');
        await stateFile.writeAsString(
          '{"viewMode":"grid","listSortColumn":"size","listSortAscending":false}',
        );

        final snapshot = await store.read(folderPath);

        expect(snapshot, isNotNull);
        expect(snapshot!.viewMode, FolderViewMode.grid);
        expect(snapshot.listSortColumn, FolderListSortColumn.size);
        expect(snapshot.listSortAscending, isFalse);
      } finally {
        if (fallbackDir.existsSync()) {
          await fallbackDir.delete(recursive: true);
        }
      }
    },
  );
}
