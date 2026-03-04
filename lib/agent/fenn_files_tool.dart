import 'package:opentool_dart/opentool_client.dart';

import '../persistence/fenn_db/fenn_database.dart';
import '../services/indexing/index_query_service.dart';

class FennFilesTool implements Tool {
  static const String _opentoolVersion = '1.0.0';
  static const String _toolVersion = '0.1.0';
  static const String _toolTitle = 'fenn-files tool';
  static const String _toolDescription =
      'Tool surface for fenn-files. Provides indexed file lookup.';

  static const String _searchFilesIndexedName = 'search_files_indexed';
  static const String _notImplementedName = 'notImplemented';
  static const int _maxLimit = 500;

  final IndexQueryService _indexQueryService = IndexQueryService();

  @override
  Future<void> init() async {}

  @override
  Future<Map<String, dynamic>> call(
    String name,
    Map<String, dynamic>? arguments,
  ) async {
    if (name == _searchFilesIndexedName) {
      return _searchFilesIndexed(arguments);
    }
    if (name == _notImplementedName) {
      return <String, dynamic>{
        'status': 'not_implemented',
        'message': 'fenn-files tool is reserved and not implemented yet.',
        'arguments': arguments ?? <String, dynamic>{},
      };
    }
    return FunctionNotSupportedException(functionName: name).toJson();
  }

  @override
  Future<void> streamCall(
    String name,
    Map<String, dynamic>? arguments,
    void Function(String event, Map<String, dynamic> data) onEvent,
  ) async {
    onEvent(
      EventType.ERROR,
      FunctionNotSupportedException(functionName: name).toJson(),
    );
  }

  @override
  Future<OpenTool?> load() async {
    return OpenTool(
      opentool: _opentoolVersion,
      info: Info(
        title: _toolTitle,
        description: _toolDescription,
        version: _toolVersion,
      ),
      functions: <FunctionModel>[
        FunctionModel(
          name: _searchFilesIndexedName,
          description:
              'Search indexed files in a folder (.fenn/fenn.db) with filters.',
          parameters: <Parameter>[
            Parameter(
              name: 'folder_path',
              description:
                  'Absolute folder path already indexed by fenn-files.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            Parameter(
              name: 'name_contains',
              description: 'Optional file name keyword.',
              schema: Schema(type: SchemaType.STRING),
              required: false,
            ),
            Parameter(
              name: 'ext',
              description: 'Optional extension filter, e.g. md, png, dart.',
              schema: Schema(type: SchemaType.STRING),
              required: false,
            ),
            Parameter(
              name: 'is_directory',
              description: 'Optional type filter.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            Parameter(
              name: 'min_size',
              description: 'Optional minimum size in bytes.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'max_size',
              description: 'Optional maximum size in bytes.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'min_mtime_ms',
              description: 'Optional minimum mtime in unix milliseconds.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'max_mtime_ms',
              description: 'Optional maximum mtime in unix milliseconds.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'limit',
              description: 'Page size, default 200, max 500.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'offset',
              description: 'Page offset, default 0.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'order_by_mtime_desc',
              description: 'Sort by mtime descending when true.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
          ],
          return_: Return(
            name: 'result',
            description: 'Indexed file search result.',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _notImplementedName,
          description:
              'Placeholder function. Real fenn-files tool functions will be added later.',
          parameters: const <Parameter>[],
          return_: Return(
            name: 'result',
            description: 'Placeholder response payload',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
      ],
    );
  }

  @override
  Future<void> dispose() async {}

  Future<Map<String, dynamic>> _searchFilesIndexed(
    Map<String, dynamic>? arguments,
  ) async {
    final args = arguments ?? <String, dynamic>{};
    final folderPath = _asString(args['folder_path'])?.trim();
    if (folderPath == null || folderPath.isEmpty) {
      return <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{
          'code': 'invalid_argument',
          'message': 'folder_path is required.',
        },
      };
    }

    final limit = _clampLimit(_asInt(args['limit']) ?? 200);
    final offset = (_asInt(args['offset']) ?? 0).clamp(0, 1 << 31);
    final query = FileIndexQuery(
      nameContains: _asString(args['name_contains']),
      extEquals: _asString(args['ext']),
      isDirectory: _asBool(args['is_directory']),
      minSize: _asInt(args['min_size']),
      maxSize: _asInt(args['max_size']),
      minMtimeMs: _asInt(args['min_mtime_ms']),
      maxMtimeMs: _asInt(args['max_mtime_ms']),
      limit: limit,
      offset: offset,
      orderByMtimeDesc: _asBool(args['order_by_mtime_desc']) ?? true,
    );

    try {
      final rows = await _indexQueryService.queryFolder(
        folderPath: folderPath,
        query: query,
      );
      return <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'folder_path': folderPath,
          'count': rows.length,
          'limit': limit,
          'offset': offset,
          'items': rows
              .map(
                (row) => <String, dynamic>{
                  'path': row.path,
                  'name': row.name,
                  'ext': row.ext,
                  'is_directory': row.isDirectory,
                  'size': row.size,
                  'mtime_ms': row.mtimeMs,
                  'indexed_at_ms': row.indexedAtMs,
                },
              )
              .toList(growable: false),
        },
      };
    } catch (e) {
      return <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{
          'code': 'search_failed',
          'message': e.toString(),
        },
      };
    }
  }

  static int _clampLimit(int raw) {
    if (raw < 1) {
      return 1;
    }
    if (raw > _maxLimit) {
      return _maxLimit;
    }
    return raw;
  }

  static String? _asString(dynamic value) {
    if (value is String) {
      return value;
    }
    return null;
  }

  static int? _asInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  static bool? _asBool(dynamic value) {
    if (value is bool) {
      return value;
    }
    if (value is String) {
      if (value.toLowerCase() == 'true') {
        return true;
      }
      if (value.toLowerCase() == 'false') {
        return false;
      }
    }
    return null;
  }
}
