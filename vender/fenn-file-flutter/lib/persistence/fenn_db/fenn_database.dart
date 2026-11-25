import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../../models/fs_entry.dart';

part 'fenn_database.g.dart';

class FolderSummarySnapshot {
  const FolderSummarySnapshot({
    required this.fileCount,
    required this.directoryCount,
    required this.totalFileSize,
    required this.topExtensions,
  });

  final int fileCount;
  final int directoryCount;
  final int totalFileSize;
  final String topExtensions;
}

class FileIndexRow {
  const FileIndexRow({
    required this.path,
    required this.name,
    required this.ext,
    required this.isDirectory,
    required this.size,
    required this.mtimeMs,
    required this.indexedAtMs,
  });

  final String path;
  final String name;
  final String ext;
  final bool isDirectory;
  final int size;
  final int mtimeMs;
  final int indexedAtMs;

  factory FileIndexRow.fromFsEntry(FsEntry entry, int indexedAtMs) {
    final ext = _extensionOf(entry.name);
    return FileIndexRow(
      path: entry.path,
      name: entry.name,
      ext: ext,
      isDirectory: entry.isDirectory,
      size: entry.size,
      mtimeMs: entry.updatedAt.millisecondsSinceEpoch,
      indexedAtMs: indexedAtMs,
    );
  }

  static String _extensionOf(String fileName) {
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex <= 0 || dotIndex >= fileName.length - 1) {
      return '';
    }
    return fileName.substring(dotIndex + 1).toLowerCase();
  }
}

class FileIndexQuery {
  const FileIndexQuery({
    this.nameContains,
    this.extEquals,
    this.isDirectory,
    this.minSize,
    this.maxSize,
    this.minMtimeMs,
    this.maxMtimeMs,
    this.limit = 200,
    this.offset = 0,
    this.orderByMtimeDesc = true,
  });

  final String? nameContains;
  final String? extEquals;
  final bool? isDirectory;
  final int? minSize;
  final int? maxSize;
  final int? minMtimeMs;
  final int? maxMtimeMs;
  final int limit;
  final int offset;
  final bool orderByMtimeDesc;
}

class MetaEntries extends Table {
  TextColumn get key => text()();

  TextColumn get value => text()();

  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{key};
}

class FilesEntries extends Table {
  TextColumn get path => text()();

  TextColumn get name => text()();

  TextColumn get ext => text()();

  BoolColumn get isDirectory => boolean()();

  IntColumn get size => integer()();

  IntColumn get mtimeMs => integer()();

  IntColumn get indexedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{path};
}

class FolderSummaryEntries extends Table {
  IntColumn get id => integer()();

  IntColumn get fileCount => integer()();

  IntColumn get directoryCount => integer()();

  IntColumn get totalFileSize => integer()();

  TextColumn get topExtensions => text()();

  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

class OpsEntries extends Table {
  TextColumn get opId => text()();

  IntColumn get tsMs => integer()();

  TextColumn get actor => text()();

  TextColumn get action => text()();

  TextColumn get targetPath => text()();

  TextColumn get fromPath => text().nullable()();

  TextColumn get toPath => text().nullable()();

  TextColumn get status => text()();

  TextColumn get errorCode => text().nullable()();

  TextColumn get detail => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{opId};
}

@DriftDatabase(
  tables: <Type>[MetaEntries, FilesEntries, FolderSummaryEntries, OpsEntries],
)
class FennDriftDatabase extends _$FennDriftDatabase {
  FennDriftDatabase({required this.folderPath, required this.dbPath})
    : super(_openConnection(dbPath));

  final String folderPath;
  final String dbPath;

  static QueryExecutor _openConnection(String dbPath) {
    return NativeDatabase(
      File(dbPath),
      setup: (database) {
        database.execute('PRAGMA journal_mode = WAL;');
        database.execute('PRAGMA synchronous = NORMAL;');
        database.execute('PRAGMA foreign_keys = ON;');
      },
    );
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_files_mtime ON files_entries(mtime_ms);',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_ops_ts ON ops_entries(ts_ms);',
      );
    },
    onUpgrade: (Migrator m, int from, int to) async {},
  );
}

class FennDatabase {
  FennDatabase._(this.folderPath, this.dbPath, this._db);

  final String folderPath;
  final String dbPath;
  final FennDriftDatabase _db;

  static const String fennDirName = '.fenn';
  static const String _fallbackRootDirName = 'folders';

  static String normalizeFolderPath(String folderPath) {
    final absolute = Directory(folderPath).absolute.path;
    try {
      return Directory(absolute).resolveSymbolicLinksSync();
    } on FileSystemException {
      return absolute;
    }
  }

