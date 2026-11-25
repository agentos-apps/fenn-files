// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'fenn_database.dart';

// ignore_for_file: type=lint
class $MetaEntriesTable extends MetaEntries
    with TableInfo<$MetaEntriesTable, MetaEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MetaEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value, updatedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meta_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<MetaEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  MetaEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MetaEntry(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $MetaEntriesTable createAlias(String alias) {
    return $MetaEntriesTable(attachedDatabase, alias);
  }
}

class MetaEntry extends DataClass implements Insertable<MetaEntry> {
  final String key;
  final String value;
  final int updatedAtMs;
  const MetaEntry({
    required this.key,
    required this.value,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  MetaEntriesCompanion toCompanion(bool nullToAbsent) {
    return MetaEntriesCompanion(
      key: Value(key),
      value: Value(value),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory MetaEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MetaEntry(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  MetaEntry copyWith({String? key, String? value, int? updatedAtMs}) =>
      MetaEntry(
        key: key ?? this.key,
        value: value ?? this.value,
        updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      );
  MetaEntry copyWithCompanion(MetaEntriesCompanion data) {
    return MetaEntry(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MetaEntry(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MetaEntry &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAtMs == this.updatedAtMs);
}

class MetaEntriesCompanion extends UpdateCompanion<MetaEntry> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const MetaEntriesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MetaEntriesCompanion.insert({
    required String key,
    required String value,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<MetaEntry> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MetaEntriesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return MetaEntriesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MetaEntriesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FilesEntriesTable extends FilesEntries
    with TableInfo<$FilesEntriesTable, FilesEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FilesEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extMeta = const VerificationMeta('ext');
  @override
  late final GeneratedColumn<String> ext = GeneratedColumn<String>(
    'ext',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDirectoryMeta = const VerificationMeta(
    'isDirectory',
  );
  @override
  late final GeneratedColumn<bool> isDirectory = GeneratedColumn<bool>(
    'is_directory',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_directory" IN (0, 1))',
    ),
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mtimeMsMeta = const VerificationMeta(
    'mtimeMs',
  );
  @override
  late final GeneratedColumn<int> mtimeMs = GeneratedColumn<int>(
    'mtime_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _indexedAtMsMeta = const VerificationMeta(
    'indexedAtMs',
  );
  @override
  late final GeneratedColumn<int> indexedAtMs = GeneratedColumn<int>(
    'indexed_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    path,
    name,
    ext,
    isDirectory,
    size,
    mtimeMs,
    indexedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'files_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<FilesEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('path')) {
      context.handle(
        _pathMeta,
        path.isAcceptableOrUnknown(data['path']!, _pathMeta),
      );
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('ext')) {
      context.handle(
        _extMeta,
        ext.isAcceptableOrUnknown(data['ext']!, _extMeta),
      );
    } else if (isInserting) {
      context.missing(_extMeta);
    }
    if (data.containsKey('is_directory')) {
      context.handle(
        _isDirectoryMeta,
        isDirectory.isAcceptableOrUnknown(
          data['is_directory']!,
          _isDirectoryMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_isDirectoryMeta);
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('mtime_ms')) {
      context.handle(
        _mtimeMsMeta,
        mtimeMs.isAcceptableOrUnknown(data['mtime_ms']!, _mtimeMsMeta),
      );
    } else if (isInserting) {
      context.missing(_mtimeMsMeta);
    }
    if (data.containsKey('indexed_at_ms')) {
      context.handle(
        _indexedAtMsMeta,
        indexedAtMs.isAcceptableOrUnknown(
          data['indexed_at_ms']!,
          _indexedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_indexedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {path};
  @override
  FilesEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FilesEntry(
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      ext: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext'],
      )!,
      isDirectory: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_directory'],
      )!,
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      )!,
      mtimeMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mtime_ms'],
      )!,
      indexedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}indexed_at_ms'],
      )!,
    );
  }

  @override
  $FilesEntriesTable createAlias(String alias) {
    return $FilesEntriesTable(attachedDatabase, alias);
  }
}

class FilesEntry extends DataClass implements Insertable<FilesEntry> {
  final String path;
  final String name;
  final String ext;
  final bool isDirectory;
  final int size;
  final int mtimeMs;
  final int indexedAtMs;
  const FilesEntry({
    required this.path,
    required this.name,
    required this.ext,
    required this.isDirectory,
    required this.size,
    required this.mtimeMs,
    required this.indexedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['path'] = Variable<String>(path);
    map['name'] = Variable<String>(name);
    map['ext'] = Variable<String>(ext);
    map['is_directory'] = Variable<bool>(isDirectory);
    map['size'] = Variable<int>(size);
    map['mtime_ms'] = Variable<int>(mtimeMs);
    map['indexed_at_ms'] = Variable<int>(indexedAtMs);
    return map;
  }

  FilesEntriesCompanion toCompanion(bool nullToAbsent) {
    return FilesEntriesCompanion(
      path: Value(path),
      name: Value(name),
      ext: Value(ext),
      isDirectory: Value(isDirectory),
      size: Value(size),
      mtimeMs: Value(mtimeMs),
      indexedAtMs: Value(indexedAtMs),
    );
  }

  factory FilesEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FilesEntry(
      path: serializer.fromJson<String>(json['path']),
      name: serializer.fromJson<String>(json['name']),
      ext: serializer.fromJson<String>(json['ext']),
      isDirectory: serializer.fromJson<bool>(json['isDirectory']),
      size: serializer.fromJson<int>(json['size']),
      mtimeMs: serializer.fromJson<int>(json['mtimeMs']),
      indexedAtMs: serializer.fromJson<int>(json['indexedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'path': serializer.toJson<String>(path),
      'name': serializer.toJson<String>(name),
      'ext': serializer.toJson<String>(ext),
      'isDirectory': serializer.toJson<bool>(isDirectory),
      'size': serializer.toJson<int>(size),
      'mtimeMs': serializer.toJson<int>(mtimeMs),
      'indexedAtMs': serializer.toJson<int>(indexedAtMs),
    };
  }

  FilesEntry copyWith({
    String? path,
    String? name,
    String? ext,
    bool? isDirectory,
    int? size,
    int? mtimeMs,
    int? indexedAtMs,
  }) => FilesEntry(
    path: path ?? this.path,
    name: name ?? this.name,
    ext: ext ?? this.ext,
    isDirectory: isDirectory ?? this.isDirectory,
    size: size ?? this.size,
    mtimeMs: mtimeMs ?? this.mtimeMs,
    indexedAtMs: indexedAtMs ?? this.indexedAtMs,
  );
  FilesEntry copyWithCompanion(FilesEntriesCompanion data) {
    return FilesEntry(
      path: data.path.present ? data.path.value : this.path,
      name: data.name.present ? data.name.value : this.name,
      ext: data.ext.present ? data.ext.value : this.ext,
      isDirectory: data.isDirectory.present
          ? data.isDirectory.value
          : this.isDirectory,
      size: data.size.present ? data.size.value : this.size,
      mtimeMs: data.mtimeMs.present ? data.mtimeMs.value : this.mtimeMs,
      indexedAtMs: data.indexedAtMs.present
          ? data.indexedAtMs.value
          : this.indexedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FilesEntry(')
          ..write('path: $path, ')
          ..write('name: $name, ')
          ..write('ext: $ext, ')
          ..write('isDirectory: $isDirectory, ')
          ..write('size: $size, ')
          ..write('mtimeMs: $mtimeMs, ')
          ..write('indexedAtMs: $indexedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(path, name, ext, isDirectory, size, mtimeMs, indexedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FilesEntry &&
          other.path == this.path &&
          other.name == this.name &&
          other.ext == this.ext &&
          other.isDirectory == this.isDirectory &&
          other.size == this.size &&
          other.mtimeMs == this.mtimeMs &&
          other.indexedAtMs == this.indexedAtMs);
}

class FilesEntriesCompanion extends UpdateCompanion<FilesEntry> {
  final Value<String> path;
  final Value<String> name;
  final Value<String> ext;
  final Value<bool> isDirectory;
  final Value<int> size;
  final Value<int> mtimeMs;
  final Value<int> indexedAtMs;
  final Value<int> rowid;
  const FilesEntriesCompanion({
    this.path = const Value.absent(),
    this.name = const Value.absent(),
    this.ext = const Value.absent(),
    this.isDirectory = const Value.absent(),
    this.size = const Value.absent(),
    this.mtimeMs = const Value.absent(),
    this.indexedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FilesEntriesCompanion.insert({
    required String path,
    required String name,
    required String ext,
    required bool isDirectory,
    required int size,
    required int mtimeMs,
    required int indexedAtMs,
    this.rowid = const Value.absent(),
  }) : path = Value(path),
       name = Value(name),
       ext = Value(ext),
       isDirectory = Value(isDirectory),
       size = Value(size),
       mtimeMs = Value(mtimeMs),
       indexedAtMs = Value(indexedAtMs);
  static Insertable<FilesEntry> custom({
    Expression<String>? path,
    Expression<String>? name,
    Expression<String>? ext,
    Expression<bool>? isDirectory,
    Expression<int>? size,
    Expression<int>? mtimeMs,
    Expression<int>? indexedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (path != null) 'path': path,
      if (name != null) 'name': name,
      if (ext != null) 'ext': ext,
      if (isDirectory != null) 'is_directory': isDirectory,
      if (size != null) 'size': size,
      if (mtimeMs != null) 'mtime_ms': mtimeMs,
      if (indexedAtMs != null) 'indexed_at_ms': indexedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FilesEntriesCompanion copyWith({
    Value<String>? path,
    Value<String>? name,
    Value<String>? ext,
    Value<bool>? isDirectory,
    Value<int>? size,
    Value<int>? mtimeMs,
    Value<int>? indexedAtMs,
    Value<int>? rowid,
  }) {
    return FilesEntriesCompanion(
      path: path ?? this.path,
      name: name ?? this.name,
      ext: ext ?? this.ext,
      isDirectory: isDirectory ?? this.isDirectory,
      size: size ?? this.size,
      mtimeMs: mtimeMs ?? this.mtimeMs,
      indexedAtMs: indexedAtMs ?? this.indexedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (ext.present) {
      map['ext'] = Variable<String>(ext.value);
    }
    if (isDirectory.present) {
      map['is_directory'] = Variable<bool>(isDirectory.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (mtimeMs.present) {
      map['mtime_ms'] = Variable<int>(mtimeMs.value);
    }
    if (indexedAtMs.present) {
      map['indexed_at_ms'] = Variable<int>(indexedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FilesEntriesCompanion(')
          ..write('path: $path, ')
          ..write('name: $name, ')
          ..write('ext: $ext, ')
          ..write('isDirectory: $isDirectory, ')
          ..write('size: $size, ')
          ..write('mtimeMs: $mtimeMs, ')
          ..write('indexedAtMs: $indexedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FolderSummaryEntriesTable extends FolderSummaryEntries
    with TableInfo<$FolderSummaryEntriesTable, FolderSummaryEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FolderSummaryEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fileCountMeta = const VerificationMeta(
    'fileCount',
  );
  @override
  late final GeneratedColumn<int> fileCount = GeneratedColumn<int>(
    'file_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _directoryCountMeta = const VerificationMeta(
    'directoryCount',
  );
  @override
  late final GeneratedColumn<int> directoryCount = GeneratedColumn<int>(
    'directory_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalFileSizeMeta = const VerificationMeta(
    'totalFileSize',
  );
  @override
  late final GeneratedColumn<int> totalFileSize = GeneratedColumn<int>(
    'total_file_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _topExtensionsMeta = const VerificationMeta(
    'topExtensions',
  );
  @override
  late final GeneratedColumn<String> topExtensions = GeneratedColumn<String>(
    'top_extensions',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    fileCount,
    directoryCount,
    totalFileSize,
    topExtensions,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'folder_summary_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<FolderSummaryEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('file_count')) {
      context.handle(
        _fileCountMeta,
        fileCount.isAcceptableOrUnknown(data['file_count']!, _fileCountMeta),
      );
    } else if (isInserting) {
      context.missing(_fileCountMeta);
    }
    if (data.containsKey('directory_count')) {
      context.handle(
        _directoryCountMeta,
        directoryCount.isAcceptableOrUnknown(
          data['directory_count']!,
          _directoryCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_directoryCountMeta);
    }
    if (data.containsKey('total_file_size')) {
      context.handle(
        _totalFileSizeMeta,
        totalFileSize.isAcceptableOrUnknown(
          data['total_file_size']!,
          _totalFileSizeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_totalFileSizeMeta);
    }
    if (data.containsKey('top_extensions')) {
      context.handle(
        _topExtensionsMeta,
        topExtensions.isAcceptableOrUnknown(
          data['top_extensions']!,
          _topExtensionsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_topExtensionsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FolderSummaryEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FolderSummaryEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      fileCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_count'],
      )!,
      directoryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}directory_count'],
      )!,
      totalFileSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_file_size'],
      )!,
      topExtensions: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}top_extensions'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $FolderSummaryEntriesTable createAlias(String alias) {
    return $FolderSummaryEntriesTable(attachedDatabase, alias);
  }
}

class FolderSummaryEntry extends DataClass
    implements Insertable<FolderSummaryEntry> {
  final int id;
  final int fileCount;
  final int directoryCount;
  final int totalFileSize;
  final String topExtensions;
  final int updatedAtMs;
  const FolderSummaryEntry({
    required this.id,
    required this.fileCount,
    required this.directoryCount,
    required this.totalFileSize,
    required this.topExtensions,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['file_count'] = Variable<int>(fileCount);
    map['directory_count'] = Variable<int>(directoryCount);
    map['total_file_size'] = Variable<int>(totalFileSize);
    map['top_extensions'] = Variable<String>(topExtensions);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  FolderSummaryEntriesCompanion toCompanion(bool nullToAbsent) {
    return FolderSummaryEntriesCompanion(
      id: Value(id),
      fileCount: Value(fileCount),
      directoryCount: Value(directoryCount),
      totalFileSize: Value(totalFileSize),
      topExtensions: Value(topExtensions),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory FolderSummaryEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FolderSummaryEntry(
      id: serializer.fromJson<int>(json['id']),
      fileCount: serializer.fromJson<int>(json['fileCount']),
      directoryCount: serializer.fromJson<int>(json['directoryCount']),
      totalFileSize: serializer.fromJson<int>(json['totalFileSize']),
      topExtensions: serializer.fromJson<String>(json['topExtensions']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'fileCount': serializer.toJson<int>(fileCount),
      'directoryCount': serializer.toJson<int>(directoryCount),
      'totalFileSize': serializer.toJson<int>(totalFileSize),
      'topExtensions': serializer.toJson<String>(topExtensions),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  FolderSummaryEntry copyWith({
    int? id,
    int? fileCount,
    int? directoryCount,
    int? totalFileSize,
    String? topExtensions,
    int? updatedAtMs,
  }) => FolderSummaryEntry(
    id: id ?? this.id,
    fileCount: fileCount ?? this.fileCount,
    directoryCount: directoryCount ?? this.directoryCount,
    totalFileSize: totalFileSize ?? this.totalFileSize,
    topExtensions: topExtensions ?? this.topExtensions,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  FolderSummaryEntry copyWithCompanion(FolderSummaryEntriesCompanion data) {
    return FolderSummaryEntry(
      id: data.id.present ? data.id.value : this.id,
      fileCount: data.fileCount.present ? data.fileCount.value : this.fileCount,
      directoryCount: data.directoryCount.present
          ? data.directoryCount.value
          : this.directoryCount,
      totalFileSize: data.totalFileSize.present
          ? data.totalFileSize.value
          : this.totalFileSize,
      topExtensions: data.topExtensions.present
          ? data.topExtensions.value
          : this.topExtensions,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FolderSummaryEntry(')
          ..write('id: $id, ')
          ..write('fileCount: $fileCount, ')
          ..write('directoryCount: $directoryCount, ')
          ..write('totalFileSize: $totalFileSize, ')
          ..write('topExtensions: $topExtensions, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    fileCount,
    directoryCount,
    totalFileSize,
    topExtensions,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FolderSummaryEntry &&
          other.id == this.id &&
          other.fileCount == this.fileCount &&
          other.directoryCount == this.directoryCount &&
          other.totalFileSize == this.totalFileSize &&
          other.topExtensions == this.topExtensions &&
          other.updatedAtMs == this.updatedAtMs);
}

class FolderSummaryEntriesCompanion
    extends UpdateCompanion<FolderSummaryEntry> {
  final Value<int> id;
  final Value<int> fileCount;
  final Value<int> directoryCount;
  final Value<int> totalFileSize;
  final Value<String> topExtensions;
  final Value<int> updatedAtMs;
  const FolderSummaryEntriesCompanion({
    this.id = const Value.absent(),
    this.fileCount = const Value.absent(),
    this.directoryCount = const Value.absent(),
    this.totalFileSize = const Value.absent(),
    this.topExtensions = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
  });
  FolderSummaryEntriesCompanion.insert({
    this.id = const Value.absent(),
    required int fileCount,
    required int directoryCount,
    required int totalFileSize,
    required String topExtensions,
    required int updatedAtMs,
  }) : fileCount = Value(fileCount),
       directoryCount = Value(directoryCount),
       totalFileSize = Value(totalFileSize),
       topExtensions = Value(topExtensions),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<FolderSummaryEntry> custom({
    Expression<int>? id,
    Expression<int>? fileCount,
    Expression<int>? directoryCount,
    Expression<int>? totalFileSize,
    Expression<String>? topExtensions,
    Expression<int>? updatedAtMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (fileCount != null) 'file_count': fileCount,
      if (directoryCount != null) 'directory_count': directoryCount,
      if (totalFileSize != null) 'total_file_size': totalFileSize,
      if (topExtensions != null) 'top_extensions': topExtensions,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
    });
  }

  FolderSummaryEntriesCompanion copyWith({
    Value<int>? id,
    Value<int>? fileCount,
    Value<int>? directoryCount,
    Value<int>? totalFileSize,
    Value<String>? topExtensions,
    Value<int>? updatedAtMs,
  }) {
    return FolderSummaryEntriesCompanion(
      id: id ?? this.id,
      fileCount: fileCount ?? this.fileCount,
      directoryCount: directoryCount ?? this.directoryCount,
      totalFileSize: totalFileSize ?? this.totalFileSize,
      topExtensions: topExtensions ?? this.topExtensions,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (fileCount.present) {
      map['file_count'] = Variable<int>(fileCount.value);
    }
    if (directoryCount.present) {
      map['directory_count'] = Variable<int>(directoryCount.value);
    }
    if (totalFileSize.present) {
      map['total_file_size'] = Variable<int>(totalFileSize.value);
    }
    if (topExtensions.present) {
      map['top_extensions'] = Variable<String>(topExtensions.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FolderSummaryEntriesCompanion(')
          ..write('id: $id, ')
          ..write('fileCount: $fileCount, ')
          ..write('directoryCount: $directoryCount, ')
          ..write('totalFileSize: $totalFileSize, ')
          ..write('topExtensions: $topExtensions, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }
}

class $OpsEntriesTable extends OpsEntries
    with TableInfo<$OpsEntriesTable, OpsEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OpsEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
    'op_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tsMsMeta = const VerificationMeta('tsMs');
  @override
  late final GeneratedColumn<int> tsMs = GeneratedColumn<int>(
    'ts_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actorMeta = const VerificationMeta('actor');
  @override
  late final GeneratedColumn<String> actor = GeneratedColumn<String>(
    'actor',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
    'action',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetPathMeta = const VerificationMeta(
    'targetPath',
  );
  @override
  late final GeneratedColumn<String> targetPath = GeneratedColumn<String>(
    'target_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromPathMeta = const VerificationMeta(
    'fromPath',
  );
  @override
  late final GeneratedColumn<String> fromPath = GeneratedColumn<String>(
    'from_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _toPathMeta = const VerificationMeta('toPath');
  @override
  late final GeneratedColumn<String> toPath = GeneratedColumn<String>(
    'to_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _errorCodeMeta = const VerificationMeta(
    'errorCode',
  );
  @override
  late final GeneratedColumn<String> errorCode = GeneratedColumn<String>(
    'error_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _detailMeta = const VerificationMeta('detail');
  @override
  late final GeneratedColumn<String> detail = GeneratedColumn<String>(
    'detail',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    opId,
    tsMs,
    actor,
    action,
    targetPath,
    fromPath,
    toPath,
    status,
    errorCode,
    detail,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ops_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<OpsEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('op_id')) {
      context.handle(
        _opIdMeta,
        opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta),
      );
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('ts_ms')) {
      context.handle(
        _tsMsMeta,
        tsMs.isAcceptableOrUnknown(data['ts_ms']!, _tsMsMeta),
      );
    } else if (isInserting) {
      context.missing(_tsMsMeta);
    }
    if (data.containsKey('actor')) {
      context.handle(
        _actorMeta,
        actor.isAcceptableOrUnknown(data['actor']!, _actorMeta),
      );
    } else if (isInserting) {
      context.missing(_actorMeta);
    }
    if (data.containsKey('action')) {
      context.handle(
        _actionMeta,
        action.isAcceptableOrUnknown(data['action']!, _actionMeta),
      );
    } else if (isInserting) {
      context.missing(_actionMeta);
    }
    if (data.containsKey('target_path')) {
      context.handle(
        _targetPathMeta,
        targetPath.isAcceptableOrUnknown(data['target_path']!, _targetPathMeta),
      );
    } else if (isInserting) {
      context.missing(_targetPathMeta);
    }
    if (data.containsKey('from_path')) {
      context.handle(
        _fromPathMeta,
        fromPath.isAcceptableOrUnknown(data['from_path']!, _fromPathMeta),
      );
    }
    if (data.containsKey('to_path')) {
      context.handle(
        _toPathMeta,
        toPath.isAcceptableOrUnknown(data['to_path']!, _toPathMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('error_code')) {
      context.handle(
        _errorCodeMeta,
        errorCode.isAcceptableOrUnknown(data['error_code']!, _errorCodeMeta),
      );
    }
    if (data.containsKey('detail')) {
      context.handle(
        _detailMeta,
        detail.isAcceptableOrUnknown(data['detail']!, _detailMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {opId};
  @override
  OpsEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OpsEntry(
      opId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_id'],
      )!,
      tsMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ts_ms'],
      )!,
      actor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}actor'],
      )!,
      action: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action'],
      )!,
      targetPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_path'],
      )!,
      fromPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}from_path'],
      ),
      toPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}to_path'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      errorCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_code'],
      ),
      detail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}detail'],
      ),
    );
  }

  @override
  $OpsEntriesTable createAlias(String alias) {
    return $OpsEntriesTable(attachedDatabase, alias);
  }
}

class OpsEntry extends DataClass implements Insertable<OpsEntry> {
  final String opId;
  final int tsMs;
  final String actor;
  final String action;
  final String targetPath;
  final String? fromPath;
  final String? toPath;
  final String status;
  final String? errorCode;
  final String? detail;
  const OpsEntry({
    required this.opId,
    required this.tsMs,
    required this.actor,
    required this.action,
    required this.targetPath,
    this.fromPath,
    this.toPath,
    required this.status,
    this.errorCode,
    this.detail,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['op_id'] = Variable<String>(opId);
    map['ts_ms'] = Variable<int>(tsMs);
    map['actor'] = Variable<String>(actor);
    map['action'] = Variable<String>(action);
    map['target_path'] = Variable<String>(targetPath);
    if (!nullToAbsent || fromPath != null) {
      map['from_path'] = Variable<String>(fromPath);
    }
    if (!nullToAbsent || toPath != null) {
      map['to_path'] = Variable<String>(toPath);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || errorCode != null) {
      map['error_code'] = Variable<String>(errorCode);
    }
    if (!nullToAbsent || detail != null) {
      map['detail'] = Variable<String>(detail);
    }
    return map;
  }

  OpsEntriesCompanion toCompanion(bool nullToAbsent) {
    return OpsEntriesCompanion(
      opId: Value(opId),
      tsMs: Value(tsMs),
      actor: Value(actor),
      action: Value(action),
      targetPath: Value(targetPath),
      fromPath: fromPath == null && nullToAbsent
          ? const Value.absent()
          : Value(fromPath),
      toPath: toPath == null && nullToAbsent
          ? const Value.absent()
          : Value(toPath),
      status: Value(status),
      errorCode: errorCode == null && nullToAbsent
          ? const Value.absent()
          : Value(errorCode),
      detail: detail == null && nullToAbsent
          ? const Value.absent()
          : Value(detail),
    );
  }

  factory OpsEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OpsEntry(
      opId: serializer.fromJson<String>(json['opId']),
      tsMs: serializer.fromJson<int>(json['tsMs']),
      actor: serializer.fromJson<String>(json['actor']),
      action: serializer.fromJson<String>(json['action']),
      targetPath: serializer.fromJson<String>(json['targetPath']),
      fromPath: serializer.fromJson<String?>(json['fromPath']),
      toPath: serializer.fromJson<String?>(json['toPath']),
      status: serializer.fromJson<String>(json['status']),
      errorCode: serializer.fromJson<String?>(json['errorCode']),
      detail: serializer.fromJson<String?>(json['detail']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'opId': serializer.toJson<String>(opId),
      'tsMs': serializer.toJson<int>(tsMs),
      'actor': serializer.toJson<String>(actor),
      'action': serializer.toJson<String>(action),
      'targetPath': serializer.toJson<String>(targetPath),
      'fromPath': serializer.toJson<String?>(fromPath),
      'toPath': serializer.toJson<String?>(toPath),
      'status': serializer.toJson<String>(status),
      'errorCode': serializer.toJson<String?>(errorCode),
      'detail': serializer.toJson<String?>(detail),
    };
  }

  OpsEntry copyWith({
    String? opId,
    int? tsMs,
    String? actor,
    String? action,
    String? targetPath,
    Value<String?> fromPath = const Value.absent(),
    Value<String?> toPath = const Value.absent(),
    String? status,
    Value<String?> errorCode = const Value.absent(),
    Value<String?> detail = const Value.absent(),
  }) => OpsEntry(
    opId: opId ?? this.opId,
    tsMs: tsMs ?? this.tsMs,
    actor: actor ?? this.actor,
    action: action ?? this.action,
    targetPath: targetPath ?? this.targetPath,
    fromPath: fromPath.present ? fromPath.value : this.fromPath,
    toPath: toPath.present ? toPath.value : this.toPath,
    status: status ?? this.status,
    errorCode: errorCode.present ? errorCode.value : this.errorCode,
    detail: detail.present ? detail.value : this.detail,
  );
  OpsEntry copyWithCompanion(OpsEntriesCompanion data) {
    return OpsEntry(
      opId: data.opId.present ? data.opId.value : this.opId,
      tsMs: data.tsMs.present ? data.tsMs.value : this.tsMs,
      actor: data.actor.present ? data.actor.value : this.actor,
      action: data.action.present ? data.action.value : this.action,
      targetPath: data.targetPath.present
          ? data.targetPath.value
          : this.targetPath,
      fromPath: data.fromPath.present ? data.fromPath.value : this.fromPath,
      toPath: data.toPath.present ? data.toPath.value : this.toPath,
      status: data.status.present ? data.status.value : this.status,
      errorCode: data.errorCode.present ? data.errorCode.value : this.errorCode,
      detail: data.detail.present ? data.detail.value : this.detail,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OpsEntry(')
          ..write('opId: $opId, ')
          ..write('tsMs: $tsMs, ')
          ..write('actor: $actor, ')
          ..write('action: $action, ')
          ..write('targetPath: $targetPath, ')
          ..write('fromPath: $fromPath, ')
          ..write('toPath: $toPath, ')
          ..write('status: $status, ')
          ..write('errorCode: $errorCode, ')
          ..write('detail: $detail')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    opId,
    tsMs,
    actor,
    action,
    targetPath,
    fromPath,
    toPath,
    status,
    errorCode,
    detail,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OpsEntry &&
          other.opId == this.opId &&
          other.tsMs == this.tsMs &&
          other.actor == this.actor &&
          other.action == this.action &&
          other.targetPath == this.targetPath &&
          other.fromPath == this.fromPath &&
          other.toPath == this.toPath &&
          other.status == this.status &&
          other.errorCode == this.errorCode &&
          other.detail == this.detail);
}

class OpsEntriesCompanion extends UpdateCompanion<OpsEntry> {
  final Value<String> opId;
  final Value<int> tsMs;
  final Value<String> actor;
  final Value<String> action;
  final Value<String> targetPath;
  final Value<String?> fromPath;
  final Value<String?> toPath;
  final Value<String> status;
  final Value<String?> errorCode;
  final Value<String?> detail;
  final Value<int> rowid;
  const OpsEntriesCompanion({
    this.opId = const Value.absent(),
    this.tsMs = const Value.absent(),
    this.actor = const Value.absent(),
    this.action = const Value.absent(),
    this.targetPath = const Value.absent(),
    this.fromPath = const Value.absent(),
    this.toPath = const Value.absent(),
    this.status = const Value.absent(),
    this.errorCode = const Value.absent(),
    this.detail = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OpsEntriesCompanion.insert({
    required String opId,
    required int tsMs,
    required String actor,
    required String action,
    required String targetPath,
    this.fromPath = const Value.absent(),
    this.toPath = const Value.absent(),
    required String status,
    this.errorCode = const Value.absent(),
    this.detail = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : opId = Value(opId),
       tsMs = Value(tsMs),
       actor = Value(actor),
       action = Value(action),
       targetPath = Value(targetPath),
       status = Value(status);
  static Insertable<OpsEntry> custom({
    Expression<String>? opId,
    Expression<int>? tsMs,
    Expression<String>? actor,
    Expression<String>? action,
    Expression<String>? targetPath,
    Expression<String>? fromPath,
    Expression<String>? toPath,
    Expression<String>? status,
    Expression<String>? errorCode,
    Expression<String>? detail,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (opId != null) 'op_id': opId,
      if (tsMs != null) 'ts_ms': tsMs,
      if (actor != null) 'actor': actor,
      if (action != null) 'action': action,
      if (targetPath != null) 'target_path': targetPath,
      if (fromPath != null) 'from_path': fromPath,
      if (toPath != null) 'to_path': toPath,
      if (status != null) 'status': status,
      if (errorCode != null) 'error_code': errorCode,
      if (detail != null) 'detail': detail,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OpsEntriesCompanion copyWith({
    Value<String>? opId,
    Value<int>? tsMs,
    Value<String>? actor,
    Value<String>? action,
    Value<String>? targetPath,
    Value<String?>? fromPath,
    Value<String?>? toPath,
    Value<String>? status,
    Value<String?>? errorCode,
    Value<String?>? detail,
    Value<int>? rowid,
  }) {
    return OpsEntriesCompanion(
      opId: opId ?? this.opId,
      tsMs: tsMs ?? this.tsMs,
      actor: actor ?? this.actor,
      action: action ?? this.action,
      targetPath: targetPath ?? this.targetPath,
      fromPath: fromPath ?? this.fromPath,
      toPath: toPath ?? this.toPath,
      status: status ?? this.status,
      errorCode: errorCode ?? this.errorCode,
      detail: detail ?? this.detail,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (tsMs.present) {
      map['ts_ms'] = Variable<int>(tsMs.value);
    }
    if (actor.present) {
      map['actor'] = Variable<String>(actor.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (targetPath.present) {
      map['target_path'] = Variable<String>(targetPath.value);
    }
    if (fromPath.present) {
      map['from_path'] = Variable<String>(fromPath.value);
    }
    if (toPath.present) {
      map['to_path'] = Variable<String>(toPath.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (errorCode.present) {
      map['error_code'] = Variable<String>(errorCode.value);
    }
    if (detail.present) {
      map['detail'] = Variable<String>(detail.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OpsEntriesCompanion(')
          ..write('opId: $opId, ')
          ..write('tsMs: $tsMs, ')
          ..write('actor: $actor, ')
          ..write('action: $action, ')
          ..write('targetPath: $targetPath, ')
          ..write('fromPath: $fromPath, ')
          ..write('toPath: $toPath, ')
          ..write('status: $status, ')
          ..write('errorCode: $errorCode, ')
          ..write('detail: $detail, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$FennDriftDatabase extends GeneratedDatabase {
  _$FennDriftDatabase(QueryExecutor e) : super(e);
  $FennDriftDatabaseManager get managers => $FennDriftDatabaseManager(this);
  late final $MetaEntriesTable metaEntries = $MetaEntriesTable(this);
  late final $FilesEntriesTable filesEntries = $FilesEntriesTable(this);
  late final $FolderSummaryEntriesTable folderSummaryEntries =
      $FolderSummaryEntriesTable(this);
  late final $OpsEntriesTable opsEntries = $OpsEntriesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    metaEntries,
    filesEntries,
    folderSummaryEntries,
    opsEntries,
  ];
}

typedef $$MetaEntriesTableCreateCompanionBuilder =
    MetaEntriesCompanion Function({
      required String key,
      required String value,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$MetaEntriesTableUpdateCompanionBuilder =
    MetaEntriesCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$MetaEntriesTableFilterComposer
    extends Composer<_$FennDriftDatabase, $MetaEntriesTable> {
  $$MetaEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MetaEntriesTableOrderingComposer
    extends Composer<_$FennDriftDatabase, $MetaEntriesTable> {
  $$MetaEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MetaEntriesTableAnnotationComposer
    extends Composer<_$FennDriftDatabase, $MetaEntriesTable> {
  $$MetaEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$MetaEntriesTableTableManager
    extends
        RootTableManager<
          _$FennDriftDatabase,
          $MetaEntriesTable,
          MetaEntry,
          $$MetaEntriesTableFilterComposer,
          $$MetaEntriesTableOrderingComposer,
          $$MetaEntriesTableAnnotationComposer,
          $$MetaEntriesTableCreateCompanionBuilder,
          $$MetaEntriesTableUpdateCompanionBuilder,
          (
            MetaEntry,
            BaseReferences<_$FennDriftDatabase, $MetaEntriesTable, MetaEntry>,
          ),
          MetaEntry,
          PrefetchHooks Function()
        > {
  $$MetaEntriesTableTableManager(
    _$FennDriftDatabase db,
    $MetaEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MetaEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MetaEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MetaEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MetaEntriesCompanion(
                key: key,
                value: value,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => MetaEntriesCompanion.insert(
                key: key,
                value: value,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MetaEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$FennDriftDatabase,
      $MetaEntriesTable,
      MetaEntry,
      $$MetaEntriesTableFilterComposer,
      $$MetaEntriesTableOrderingComposer,
      $$MetaEntriesTableAnnotationComposer,
      $$MetaEntriesTableCreateCompanionBuilder,
      $$MetaEntriesTableUpdateCompanionBuilder,
      (
        MetaEntry,
        BaseReferences<_$FennDriftDatabase, $MetaEntriesTable, MetaEntry>,
      ),
      MetaEntry,
      PrefetchHooks Function()
    >;
typedef $$FilesEntriesTableCreateCompanionBuilder =
    FilesEntriesCompanion Function({
      required String path,
      required String name,
      required String ext,
      required bool isDirectory,
      required int size,
      required int mtimeMs,
      required int indexedAtMs,
      Value<int> rowid,
    });
typedef $$FilesEntriesTableUpdateCompanionBuilder =
    FilesEntriesCompanion Function({
      Value<String> path,
      Value<String> name,
      Value<String> ext,
      Value<bool> isDirectory,
      Value<int> size,
      Value<int> mtimeMs,
      Value<int> indexedAtMs,
      Value<int> rowid,
    });

class $$FilesEntriesTableFilterComposer
    extends Composer<_$FennDriftDatabase, $FilesEntriesTable> {
  $$FilesEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ext => $composableBuilder(
    column: $table.ext,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDirectory => $composableBuilder(
    column: $table.isDirectory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mtimeMs => $composableBuilder(
    column: $table.mtimeMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get indexedAtMs => $composableBuilder(
    column: $table.indexedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FilesEntriesTableOrderingComposer
    extends Composer<_$FennDriftDatabase, $FilesEntriesTable> {
  $$FilesEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ext => $composableBuilder(
    column: $table.ext,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDirectory => $composableBuilder(
    column: $table.isDirectory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mtimeMs => $composableBuilder(
    column: $table.mtimeMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get indexedAtMs => $composableBuilder(
    column: $table.indexedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FilesEntriesTableAnnotationComposer
    extends Composer<_$FennDriftDatabase, $FilesEntriesTable> {
  $$FilesEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get ext =>
      $composableBuilder(column: $table.ext, builder: (column) => column);

  GeneratedColumn<bool> get isDirectory => $composableBuilder(
    column: $table.isDirectory,
    builder: (column) => column,
  );

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<int> get mtimeMs =>
      $composableBuilder(column: $table.mtimeMs, builder: (column) => column);

  GeneratedColumn<int> get indexedAtMs => $composableBuilder(
    column: $table.indexedAtMs,
    builder: (column) => column,
  );
}

class $$FilesEntriesTableTableManager
    extends
        RootTableManager<
          _$FennDriftDatabase,
          $FilesEntriesTable,
          FilesEntry,
          $$FilesEntriesTableFilterComposer,
          $$FilesEntriesTableOrderingComposer,
          $$FilesEntriesTableAnnotationComposer,
          $$FilesEntriesTableCreateCompanionBuilder,
          $$FilesEntriesTableUpdateCompanionBuilder,
          (
            FilesEntry,
            BaseReferences<_$FennDriftDatabase, $FilesEntriesTable, FilesEntry>,
          ),
          FilesEntry,
          PrefetchHooks Function()
        > {
  $$FilesEntriesTableTableManager(
    _$FennDriftDatabase db,
    $FilesEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FilesEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FilesEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FilesEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> path = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> ext = const Value.absent(),
                Value<bool> isDirectory = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<int> mtimeMs = const Value.absent(),
                Value<int> indexedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FilesEntriesCompanion(
                path: path,
                name: name,
                ext: ext,
                isDirectory: isDirectory,
                size: size,
                mtimeMs: mtimeMs,
                indexedAtMs: indexedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String path,
                required String name,
                required String ext,
                required bool isDirectory,
                required int size,
                required int mtimeMs,
                required int indexedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => FilesEntriesCompanion.insert(
                path: path,
                name: name,
                ext: ext,
                isDirectory: isDirectory,
                size: size,
                mtimeMs: mtimeMs,
                indexedAtMs: indexedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FilesEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$FennDriftDatabase,
      $FilesEntriesTable,
      FilesEntry,
      $$FilesEntriesTableFilterComposer,
      $$FilesEntriesTableOrderingComposer,
      $$FilesEntriesTableAnnotationComposer,
      $$FilesEntriesTableCreateCompanionBuilder,
      $$FilesEntriesTableUpdateCompanionBuilder,
      (
        FilesEntry,
        BaseReferences<_$FennDriftDatabase, $FilesEntriesTable, FilesEntry>,
      ),
      FilesEntry,
      PrefetchHooks Function()
    >;
typedef $$FolderSummaryEntriesTableCreateCompanionBuilder =
    FolderSummaryEntriesCompanion Function({
      Value<int> id,
      required int fileCount,
      required int directoryCount,
      required int totalFileSize,
      required String topExtensions,
      required int updatedAtMs,
    });
typedef $$FolderSummaryEntriesTableUpdateCompanionBuilder =
    FolderSummaryEntriesCompanion Function({
      Value<int> id,
      Value<int> fileCount,
      Value<int> directoryCount,
      Value<int> totalFileSize,
      Value<String> topExtensions,
      Value<int> updatedAtMs,
    });

class $$FolderSummaryEntriesTableFilterComposer
    extends Composer<_$FennDriftDatabase, $FolderSummaryEntriesTable> {
  $$FolderSummaryEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileCount => $composableBuilder(
    column: $table.fileCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get directoryCount => $composableBuilder(
    column: $table.directoryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalFileSize => $composableBuilder(
    column: $table.totalFileSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get topExtensions => $composableBuilder(
    column: $table.topExtensions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FolderSummaryEntriesTableOrderingComposer
    extends Composer<_$FennDriftDatabase, $FolderSummaryEntriesTable> {
  $$FolderSummaryEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileCount => $composableBuilder(
    column: $table.fileCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get directoryCount => $composableBuilder(
    column: $table.directoryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalFileSize => $composableBuilder(
    column: $table.totalFileSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get topExtensions => $composableBuilder(
    column: $table.topExtensions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FolderSummaryEntriesTableAnnotationComposer
    extends Composer<_$FennDriftDatabase, $FolderSummaryEntriesTable> {
  $$FolderSummaryEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get fileCount =>
      $composableBuilder(column: $table.fileCount, builder: (column) => column);

  GeneratedColumn<int> get directoryCount => $composableBuilder(
    column: $table.directoryCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalFileSize => $composableBuilder(
    column: $table.totalFileSize,
    builder: (column) => column,
  );

  GeneratedColumn<String> get topExtensions => $composableBuilder(
    column: $table.topExtensions,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$FolderSummaryEntriesTableTableManager
    extends
        RootTableManager<
          _$FennDriftDatabase,
          $FolderSummaryEntriesTable,
          FolderSummaryEntry,
          $$FolderSummaryEntriesTableFilterComposer,
          $$FolderSummaryEntriesTableOrderingComposer,
          $$FolderSummaryEntriesTableAnnotationComposer,
          $$FolderSummaryEntriesTableCreateCompanionBuilder,
          $$FolderSummaryEntriesTableUpdateCompanionBuilder,
          (
            FolderSummaryEntry,
            BaseReferences<
              _$FennDriftDatabase,
              $FolderSummaryEntriesTable,
              FolderSummaryEntry
            >,
          ),
          FolderSummaryEntry,
          PrefetchHooks Function()
        > {
  $$FolderSummaryEntriesTableTableManager(
    _$FennDriftDatabase db,
    $FolderSummaryEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FolderSummaryEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FolderSummaryEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$FolderSummaryEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> fileCount = const Value.absent(),
                Value<int> directoryCount = const Value.absent(),
                Value<int> totalFileSize = const Value.absent(),
                Value<String> topExtensions = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
              }) => FolderSummaryEntriesCompanion(
                id: id,
                fileCount: fileCount,
                directoryCount: directoryCount,
                totalFileSize: totalFileSize,
                topExtensions: topExtensions,
                updatedAtMs: updatedAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int fileCount,
                required int directoryCount,
                required int totalFileSize,
                required String topExtensions,
                required int updatedAtMs,
              }) => FolderSummaryEntriesCompanion.insert(
                id: id,
                fileCount: fileCount,
                directoryCount: directoryCount,
                totalFileSize: totalFileSize,
                topExtensions: topExtensions,
                updatedAtMs: updatedAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FolderSummaryEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$FennDriftDatabase,
      $FolderSummaryEntriesTable,
      FolderSummaryEntry,
      $$FolderSummaryEntriesTableFilterComposer,
      $$FolderSummaryEntriesTableOrderingComposer,
      $$FolderSummaryEntriesTableAnnotationComposer,
      $$FolderSummaryEntriesTableCreateCompanionBuilder,
      $$FolderSummaryEntriesTableUpdateCompanionBuilder,
      (
        FolderSummaryEntry,
        BaseReferences<
          _$FennDriftDatabase,
          $FolderSummaryEntriesTable,
          FolderSummaryEntry
        >,
      ),
      FolderSummaryEntry,
      PrefetchHooks Function()
    >;
typedef $$OpsEntriesTableCreateCompanionBuilder =
    OpsEntriesCompanion Function({
      required String opId,
      required int tsMs,
      required String actor,
      required String action,
      required String targetPath,
      Value<String?> fromPath,
      Value<String?> toPath,
      required String status,
      Value<String?> errorCode,
      Value<String?> detail,
      Value<int> rowid,
    });
typedef $$OpsEntriesTableUpdateCompanionBuilder =
    OpsEntriesCompanion Function({
      Value<String> opId,
      Value<int> tsMs,
      Value<String> actor,
      Value<String> action,
      Value<String> targetPath,
      Value<String?> fromPath,
      Value<String?> toPath,
      Value<String> status,
      Value<String?> errorCode,
      Value<String?> detail,
      Value<int> rowid,
    });

class $$OpsEntriesTableFilterComposer
    extends Composer<_$FennDriftDatabase, $OpsEntriesTable> {
  $$OpsEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tsMs => $composableBuilder(
    column: $table.tsMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actor => $composableBuilder(
    column: $table.actor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetPath => $composableBuilder(
    column: $table.targetPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fromPath => $composableBuilder(
    column: $table.fromPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get toPath => $composableBuilder(
    column: $table.toPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OpsEntriesTableOrderingComposer
    extends Composer<_$FennDriftDatabase, $OpsEntriesTable> {
  $$OpsEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tsMs => $composableBuilder(
    column: $table.tsMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actor => $composableBuilder(
    column: $table.actor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetPath => $composableBuilder(
    column: $table.targetPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fromPath => $composableBuilder(
    column: $table.fromPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get toPath => $composableBuilder(
    column: $table.toPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorCode => $composableBuilder(
    column: $table.errorCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OpsEntriesTableAnnotationComposer
    extends Composer<_$FennDriftDatabase, $OpsEntriesTable> {
  $$OpsEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get opId =>
      $composableBuilder(column: $table.opId, builder: (column) => column);

  GeneratedColumn<int> get tsMs =>
      $composableBuilder(column: $table.tsMs, builder: (column) => column);

  GeneratedColumn<String> get actor =>
      $composableBuilder(column: $table.actor, builder: (column) => column);

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<String> get targetPath => $composableBuilder(
    column: $table.targetPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fromPath =>
      $composableBuilder(column: $table.fromPath, builder: (column) => column);

  GeneratedColumn<String> get toPath =>
      $composableBuilder(column: $table.toPath, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get errorCode =>
      $composableBuilder(column: $table.errorCode, builder: (column) => column);

  GeneratedColumn<String> get detail =>
      $composableBuilder(column: $table.detail, builder: (column) => column);
}

class $$OpsEntriesTableTableManager
    extends
        RootTableManager<
          _$FennDriftDatabase,
          $OpsEntriesTable,
          OpsEntry,
          $$OpsEntriesTableFilterComposer,
          $$OpsEntriesTableOrderingComposer,
          $$OpsEntriesTableAnnotationComposer,
          $$OpsEntriesTableCreateCompanionBuilder,
          $$OpsEntriesTableUpdateCompanionBuilder,
          (
            OpsEntry,
            BaseReferences<_$FennDriftDatabase, $OpsEntriesTable, OpsEntry>,
          ),
          OpsEntry,
          PrefetchHooks Function()
        > {
  $$OpsEntriesTableTableManager(_$FennDriftDatabase db, $OpsEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OpsEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OpsEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OpsEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> opId = const Value.absent(),
                Value<int> tsMs = const Value.absent(),
                Value<String> actor = const Value.absent(),
                Value<String> action = const Value.absent(),
                Value<String> targetPath = const Value.absent(),
                Value<String?> fromPath = const Value.absent(),
                Value<String?> toPath = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> errorCode = const Value.absent(),
                Value<String?> detail = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OpsEntriesCompanion(
                opId: opId,
                tsMs: tsMs,
                actor: actor,
                action: action,
                targetPath: targetPath,
                fromPath: fromPath,
                toPath: toPath,
                status: status,
                errorCode: errorCode,
                detail: detail,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String opId,
                required int tsMs,
                required String actor,
                required String action,
                required String targetPath,
                Value<String?> fromPath = const Value.absent(),
                Value<String?> toPath = const Value.absent(),
                required String status,
                Value<String?> errorCode = const Value.absent(),
                Value<String?> detail = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OpsEntriesCompanion.insert(
                opId: opId,
                tsMs: tsMs,
                actor: actor,
                action: action,
                targetPath: targetPath,
                fromPath: fromPath,
                toPath: toPath,
                status: status,
                errorCode: errorCode,
                detail: detail,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OpsEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$FennDriftDatabase,
      $OpsEntriesTable,
      OpsEntry,
      $$OpsEntriesTableFilterComposer,
      $$OpsEntriesTableOrderingComposer,
      $$OpsEntriesTableAnnotationComposer,
      $$OpsEntriesTableCreateCompanionBuilder,
      $$OpsEntriesTableUpdateCompanionBuilder,
      (
        OpsEntry,
        BaseReferences<_$FennDriftDatabase, $OpsEntriesTable, OpsEntry>,
      ),
      OpsEntry,
      PrefetchHooks Function()
    >;

class $FennDriftDatabaseManager {
  final _$FennDriftDatabase _db;
  $FennDriftDatabaseManager(this._db);
  $$MetaEntriesTableTableManager get metaEntries =>
      $$MetaEntriesTableTableManager(_db, _db.metaEntries);
  $$FilesEntriesTableTableManager get filesEntries =>
      $$FilesEntriesTableTableManager(_db, _db.filesEntries);
  $$FolderSummaryEntriesTableTableManager get folderSummaryEntries =>
      $$FolderSummaryEntriesTableTableManager(_db, _db.folderSummaryEntries);
  $$OpsEntriesTableTableManager get opsEntries =>
      $$OpsEntriesTableTableManager(_db, _db.opsEntries);
}