  static Future<FennDatabase> openForFolder(String folderPath) async {
    final normalizedFolderPath = normalizeFolderPath(folderPath);
    final fennDir = metadataDirectoryForFolder(
      normalizedFolderPath,
      createIfMissing: true,
    );
    final dbPath = '${fennDir.path}${Platform.pathSeparator}fenn.db';
    final db = FennDriftDatabase(
      folderPath: normalizedFolderPath,
      dbPath: dbPath,
    );
    await db.customSelect('SELECT 1;').get();
    await db._upsertMeta('schema_version', '1');
    return FennDatabase._(normalizedFolderPath, dbPath, db);
  }

  static Directory metadataDirectoryForFolder(
    String folderPath, {
    bool createIfMissing = false,
  }) {
    final localDir = Directory(_localMetadataDirectoryPath(folderPath));
    if (_ensureDirectory(localDir, createIfMissing: createIfMissing)) {
      return localDir;
    }

    final fallbackDir = Directory(_fallbackMetadataDirectoryPath(folderPath));
    if (_ensureDirectory(fallbackDir, createIfMissing: createIfMissing)) {
      return fallbackDir;
    }

    return localDir;
  }

  static String localMetadataDirectoryPath(String folderPath) {
    return _localMetadataDirectoryPath(folderPath);
  }

  static String fallbackMetadataDirectoryPath(String folderPath) {
    return _fallbackMetadataDirectoryPath(folderPath);
  }

  static bool _ensureDirectory(
    Directory directory, {
    required bool createIfMissing,
  }) {
    try {
      if (directory.existsSync()) {
        return true;
      }
      if (!createIfMissing) {
        return false;
      }
      directory.createSync(recursive: true);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  static String _localMetadataDirectoryPath(String folderPath) {
    return '$folderPath${Platform.pathSeparator}$fennDirName';
  }

  static String _fallbackMetadataDirectoryPath(String folderPath) {
    final encodedPath = base64Url.encode(utf8.encode(folderPath));
    final root = _fallbackMetadataRootPath();
    return '$root${Platform.pathSeparator}$encodedPath';
  }

  static String _fallbackMetadataRootPath() {
    final home = _userHomePath();
    return '$home${Platform.pathSeparator}$fennDirName'
        '${Platform.pathSeparator}$_fallbackRootDirName';
  }

  static String _userHomePath() {
    if (Platform.isWindows) {
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null && userProfile.isNotEmpty) {
        return userProfile;
      }
      final drive = Platform.environment['HOMEDRIVE'] ?? '';
      final path = Platform.environment['HOMEPATH'] ?? '';
      final fallback = '$drive$path';
      if (fallback.isNotEmpty) {
        return fallback;
      }
    }

    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      if (Platform.isMacOS &&
          home.contains('/Library/Containers/') &&
          home.contains('/Data')) {
        final user =
            Platform.environment['LOGNAME'] ??
            Platform.environment['USER'] ??
            Platform.environment['USERNAME'];
        if (user != null && user.isNotEmpty) {
          final realHome = '/Users/$user';
          if (Directory(realHome).existsSync()) {
            return realHome;
          }
        }
      }
      return home;
    }

    return Directory.current.path;
  }

  Future<void> syncFileIndexIncremental(List<FileIndexRow> rows) async {
    await _db.transaction(() async {
      final select = _db.selectOnly(_db.filesEntries);
      select.addColumns(<Expression<Object>>[_db.filesEntries.path]);
      final existingRows = await select.get();
      final existingPaths = existingRows
          .map((row) => row.read(_db.filesEntries.path))
          .whereType<String>()
          .toSet();
      final incomingPaths = rows.map((row) => row.path).toSet();
      final stalePaths = existingPaths.difference(incomingPaths);

      await _db.batch((batch) {
        for (final row in rows) {
          batch.insert(
            _db.filesEntries,
            FilesEntriesCompanion.insert(
              path: row.path,
              name: row.name,
              ext: row.ext,
              isDirectory: row.isDirectory,
              size: row.size,
              mtimeMs: row.mtimeMs,
              indexedAtMs: row.indexedAtMs,
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
        if (stalePaths.isNotEmpty) {
          batch.deleteWhere(
            _db.filesEntries,
            (tbl) => tbl.path.isIn(stalePaths),
          );
        }
      });
      if (rows.isEmpty) {
        await _db.delete(_db.filesEntries).go();
      }
      await _db._upsertMeta(
        'last_scan_at_ms',
        DateTime.now().millisecondsSinceEpoch.toString(),
      );
    });
  }

  Future<List<FileIndexRow>> queryFiles(FileIndexQuery query) async {
    final normalizedExt = query.extEquals?.trim().toLowerCase();
    final normalizedName = query.nameContains?.trim();

    final statement = _db.select(_db.filesEntries);
    if (normalizedName != null && normalizedName.isNotEmpty) {
      statement.where(
        (tbl) =>
            tbl.name.like('%${_escapeLike(normalizedName)}%', escapeChar: '\\'),
      );
    }
    if (normalizedExt != null && normalizedExt.isNotEmpty) {
      statement.where((tbl) => tbl.ext.equals(normalizedExt));
    }
    if (query.isDirectory != null) {
      statement.where((tbl) => tbl.isDirectory.equals(query.isDirectory!));
    }
    if (query.minSize != null) {
      statement.where((tbl) => tbl.size.isBiggerOrEqualValue(query.minSize!));
    }
    if (query.maxSize != null) {
      statement.where((tbl) => tbl.size.isSmallerOrEqualValue(query.maxSize!));
    }
    if (query.minMtimeMs != null) {
      statement.where(
        (tbl) => tbl.mtimeMs.isBiggerOrEqualValue(query.minMtimeMs!),
      );
    }
    if (query.maxMtimeMs != null) {
      statement.where(
        (tbl) => tbl.mtimeMs.isSmallerOrEqualValue(query.maxMtimeMs!),
      );
    }
    statement.orderBy(<OrderingTerm Function(FilesEntries)>[
      (tbl) => query.orderByMtimeDesc
          ? OrderingTerm.desc(tbl.mtimeMs)
          : OrderingTerm.asc(tbl.mtimeMs),
      (tbl) => OrderingTerm.asc(tbl.name),
    ]);
    statement.limit(query.limit, offset: query.offset);

    final rows = await statement.get();
    return rows
        .map(
          (row) => FileIndexRow(
            path: row.path,
            name: row.name,
            ext: row.ext,
            isDirectory: row.isDirectory,
            size: row.size,
            mtimeMs: row.mtimeMs,
            indexedAtMs: row.indexedAtMs,
          ),
        )
        .toList(growable: false);
  }

  Future<void> upsertSummary(FolderSummarySnapshot summary, int updatedAtMs) {
    return _db
        .into(_db.folderSummaryEntries)
        .insertOnConflictUpdate(
          FolderSummaryEntriesCompanion(
            id: const Value(1),
            fileCount: Value(summary.fileCount),
            directoryCount: Value(summary.directoryCount),
            totalFileSize: Value(summary.totalFileSize),
            topExtensions: Value(summary.topExtensions),
            updatedAtMs: Value(updatedAtMs),
          ),
        );
  }

  Future<void> insertOp({
    required String opId,
    required int tsMs,
    required String actor,
    required String action,
    required String targetPath,
    String? fromPath,
    String? toPath,
    required String status,
    String? errorCode,
    String? detail,
  }) {
    return _db
        .into(_db.opsEntries)
        .insert(
          OpsEntriesCompanion.insert(
            opId: opId,
            tsMs: tsMs,
            actor: actor,
            action: action,
            targetPath: targetPath,
            fromPath: Value(fromPath),
            toPath: Value(toPath),
            status: status,
            errorCode: Value(errorCode),
            detail: Value(detail),
          ),
        );
  }

  Future<void> dispose() {
    return _db.close();
  }
}

extension on FennDriftDatabase {
  Future<void> _upsertMeta(String key, String value) {
    return into(metaEntries).insertOnConflictUpdate(
      MetaEntriesCompanion.insert(
        key: key,
        value: value,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

String _escapeLike(String input) {
  return input
      .replaceAll('\\', '\\\\')
      .replaceAll('%', '\\%')
      .replaceAll('_', '\\_');
}

class FennDatabaseManager {
  FennDatabaseManager._();

  static final FennDatabaseManager instance = FennDatabaseManager._();

  final Map<String, Future<FennDatabase>> _dbByFolder =
      <String, Future<FennDatabase>>{};

  Future<FennDatabase> open(String folderPath) {
    final normalizedFolderPath = FennDatabase.normalizeFolderPath(folderPath);
    return _dbByFolder.putIfAbsent(
      normalizedFolderPath,
      () => FennDatabase.openForFolder(normalizedFolderPath),
    );
  }

  Future<void> dispose() async {
    for (final dbFuture in _dbByFolder.values) {
      final db = await dbFuture;
      await db.dispose();
    }
    _dbByFolder.clear();
  }
}
