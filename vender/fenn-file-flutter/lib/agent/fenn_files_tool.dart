import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:opentool_dart/opentool_client.dart';

import '../persistence/fenn_db/fenn_database.dart';
import '../services/file_open_service.dart';
import '../services/indexing/index_query_service.dart';

class FennFilesTool implements Tool {
  FennFilesTool({
    String? initialCwd,
    Future<void> Function()? onFilesChanged,
    Future<bool> Function(String path)? onOpenPath,
    Future<List<OpenWithApp>> Function(String path)? onListOpenWithApps,
    Future<bool> Function({required String path, required String appPath})?
    onOpenWithPath,
    Future<bool> Function({
      required String directoryPath,
      required String appPath,
    })?
    onOpenDirectoryInTerminal,
    Future<bool> Function(String input)? onPtyInput,
    Future<bool> Function(String path)? onNavigateToDirectory,
  }) : _cwd = initialCwd,
       _onFilesChanged = onFilesChanged,
       _onNavigateToDirectory = onNavigateToDirectory,
       _onOpenPath = onOpenPath ?? FileOpenService.open,
       _onListOpenWithApps =
           onListOpenWithApps ?? FileOpenService.listOpenWithApps,
       _onOpenWithPath = onOpenWithPath ?? FileOpenService.openWith,
       _onOpenDirectoryInTerminal =
           onOpenDirectoryInTerminal ?? FileOpenService.openDirectoryInTerminal,
       _onPtyInput = onPtyInput;

  static const String _opentoolVersion = '1.0.0';
  static const String _toolVersion = '0.1.0';
  static const String _toolTitle = 'fenn-files tool';
  static const String _toolDescription =
      'Tool surface for fenn-files. Provides indexed file lookup.';

  static const String _pwdName = 'pwd';
  static const String _cdName = 'cd';
  static const String _lsName = 'ls';
  static const String _treeName = 'tree';
  static const String _mkdirName = 'mkdir';
  static const String _createFileName = 'create_file';
  static const String _readFileName = 'read_file';
  static const String _runSafeCommandName = 'run_safe_command';
  static const String _ptyInputName = 'pty_input';
  static const String _findName = 'find';
  static const String _globName = 'glob';
  static const String _fileStatName = 'file_stat';
  static const String _openFileName = 'open_file';
  static const String _listOpenWithAppsName = 'list_open_with_apps';
  static const String _openWithName = 'open_with';
  static const String _openInTerminalName = 'open_in_terminal';
  static const String _defaultMacOsTerminalAppPath =
      '/Applications/Utilities/Terminal.app';
  static const String _cpName = 'cp';
  static const String _mvName = 'mv';
  static const String _rmName = 'rm';
  static const String _cpManyName = 'cp_many';
  static const String _mvManyName = 'mv_many';
  static const String _rmManyName = 'rm_many';
  static const String _searchFilesIndexedName = 'search_files_indexed';
  static const int _maxLimit = 500;
  static const int _defaultListLimit = 200;
  static const int _defaultTreeLimit = 500;
  static const int _defaultTreeDepth = 2;
  static const int _defaultReadMaxBytes = 64 * 1024;
  static const int _maxCommandOutputBytes = 64 * 1024;
  static const Duration _commandTimeout = Duration(seconds: 30);
  static const Set<String> _safeCommands = <String>{
    'pwd',
    'ls',
    'tree',
    'rg',
    'cat',
    'sed',
    'head',
    'tail',
    'stat',
    'file',
    'which',
    'realpath',
    'dirname',
    'basename',
    'wc',
    'mdls',
    'du',
    'find',
    'xattr',
  };

  final IndexQueryService _indexQueryService = IndexQueryService();
  final Future<void> Function()? _onFilesChanged;
  final Future<bool> Function(String path)? _onNavigateToDirectory;
  final Future<bool> Function(String path) _onOpenPath;
  final Future<List<OpenWithApp>> Function(String path) _onListOpenWithApps;
  final Future<bool> Function({required String path, required String appPath})
  _onOpenWithPath;
  final Future<bool> Function({
    required String directoryPath,
    required String appPath,
  })
  _onOpenDirectoryInTerminal;
  Future<bool> Function(String input)? _onPtyInput;
  String? _cwd;
  String? _workspaceRoot;

  @override
  Future<void> init() async {
    _cwd = Directory.current.path;
    _workspaceRoot = _cwd;
  }

  @override
  Future<Map<String, dynamic>> call(
    String name,
    Map<String, dynamic>? arguments,
  ) async {
    if (name == _pwdName) {
      return _pwd();
    }
    if (name == _cdName) {
      return await _cd(arguments);
    }
    if (name == _lsName) {
      return _ls(arguments);
    }
    if (name == _treeName) {
      return _tree(arguments);
    }
    if (name == _mkdirName) {
      return _mkdir(arguments);
    }
    if (name == _createFileName) {
      return _createFile(arguments);
    }
    if (name == _readFileName) {
      return _readFile(arguments);
    }
    if (name == _runSafeCommandName) {
      return _runSafeCommand(arguments);
    }
    if (name == _ptyInputName) {
      return _ptyInput(arguments);
    }
    if (name == _findName) {
      return _find(arguments);
    }
    if (name == _globName) {
      return _glob(arguments);
    }
    if (name == _fileStatName) {
      return _fileStat(arguments);
    }
    if (name == _openFileName) {
      return _openFile(arguments);
    }
    if (name == _listOpenWithAppsName) {
      return _listOpenWithApps(arguments);
    }
    if (name == _openWithName) {
      return _openWith(arguments);
    }
    if (name == _openInTerminalName) {
      return _openInTerminal(arguments);
    }
    if (name == _cpName) {
      return _cp(arguments);
    }
    if (name == _mvName) {
      return _mv(arguments);
    }
    if (name == _rmName) {
      return _rm(arguments);
    }
    if (name == _cpManyName) {
      return _copyOrMoveMany(arguments, move: false);
    }
    if (name == _mvManyName) {
      return _copyOrMoveMany(arguments, move: true);
    }
    if (name == _rmManyName) {
      return _rmMany(arguments);
    }
    if (name == _searchFilesIndexedName) {
      return _searchFilesIndexed(arguments);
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
          name: _pwdName,
          description: 'Get current working directory used by the tool.',
          parameters: const <Parameter>[],
          return_: Return(
            name: 'PwdResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _cdName,
          description: 'Change current working directory used by the tool.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Target directory path. Supports relative path and ~.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
          ],
          return_: Return(
            name: 'CdResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _lsName,
          description:
              'List entries under current directory or target directory.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Optional target directory path. Default is current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: false,
            ),
            Parameter(
              name: 'show_hidden',
              description: 'Whether to include hidden files.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            Parameter(
              name: 'max_entries',
              description: 'Maximum entries returned. Default 200.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'all',
              description:
                  'Whether to return full metadata for each entry, including size and mtime (UTC ISO-8601 modified time).',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            Parameter(
              name: 'recursive',
              description: 'Whether to recursively list subdirectories.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            Parameter(
              name: 'max_depth',
              description:
                  'Maximum recursion depth when recursive is true. Default 4.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'sort_by',
              description: 'Sort key: name, size, or time (mtime).',
              schema: Schema(
                type: SchemaType.STRING,
                enum_: <String>['name', 'size', 'time'],
              ),
              required: false,
            ),
            Parameter(
              name: 'sort_order',
              description: 'Sort order: asc or desc.',
              schema: Schema(
                type: SchemaType.STRING,
                enum_: <String>['asc', 'desc'],
              ),
              required: false,
            ),
            Parameter(
              name: 'top_k',
              description:
                  'Optional number of top results to return after sorting.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'absolute_path',
              description:
                  'Whether to include absolute path in each entry. Default false.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
          ],
          return_: Return(
            name: 'LsResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _treeName,
          description:
              'List directory tree entries from current directory or target directory.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Optional target directory path. Default is current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: false,
            ),
            Parameter(
              name: 'show_hidden',
              description: 'Whether to include hidden files.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            Parameter(
              name: 'max_depth',
              description: 'Maximum recursion depth. Default 2.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'max_entries',
              description: 'Maximum entries returned. Default 500.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
          ],
          return_: Return(
            name: 'TreeResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _mkdirName,
          description: 'Create a directory.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Directory path to create, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            Parameter(
              name: 'recursive',
              description: 'Whether to create missing parent directories.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'MkdirResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _createFileName,
          description:
              'Create an empty file. Use this instead of the terminal when the user asks to create a file.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'File path to create, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            Parameter(
              name: 'recursive',
              description: 'Whether to create missing parent directories.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'CreateFileResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _readFileName,
          description:
              'Read UTF-8 text content from a file. Returns truncated content when needed.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'File path to read, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            Parameter(
              name: 'offset',
              description: 'Byte offset to start reading from. Default 0.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'max_bytes',
              description: 'Maximum bytes to read. Default 65536.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
          ],
          return_: Return(
            name: 'ReadFileResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _runSafeCommandName,
          description:
              'Run a non-interactive command with a restricted allowlist. Returns stdout/stderr once the process exits.',
          parameters: <Parameter>[
            Parameter(
              name: 'command',
              description: 'Command enum name.',
              schema: Schema(
                type: SchemaType.STRING,
                enum_: _safeCommands.toList(growable: false),
              ),
              required: true,
            ),
            Parameter(
              name: 'args',
              description:
                  'Optional argument list. Pass each flag as a separate item (for example, use "-s", "-h" instead of "-sh").',
              schema: Schema(
                type: SchemaType.ARRAY,
                items: Schema(type: SchemaType.STRING),
              ),
              required: false,
            ),
            Parameter(
              name: 'cwd',
              description:
                  'Optional working directory. Must be inside allowed roots.',
              schema: Schema(type: SchemaType.STRING),
              required: false,
            ),
          ],
          return_: Return(
            name: 'RunSafeCommandResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _ptyInputName,
          description:
              'Insert text into the currently active embedded terminal. This only types into the terminal and does not execute unless the input includes a newline.',
          parameters: <Parameter>[
            Parameter(
              name: 'input',
              description:
                  'Text to send to the active terminal. Include "\\n" only if execution should happen.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
          ],
          return_: Return(
            name: 'PtyInputResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _findName,
          description: 'Recursively find files or directories by filters.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Optional root directory path. Default is current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: false,
            ),
            Parameter(
              name: 'name_contains',
              description: 'Optional name substring filter.',
              schema: Schema(type: SchemaType.STRING),
              required: false,
            ),
            Parameter(
              name: 'ext',
              description: 'Optional extension filter without leading dot.',
              schema: Schema(type: SchemaType.STRING),
              required: false,
            ),
            Parameter(
              name: 'is_directory',
              description: 'Optional directory/file type filter.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            Parameter(
              name: 'show_hidden',
              description: 'Whether to include hidden files and directories.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            Parameter(
              name: 'max_depth',
              description: 'Maximum recursion depth. Default 4.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'max_entries',
              description: 'Maximum entries returned. Default 200.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'absolute_path',
              description:
                  'Whether to include absolute path in each entry. Default false.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
          ],
          return_: Return(
            name: 'FindResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _globName,
          description:
              'Recursively match files or directories by glob pattern such as **/*.md or src/*.dart.',
          parameters: <Parameter>[
            Parameter(
              name: 'pattern',
              description: 'Glob pattern to match.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            Parameter(
              name: 'path',
              description:
                  'Optional root directory path. Default is current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: false,
            ),
            Parameter(
              name: 'show_hidden',
              description: 'Whether to include hidden files and directories.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
            Parameter(
              name: 'max_depth',
              description: 'Maximum recursion depth. Default 8.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'max_entries',
              description: 'Maximum entries returned. Default 200.',
              schema: Schema(type: SchemaType.INTEGER),
              required: false,
            ),
            Parameter(
              name: 'absolute_path',
              description:
                  'Whether to include absolute path in each entry. Default false.',
              schema: Schema(type: SchemaType.BOOLEAN),
              required: false,
            ),
          ],
          return_: Return(
            name: 'GlobResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _fileStatName,
          description:
              'Get metadata for a single file or directory. mtime is UTC ISO-8601 modified time.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Target path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
          ],
          return_: Return(
            name: 'FileStatResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _openFileName,
          description: 'Open a file or directory with the system default app.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Target file or directory path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'OpenFileResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _listOpenWithAppsName,
          description:
              'List apps that can open a file or directory, including the default app when available.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Target file or directory path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
          ],
          return_: Return(
            name: 'ListOpenWithAppsResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _openWithName,
          description: 'Open a file or directory with a specific app.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Target file or directory path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            Parameter(
              name: 'app_path',
              description: 'Absolute path of the app executable or app bundle.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'OpenWithResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _openInTerminalName,
          description: 'Open a directory in the system Terminal app.',
          parameters: <Parameter>[
            Parameter(
              name: 'directory_path',
              description:
                  'Target directory path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'OpenInTerminalResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _cpName,
          description:
              'Copy a file or directory into a target directory or target path.',
          parameters: <Parameter>[
            Parameter(
              name: 'source_path',
              description:
                  'Source path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            Parameter(
              name: 'destination_path',
              description:
                  'Destination directory or full destination path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'CopyResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _mvName,
          description:
              'Move or rename a file or directory into a target directory or target path.',
          parameters: <Parameter>[
            Parameter(
              name: 'source_path',
              description:
                  'Source path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            Parameter(
              name: 'destination_path',
              description:
                  'Destination directory or full destination path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'MoveResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _rmName,
          description:
              'Move a file or directory to trash. This is not permanent deletion.',
          parameters: <Parameter>[
            Parameter(
              name: 'path',
              description:
                  'Target path, absolute or relative to current directory.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'RemoveResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _cpManyName,
          description: 'Copy multiple files or directories to a target path.',
          parameters: <Parameter>[
            Parameter(
              name: 'source_paths',
              description: 'Source paths to copy.',
              schema: Schema(
                type: SchemaType.ARRAY,
                items: Schema(type: SchemaType.STRING),
              ),
              required: true,
            ),
            Parameter(
              name: 'destination_path',
              description:
                  'Destination directory or full destination path for a single source.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'CopyManyResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _mvManyName,
          description: 'Move multiple files or directories to a target path.',
          parameters: <Parameter>[
            Parameter(
              name: 'source_paths',
              description: 'Source paths to move.',
              schema: Schema(
                type: SchemaType.ARRAY,
                items: Schema(type: SchemaType.STRING),
              ),
              required: true,
            ),
            Parameter(
              name: 'destination_path',
              description:
                  'Destination directory or full destination path for a single source.',
              schema: Schema(type: SchemaType.STRING),
              required: true,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'MoveManyResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
        FunctionModel(
          name: _rmManyName,
          description:
              'Move multiple files or directories to trash. This is not permanent deletion.',
          parameters: <Parameter>[
            Parameter(
              name: 'paths',
              description: 'Target paths to move to trash.',
              schema: Schema(
                type: SchemaType.ARRAY,
                items: Schema(type: SchemaType.STRING),
              ),
              required: true,
            ),
            _purposeParameter(),
          ],
          return_: Return(
            name: 'RemoveManyResult',
            schema: Schema(type: SchemaType.OBJECT),
          ),
        ),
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
      ],
    );
  }

  @override
  Future<void> dispose() async {}

  void setPtyInputHandler(Future<bool> Function(String input)? handler) {
    _onPtyInput = handler;
  }

  void setWorkingDirectory(String path) {
    if (path.trim().isEmpty) {
      return;
    }
    final directory = Directory(path);
    if (!directory.existsSync()) {
      return;
    }
    _cwd = directory.absolute.path;
  }

  Map<String, dynamic> _pwd() {
    return <String, dynamic>{'cwd': _currentCwd};
  }

  Future<Map<String, dynamic>> _cd(Map<String, dynamic>? arguments) async {
    final path = _asString(arguments?['path'])?.trim();
    if (path == null || path.isEmpty) {
      return _invalidArgument('path is required.');
    }

    final resolvedPath = _resolvePath(path);
    final directory = Directory(resolvedPath);
    if (!directory.existsSync()) {
      return _invalidArgument('Directory does not exist: $resolvedPath');
    }

    setWorkingDirectory(directory.absolute.path);
    final navigate = _onNavigateToDirectory;
    if (navigate != null) {
      await navigate(_currentCwd);
    }
    return <String, dynamic>{'cwd': _currentCwd};
  }

  Map<String, dynamic> _ls(Map<String, dynamic>? arguments) {
    final requestedPath = _asString(arguments?['path'])?.trim();
    final resolvedPath = _resolvePath(requestedPath);
    final queryUsesAbsolutePath = _isAbsoluteQueryPath(requestedPath);
    final directory = Directory(resolvedPath);
    if (!directory.existsSync()) {
      return _invalidArgument('Directory does not exist: $resolvedPath');
    }

    final showHidden = _asBool(arguments?['show_hidden']) ?? false;
    final all = _asBool(arguments?['all']) ?? false;
    final recursive = _asBool(arguments?['recursive']) ?? false;
    final includeAbsolutePath =
        (_asBool(arguments?['absolute_path']) ?? false) ||
        queryUsesAbsolutePath;
    final includeRelativePath = !queryUsesAbsolutePath;
    final maxEntries = _clampPositive(
      _asInt(arguments?['max_entries']),
      defaultValue: _defaultListLimit,
      maxValue: _maxLimit,
    );
    final maxDepth = _clampPositive(
      _asInt(arguments?['max_depth']),
      defaultValue: 4,
      maxValue: 64,
    );
    final sortBy = _normalizeSortBy(arguments?['sort_by']);
    final sortOrder = _normalizeSortOrder(arguments?['sort_order']);
    final includeBytes = all || sortBy == 'size';
    final includeMtime = all || sortBy == 'time';
    final requiresFullRecursiveScan =
        recursive && (sortBy == 'size' || sortBy == 'time');
    final topK = arguments?.containsKey('top_k') == true
        ? _clampPositive(
            _asInt(arguments?['top_k']),
            defaultValue: maxEntries,
            maxValue: _maxLimit,
          )
        : null;
    final entries = recursive
        ? _listDirectoryRecursive(
            directory,
            showHidden: showHidden,
            maxEntries: requiresFullRecursiveScan ? null : maxEntries,
            maxDepth: maxDepth,
            includeBytes: includeBytes,
            includeMtime: includeMtime,
            includeAbsolutePath: includeAbsolutePath,
            includeRelativePath: includeRelativePath,
          )
        : _listDirectory(
            directory,
            showHidden: showHidden,
            maxEntries: maxEntries,
            includeBytes: includeBytes,
            includeMtime: includeMtime,
            includeAbsolutePath: includeAbsolutePath,
            includeRelativePath: includeRelativePath,
          );
    final sortedEntries = _sortEntries(
      entries,
      sortBy: sortBy,
      sortOrder: sortOrder,
    );
    final limitedEntries = topK == null
        ? sortedEntries
        : sortedEntries.take(topK).toList(growable: false);
    final compactEntries = _compactEntries(limitedEntries);

    return <String, dynamic>{
      'path': directory.absolute.path,
      if (arguments?.containsKey('sort_by') == true) 'sort_by': sortBy,
      if (arguments?.containsKey('sort_order') == true) 'sort_order': sortOrder,
      ...?(topK == null ? null : <String, dynamic>{'top_k': topK}),
      'entries': compactEntries,
    };
  }

  Map<String, dynamic> _tree(Map<String, dynamic>? arguments) {
    final requestedPath = _asString(arguments?['path'])?.trim();
    final resolvedPath = _resolvePath(requestedPath);
    final queryUsesAbsolutePath = _isAbsoluteQueryPath(requestedPath);
    final directory = Directory(resolvedPath);
    if (!directory.existsSync()) {
      return _invalidArgument('Directory does not exist: $resolvedPath');
    }

    final showHidden = _asBool(arguments?['show_hidden']) ?? false;
    final maxDepth = _clampPositive(
      _asInt(arguments?['max_depth']),
      defaultValue: _defaultTreeDepth,
      maxValue: 32,
    );
    final maxEntries = _clampPositive(
      _asInt(arguments?['max_entries']),
      defaultValue: _defaultTreeLimit,
      maxValue: _maxLimit,
    );
    final entries = _listTree(
      directory,
      showHidden: showHidden,
      maxDepth: maxDepth,
      maxEntries: maxEntries,
      includeAbsolutePath: queryUsesAbsolutePath,
    );

    return <String, dynamic>{
      'path': directory.absolute.path,
      'entries': entries,
    };
  }

  Future<Map<String, dynamic>> _mkdir(Map<String, dynamic>? arguments) async {
    final path = _asString(arguments?['path'])?.trim();
    if (path == null || path.isEmpty) {
      return _invalidArgument('path is required.');
    }

    final recursive = _asBool(arguments?['recursive']) ?? true;
    final resolvedPath = _resolvePath(path);
    try {
      final directory = await Directory(
        resolvedPath,
      ).create(recursive: recursive);
      await _notifyFilesChanged();
      return <String, dynamic>{
        'path': directory.absolute.path,
        'created': true,
      };
    } catch (e) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'mkdir_failed',
          'message': e.toString(),
        },
      };
    }
  }

  Future<Map<String, dynamic>> _createFile(
    Map<String, dynamic>? arguments,
  ) async {
    final path = _asString(arguments?['path'])?.trim();
    if (path == null || path.isEmpty) {
      return _invalidArgument('path is required.');
    }

    final recursive = _asBool(arguments?['recursive']) ?? true;
    final resolvedPath = _resolvePath(path);
    final type = FileSystemEntity.typeSync(resolvedPath, followLinks: false);
    if (type != FileSystemEntityType.notFound) {
      return _invalidArgument('Path already exists: $resolvedPath');
    }

    try {
      final file = File(resolvedPath);
      if (recursive) {
        await file.parent.create(recursive: true);
      }
      await file.create(recursive: false);
      await _notifyFilesChanged();
      return <String, dynamic>{
        'path': file.absolute.path,
        'created': true,
      };
    } catch (e) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'create_file_failed',
          'message': e.toString(),
        },
      };
    }
  }

  Future<Map<String, dynamic>> _readFile(
    Map<String, dynamic>? arguments,
  ) async {
    final path = _asString(arguments?['path'])?.trim();
    if (path == null || path.isEmpty) {
      return _invalidArgument('path is required.');
    }

    final resolvedPath = _resolvePath(path);
    final type = FileSystemEntity.typeSync(resolvedPath, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return _invalidArgument('Path does not exist: $resolvedPath');
    }
    if (type == FileSystemEntityType.directory) {
      return _invalidArgument('Path is a directory: $resolvedPath');
    }

    final offset = (_asInt(arguments?['offset']) ?? 0).clamp(0, 1 << 31);
    final maxBytes = _clampPositive(
      _asInt(arguments?['max_bytes']),
      defaultValue: _defaultReadMaxBytes,
      maxValue: 1024 * 1024,
    );

    try {
      final file = File(resolvedPath);
      final bytes = await file.readAsBytes();
      final safeOffset = offset > bytes.length ? bytes.length : offset;
      final end = (safeOffset + maxBytes).clamp(0, bytes.length);
      final slice = bytes.sublist(safeOffset, end);
      return <String, dynamic>{
        'path': resolvedPath,
        'offset': safeOffset,
        'bytes': bytes.length,
        'read_bytes': slice.length,
        'truncated': end < bytes.length,
        'content': utf8.decode(slice, allowMalformed: true),
      };
    } catch (e) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'read_failed',
          'message': e.toString(),
        },
      };
    }
  }

  Future<Map<String, dynamic>> _runSafeCommand(
    Map<String, dynamic>? arguments,
  ) async {
    final args = arguments ?? <String, dynamic>{};
    final rawCommand = args['command'];
    final providedArgs = _asStringList(args['args']);
    final cwdInput = _asString(args['cwd'])?.trim();

    if (rawCommand is! String || rawCommand.trim().isEmpty) {
      return _invalidArgument('command must be a non-empty string enum.');
    }

    final command = rawCommand.trim();
    final commandArgs = providedArgs;
    if (!_safeCommands.contains(command)) {
      return _invalidArgument('command not allowed: $command');
    }

    final resolvedCwd = _resolveAllowedCwd(cwdInput);
    if (resolvedCwd == null) {
      return _invalidArgument('cwd is outside allowed roots.');
    }
    final validationError = _validateCommandArgs(
      command: command,
      args: commandArgs,
      cwd: resolvedCwd,
    );
    if (validationError != null) {
      return _invalidArgument(validationError);
    }

    try {
      final result = await Process.run(
        command,
        commandArgs,
        workingDirectory: resolvedCwd,
        runInShell: false,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      ).timeout(_commandTimeout);

      final stdoutText = _truncateOutput(result.stdout?.toString() ?? '');
      final stderrText = _truncateOutput(result.stderr?.toString() ?? '');

      return <String, dynamic>{
        'command': command,
        'args': commandArgs,
        'cwd': resolvedCwd,
        'exit_code': result.exitCode,
        'stdout': stdoutText.text,
        'stderr': stderrText.text,
        if (stdoutText.truncated || stderrText.truncated) 'truncated': true,
      };
    } on TimeoutException {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'command_timeout',
          'message': 'Command timed out after ${_commandTimeout.inSeconds}s.',
        },
      };
    } catch (e) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'command_failed',
          'message': e.toString(),
        },
      };
    }
  }

  Map<String, dynamic> _find(Map<String, dynamic>? arguments) {
    final requestedPath = _asString(arguments?['path'])?.trim();
    final resolvedPath = _resolvePath(requestedPath);
    final queryUsesAbsolutePath = _isAbsoluteQueryPath(requestedPath);
    final directory = Directory(resolvedPath);
    if (!directory.existsSync()) {
      return _invalidArgument('Directory does not exist: $resolvedPath');
    }

    final nameContains = _asString(arguments?['name_contains'])?.toLowerCase();
    final ext = _asString(arguments?['ext'])?.toLowerCase();
    final isDirectory = _asBool(arguments?['is_directory']);
    final showHidden = _asBool(arguments?['show_hidden']) ?? false;
    final includeAbsolutePath =
        (_asBool(arguments?['absolute_path']) ?? false) ||
        queryUsesAbsolutePath;
    final includeRelativePath = !queryUsesAbsolutePath;
    final maxDepth = _clampPositive(
      _asInt(arguments?['max_depth']),
      defaultValue: 4,
      maxValue: 32,
    );
    final maxEntries = _clampPositive(
      _asInt(arguments?['max_entries']),
      defaultValue: _defaultListLimit,
      maxValue: _maxLimit,
    );

    final entries = _walkDirectory(
      root: directory,
      showHidden: showHidden,
      maxDepth: maxDepth,
      maxEntries: maxEntries,
      matcher:
          ({
            required String name,
            required bool isDir,
            required int depth,
            required String path,
          }) {
            if (nameContains != null &&
                !name.toLowerCase().contains(nameContains)) {
              return false;
            }
            if (ext != null && _extension(name).toLowerCase() != ext) {
              return false;
            }
            if (isDirectory != null && isDir != isDirectory) {
              return false;
            }
            return true;
          },
      includeBytes: false,
      includeMtime: false,
      includeAbsolutePath: includeAbsolutePath,
      includeRelativePath: includeRelativePath,
    );

    return <String, dynamic>{
      'path': directory.absolute.path,
      'entries': _compactEntries(entries),
    };
  }

  Map<String, dynamic> _glob(Map<String, dynamic>? arguments) {
    final pattern = _asString(arguments?['pattern'])?.trim();
    if (pattern == null || pattern.isEmpty) {
      return _invalidArgument('pattern is required.');
    }

    final requestedPath = _asString(arguments?['path'])?.trim();
    final resolvedPath = _resolvePath(requestedPath);
    final queryUsesAbsolutePath = _isAbsoluteQueryPath(requestedPath);
    final directory = Directory(resolvedPath);
    if (!directory.existsSync()) {
      return _invalidArgument('Directory does not exist: $resolvedPath');
    }

    final showHidden = _asBool(arguments?['show_hidden']) ?? false;
    final includeAbsolutePath =
        (_asBool(arguments?['absolute_path']) ?? false) ||
        queryUsesAbsolutePath;
    final includeRelativePath = !queryUsesAbsolutePath;
    final maxDepth = _clampPositive(
      _asInt(arguments?['max_depth']),
      defaultValue: 8,
      maxValue: 64,
    );
    final maxEntries = _clampPositive(
      _asInt(arguments?['max_entries']),
      defaultValue: _defaultListLimit,
      maxValue: _maxLimit,
    );
    final matcher = _globToRegExp(pattern);
    final rootPath = directory.absolute.path;

    final entries = _walkDirectory(
      root: directory,
      showHidden: showHidden,
      maxDepth: maxDepth,
      maxEntries: maxEntries,
      matcher:
          ({
            required String name,
            required bool isDir,
            required int depth,
            required String path,
          }) {
            final relative = _relativePath(path, rootPath);
            return matcher.hasMatch(relative.replaceAll('\\', '/'));
          },
      includeBytes: false,
      includeMtime: false,
      includeAbsolutePath: includeAbsolutePath,
      includeRelativePath: includeRelativePath,
    );

    return <String, dynamic>{
      'path': rootPath,
      'pattern': pattern,
      'entries': _compactEntries(entries),
    };
  }

  Map<String, dynamic> _fileStat(Map<String, dynamic>? arguments) {
    final path = _asString(arguments?['path'])?.trim();
    if (path == null || path.isEmpty) {
      return _invalidArgument('path is required.');
    }

    final resolvedPath = _resolvePath(path);
    final entityType = FileSystemEntity.typeSync(
      resolvedPath,
      followLinks: false,
    );
    if (entityType == FileSystemEntityType.notFound) {
      return _invalidArgument('Path does not exist: $resolvedPath');
    }

    final stat = FileStat.statSync(resolvedPath);
    return <String, dynamic>{
      'path': resolvedPath,
      if (entityType == FileSystemEntityType.directory) 'is_dir': true,
      'mtime': stat.modified.toUtc().toIso8601String(),
      'bytes': stat.size,
    };
  }

  Future<Map<String, dynamic>> _openFile(
    Map<String, dynamic>? arguments,
  ) async {
    final path = _asString(arguments?['path'])?.trim();
    if (path == null || path.isEmpty) {
      return _invalidArgument('path is required.');
    }

    final resolvedPath = _resolvePath(path);
    final type = FileSystemEntity.typeSync(resolvedPath, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return _invalidArgument('Path does not exist: $resolvedPath');
    }

    final opened = await _onOpenPath(resolvedPath);
    if (!opened) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'open_failed',
          'message': 'Failed to open path: $resolvedPath',
        },
      };
    }

    return <String, dynamic>{'path': resolvedPath, 'opened': true};
  }

  Future<Map<String, dynamic>> _listOpenWithApps(
    Map<String, dynamic>? arguments,
  ) async {
    final path = _asString(arguments?['path'])?.trim();
    if (path == null || path.isEmpty) {
      return _invalidArgument('path is required.');
    }

    final resolvedPath = _resolvePath(path);
    final type = FileSystemEntity.typeSync(resolvedPath, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return _invalidArgument('Path does not exist: $resolvedPath');
    }

    final apps = await _onListOpenWithApps(resolvedPath);
    return <String, dynamic>{
      'path': resolvedPath,
      'apps': apps
          .map(
            (app) => <String, dynamic>{
              'name': app.name,
              'path': app.path,
              if (app.version != null) 'version': app.version,
              if (app.isDefault) 'is_default': true,
            },
          )
          .toList(growable: false),
    };
  }

  Future<Map<String, dynamic>> _openWith(
    Map<String, dynamic>? arguments,
  ) async {
    final path = _asString(arguments?['path'])?.trim();
    final appPath = _asString(arguments?['app_path'])?.trim();
    if (path == null || path.isEmpty) {
      return _invalidArgument('path is required.');
    }
    if (appPath == null || appPath.isEmpty) {
      return _invalidArgument('app_path is required.');
    }

    final resolvedPath = _resolvePath(path);
    final type = FileSystemEntity.typeSync(resolvedPath, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return _invalidArgument('Path does not exist: $resolvedPath');
    }

    final opened = await _onOpenWithPath(path: resolvedPath, appPath: appPath);
    if (!opened) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'open_with_failed',
          'message': 'Failed to open path with app: $resolvedPath',
        },
      };
    }

    return <String, dynamic>{
      'path': resolvedPath,
      'app_path': appPath,
      'opened': true,
    };
  }

  Future<Map<String, dynamic>> _openInTerminal(
    Map<String, dynamic>? arguments,
  ) async {
    final directoryPath = _asString(arguments?['directory_path'])?.trim();
    if (directoryPath == null || directoryPath.isEmpty) {
      return _invalidArgument('directory_path is required.');
    }

    final resolvedDirectoryPath = _resolvePath(directoryPath);
    if (!Directory(resolvedDirectoryPath).existsSync()) {
      return _invalidArgument(
        'Directory does not exist: $resolvedDirectoryPath',
      );
    }

    final opened = await _onOpenDirectoryInTerminal(
      directoryPath: resolvedDirectoryPath,
      appPath: _defaultMacOsTerminalAppPath,
    );
    if (!opened) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'open_in_terminal_failed',
          'message':
              'Failed to open directory in terminal app: $resolvedDirectoryPath',
        },
      };
    }

    return <String, dynamic>{
      'directory_path': resolvedDirectoryPath,
      'app_path': _defaultMacOsTerminalAppPath,
      'opened': true,
    };
  }

  Future<Map<String, dynamic>> _ptyInput(
    Map<String, dynamic>? arguments,
  ) async {
    final input = _asString(arguments?['input'])?.trim();
    if (input == null || input.isEmpty) {
      return _invalidArgument('input is required.');
    }

    final callback = _onPtyInput;
    if (callback == null) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'pty_input_unavailable',
          'message': 'PTY input bridge is not available.',
        },
      };
    }

    final accepted = await callback(input);
    if (!accepted) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'pty_input_failed',
          'message': 'No active terminal is available to receive input.',
        },
      };
    }

    return <String, dynamic>{
      'input': input,
      'accepted': true,
      'status': 'queued_in_terminal',
      'executed': false,
      'waiting_for_user_execution': !input.contains('\n'),
      'message': input.contains('\n')
          ? 'Input was sent to the embedded terminal, including newline.'
          : 'Input was sent to the embedded terminal and is waiting for the user to execute it.',
    };
  }

  Future<Map<String, dynamic>> _cp(Map<String, dynamic>? arguments) async {
    return _copyOrMove(arguments, move: false, notifyFilesChanged: true);
  }

  Future<Map<String, dynamic>> _mv(Map<String, dynamic>? arguments) async {
    return _copyOrMove(arguments, move: true, notifyFilesChanged: true);
  }

  Future<Map<String, dynamic>> _rm(
    Map<String, dynamic>? arguments, {
    bool notifyFilesChanged = true,
  }) async {
    final path = _asString(arguments?['path'])?.trim();
    if (path == null || path.isEmpty) {
      return _invalidArgument('path is required.');
    }

    final sourcePath = _resolvePath(path);
    final type = FileSystemEntity.typeSync(sourcePath, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return _invalidArgument('Path does not exist: $sourcePath');
    }

    final trashPath = await _movePathToTrash(sourcePath, type);
    if (notifyFilesChanged) {
      await _notifyFilesChanged();
    }
    return <String, dynamic>{
      'path': sourcePath,
      'trashed_path': trashPath,
      'success': true,
    };
  }

  Future<Map<String, dynamic>> _copyOrMoveMany(
    Map<String, dynamic>? arguments, {
    required bool move,
  }) async {
    final sourcePaths = _asStringList(arguments?['source_paths']);
    final destinationPath = _asString(arguments?['destination_path'])?.trim();
    if (sourcePaths.isEmpty) {
      return _invalidArgument('source_paths is required.');
    }
    if (destinationPath == null || destinationPath.isEmpty) {
      return _invalidArgument('destination_path is required.');
    }

    final resolvedDestinationPath = _resolvePath(destinationPath);
    if (sourcePaths.length > 1) {
      final destinationType = FileSystemEntity.typeSync(
        resolvedDestinationPath,
        followLinks: false,
      );
      if (destinationType == FileSystemEntityType.notFound) {
        await Directory(resolvedDestinationPath).create(recursive: true);
      } else if (destinationType != FileSystemEntityType.directory) {
        return _invalidArgument(
          'destination_path must be a directory when source_paths has multiple items.',
        );
      }
    }

    final results = <Map<String, dynamic>>[];
    for (final sourcePath in sourcePaths) {
      final item = await _copyOrMove(
        <String, dynamic>{
          'source_path': sourcePath,
          'destination_path': resolvedDestinationPath,
        },
        move: move,
        notifyFilesChanged: false,
      );
      results.add(item);
    }
    if (results.any((item) => item['success'] == true)) {
      await _notifyFilesChanged();
    }

    return <String, dynamic>{
      'success': results.every((item) => item['success'] == true),
      'count': results.length,
      'items': results,
    };
  }

  Future<Map<String, dynamic>> _rmMany(Map<String, dynamic>? arguments) async {
    final paths = _asStringList(arguments?['paths']);
    if (paths.isEmpty) {
      return _invalidArgument('paths is required.');
    }

    final results = <Map<String, dynamic>>[];
    for (final path in paths) {
      results.add(
        await _rm(<String, dynamic>{'path': path}, notifyFilesChanged: false),
      );
    }
    if (results.any((item) => item['success'] == true)) {
      await _notifyFilesChanged();
    }
    return <String, dynamic>{
      'success': results.every((item) => item['success'] == true),
      'count': results.length,
      'items': results,
    };
  }

  Future<Map<String, dynamic>> _copyOrMove(
    Map<String, dynamic>? arguments, {
    required bool move,
    required bool notifyFilesChanged,
  }) async {
    final sourceInput = _asString(arguments?['source_path'])?.trim();
    final destinationInput = _asString(arguments?['destination_path'])?.trim();
    if (sourceInput == null || sourceInput.isEmpty) {
      return _invalidArgument('source_path is required.');
    }
    if (destinationInput == null || destinationInput.isEmpty) {
      return _invalidArgument('destination_path is required.');
    }

    final sourcePath = _resolvePath(sourceInput);
    final destinationPath = _resolvePath(destinationInput);
    final sourceType = FileSystemEntity.typeSync(
      sourcePath,
      followLinks: false,
    );
    if (sourceType == FileSystemEntityType.notFound) {
      return _invalidArgument('Source path does not exist: $sourcePath');
    }

    final destinationType = FileSystemEntity.typeSync(
      destinationPath,
      followLinks: false,
    );
    final isDirectory = sourceType == FileSystemEntityType.directory;
    final finalDestinationPath = _resolveDestinationPath(
      sourcePath: sourcePath,
      destinationPath: destinationPath,
      destinationType: destinationType,
      isDirectory: isDirectory,
    );

    if (move && sourcePath == finalDestinationPath) {
      return _invalidArgument('source_path and destination_path are the same.');
    }
    if (isDirectory &&
        _isWithinDirectory(parent: sourcePath, child: finalDestinationPath)) {
      return _invalidArgument(
        'Cannot ${move ? 'move' : 'copy'} a directory into itself.',
      );
    }

    await _ensureParentDirectory(finalDestinationPath);
    try {
      if (move) {
        await _moveEntity(
          sourcePath: sourcePath,
          destinationPath: finalDestinationPath,
          isDirectory: isDirectory,
        );
      } else {
        await _copyEntity(
          sourcePath: sourcePath,
          destinationPath: finalDestinationPath,
          type: sourceType,
        );
      }
      if (notifyFilesChanged) {
        await _notifyFilesChanged();
      }
    } catch (e) {
      return <String, dynamic>{
        'error': <String, dynamic>{
          'code': move ? 'move_failed' : 'copy_failed',
          'message': e.toString(),
        },
      };
    }

    return <String, dynamic>{
      'source_path': sourcePath,
      'destination_path': finalDestinationPath,
      'success': true,
    };
  }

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

  static int _clampPositive(
    int? raw, {
    required int defaultValue,
    required int maxValue,
  }) {
    final value = raw ?? defaultValue;
    if (value < 1) {
      return 1;
    }
    if (value > maxValue) {
      return maxValue;
    }
    return value;
  }

  List<Map<String, dynamic>> _listDirectory(
    Directory directory, {
    required bool showHidden,
    required int maxEntries,
    required bool includeBytes,
    required bool includeMtime,
    required bool includeAbsolutePath,
    required bool includeRelativePath,
  }) {
    final entities = directory.listSync(followLinks: false);
    final filtered =
        entities
            .where((entity) => showHidden || !_isHidden(_basename(entity.path)))
            .toList(growable: false)
          ..sort(_compareEntities);

    return filtered
        .take(maxEntries)
        .map(
          (entity) => _withRelativePath(
            _buildEntryMap(
              entity,
              depth: 1,
              includeBytes: includeBytes,
              includeMtime: includeMtime,
              includeAbsolutePath: includeAbsolutePath,
            ),
            entity.path,
            directory.absolute.path,
            includeRelativePath: includeRelativePath,
          ),
        )
        .toList(growable: false);
  }

  List<Map<String, dynamic>> _listDirectoryRecursive(
    Directory root, {
    required bool showHidden,
    required int? maxEntries,
    required int maxDepth,
    required bool includeBytes,
    required bool includeMtime,
    required bool includeAbsolutePath,
    required bool includeRelativePath,
  }) {
    return _walkDirectory(
      root: root,
      showHidden: showHidden,
      maxDepth: maxDepth,
      maxEntries: maxEntries,
      matcher:
          ({
            required String name,
            required bool isDir,
            required int depth,
            required String path,
          }) {
            return true;
          },
      includeBytes: includeBytes,
      includeMtime: includeMtime,
      includeAbsolutePath: includeAbsolutePath,
      includeRelativePath: includeRelativePath,
    );
  }

  List<String> _listTree(
    Directory root, {
    required bool showHidden,
    required int maxDepth,
    required int maxEntries,
    required bool includeAbsolutePath,
  }) {
    final results = <String>[];
    final queue = <({Directory dir, int depth})>[(dir: root, depth: 1)];

    while (queue.isNotEmpty && results.length < maxEntries) {
      final current = queue.removeAt(0);
      List<FileSystemEntity> children;
      try {
        children = current.dir.listSync(followLinks: false);
      } catch (_) {
        continue;
      }
      children =
          children
              .where(
                (entity) => showHidden || !_isHidden(_basename(entity.path)),
              )
              .toList(growable: false)
            ..sort(_compareEntities);

      for (final entity in children) {
        if (results.length >= maxEntries) {
          break;
        }
        final isDir = entity is Directory;
        results.add(
          includeAbsolutePath
              ? _treeEntryPath(entity.path, isDir: isDir)
              : _treeEntryPath(
                  _relativePath(entity.path, root.absolute.path),
                  isDir: isDir,
                ),
        );
        if (isDir && current.depth < maxDepth) {
          queue.add((dir: entity, depth: current.depth + 1));
        }
      }
    }

    return results;
  }

  String _treeEntryPath(String path, {required bool isDir}) {
    if (!isDir || path.endsWith('/')) {
      return path;
    }
    return '$path/';
  }

  List<Map<String, dynamic>> _walkDirectory({
    required Directory root,
    required bool showHidden,
    required int maxDepth,
    required int? maxEntries,
    required bool Function({
      required String name,
      required bool isDir,
      required int depth,
      required String path,
    })
    matcher,
    required bool includeBytes,
    required bool includeMtime,
    required bool includeAbsolutePath,
    required bool includeRelativePath,
  }) {
    final results = <Map<String, dynamic>>[];
    final queue = <({Directory dir, int depth})>[(dir: root, depth: 1)];

    while (queue.isNotEmpty &&
        (maxEntries == null || results.length < maxEntries)) {
      final current = queue.removeAt(0);
      List<FileSystemEntity> children;
      try {
        children = current.dir.listSync(followLinks: false);
      } catch (_) {
        continue;
      }
      children =
          children
              .where(
                (entity) => showHidden || !_isHidden(_basename(entity.path)),
              )
              .toList(growable: false)
            ..sort(_compareEntities);

      for (final entity in children) {
        final isDir = entity is Directory;
        final name = _basename(entity.path);
        if (matcher(
          name: name,
          isDir: isDir,
          depth: current.depth,
          path: entity.path,
        )) {
          results.add(
            _withRelativePath(
              _buildEntryMap(
                entity,
                depth: current.depth,
                includeBytes: includeBytes,
                includeMtime: includeMtime,
                includeAbsolutePath: includeAbsolutePath,
              ),
              entity.path,
              root.absolute.path,
              includeRelativePath: includeRelativePath,
            ),
          );
          if (maxEntries != null && results.length >= maxEntries) {
            break;
          }
        }
        if (isDir && current.depth < maxDepth) {
          queue.add((dir: entity, depth: current.depth + 1));
        }
      }
    }

    return results;
  }

  String _resolveDestinationPath({
    required String sourcePath,
    required String destinationPath,
    required FileSystemEntityType destinationType,
    required bool isDirectory,
  }) {
    if (destinationType == FileSystemEntityType.directory) {
      final name = _basename(sourcePath);
      return _resolveAvailableDestinationPath(
        directoryPath: destinationPath,
        name: name,
        isDirectory: isDirectory,
      );
    }

    final parentPath = Directory(destinationPath).parent.path;
    if (!Directory(parentPath).existsSync()) {
      return destinationPath;
    }

    if (destinationType == FileSystemEntityType.notFound) {
      return destinationPath;
    }

    final name = _basename(destinationPath);
    return _resolveAvailableDestinationPath(
      directoryPath: parentPath,
      name: name,
      isDirectory: isDirectory,
    );
  }

  String _resolveAvailableDestinationPath({
    required String directoryPath,
    required String name,
    required bool isDirectory,
  }) {
    var candidate = '$directoryPath${Platform.pathSeparator}$name';
    if (FileSystemEntity.typeSync(candidate, followLinks: false) ==
        FileSystemEntityType.notFound) {
      return candidate;
    }

    final dotIndex = name.lastIndexOf('.');
    final hasExtension =
        !isDirectory && dotIndex > 0 && dotIndex < name.length - 1;
    final base = hasExtension ? name.substring(0, dotIndex) : name;
    final ext = hasExtension ? name.substring(dotIndex) : '';

    var counter = 1;
    while (true) {
      final nextName = '$base ($counter)$ext';
      candidate = '$directoryPath${Platform.pathSeparator}$nextName';
      if (FileSystemEntity.typeSync(candidate, followLinks: false) ==
          FileSystemEntityType.notFound) {
        return candidate;
      }
      counter += 1;
    }
  }

  bool _isWithinDirectory({required String parent, required String child}) {
    final normalizedParent = _normalizePath(parent);
    final normalizedChild = _normalizePath(child);
    if (normalizedParent == normalizedChild) {
      return true;
    }
    return normalizedChild.startsWith(
      '$normalizedParent${Platform.pathSeparator}',
    );
  }

  String _normalizePath(String path) {
    final absolute = FileSystemEntity.isDirectorySync(path)
        ? Directory(path).absolute.path
        : File(path).absolute.path;
    return absolute.endsWith(Platform.pathSeparator) &&
            absolute.length > Platform.pathSeparator.length
        ? absolute.substring(0, absolute.length - 1)
        : absolute;
  }

  Future<void> _ensureParentDirectory(String path) async {
    final parent = Directory(path).parent;
    if (!parent.existsSync()) {
      await parent.create(recursive: true);
    }
  }

  Future<void> _moveEntity({
    required String sourcePath,
    required String destinationPath,
    required bool isDirectory,
  }) async {
    if (isDirectory) {
      await Directory(sourcePath).rename(destinationPath);
      return;
    }
    await File(sourcePath).rename(destinationPath);
  }

  Future<void> _copyEntity({
    required String sourcePath,
    required String destinationPath,
    required FileSystemEntityType type,
  }) async {
    if (type == FileSystemEntityType.directory) {
      await _copyDirectory(
        sourcePath: sourcePath,
        destinationPath: destinationPath,
      );
      return;
    }
    if (type == FileSystemEntityType.link) {
      final target = await Link(sourcePath).target();
      await Link(destinationPath).create(target);
      return;
    }
    await File(sourcePath).copy(destinationPath);
  }

  Future<void> _copyDirectory({
    required String sourcePath,
    required String destinationPath,
  }) async {
    final sourceDir = Directory(sourcePath);
    final destinationDir = Directory(destinationPath);
    await destinationDir.create(recursive: true);

    await for (final entity in sourceDir.list(
      recursive: false,
      followLinks: false,
    )) {
      final name = _basename(entity.path);
      final childDestinationPath =
          '$destinationPath${Platform.pathSeparator}$name';
      if (entity is Directory) {
        await _copyDirectory(
          sourcePath: entity.path,
          destinationPath: childDestinationPath,
        );
      } else if (entity is File) {
        await entity.copy(childDestinationPath);
      } else if (entity is Link) {
        final target = await entity.target();
        await Link(childDestinationPath).create(target);
      }
    }
  }

  Future<String> _movePathToTrash(
    String sourcePath,
    FileSystemEntityType type,
  ) async {
    final movedBySystemApi = await _movePathToTrashBySystemApi(
      sourcePath: sourcePath,
      type: type,
    );
    if (movedBySystemApi) {
      return _trashDirectoryPath();
    }

    final trashPath = _trashDirectoryPath();
    final trashDir = Directory(trashPath);
    if (!trashDir.existsSync()) {
      await trashDir.create(recursive: true);
    }

    final fileName = _basename(sourcePath);
    final targetPath = _resolveAvailableDestinationPath(
      directoryPath: trashPath,
      name: fileName,
      isDirectory: type == FileSystemEntityType.directory,
    );
    if (type == FileSystemEntityType.directory) {
      await Directory(sourcePath).rename(targetPath);
    } else {
      await File(sourcePath).rename(targetPath);
    }
    return targetPath;
  }

  Future<bool> _movePathToTrashBySystemApi({
    required String sourcePath,
    required FileSystemEntityType type,
  }) async {
    try {
      if (Platform.isMacOS) {
        final escaped = sourcePath
            .replaceAll('\\', '\\\\')
            .replaceAll('"', '\\"');
        final result = await Process.run('osascript', <String>[
          '-e',
          'tell application "Finder" to delete POSIX file "$escaped"',
        ]);
        return result.exitCode == 0;
      }

      if (Platform.isLinux) {
        final result = await Process.run('gio', <String>['trash', sourcePath]);
        return result.exitCode == 0;
      }

      if (Platform.isWindows) {
        final escaped = sourcePath.replaceAll("'", "''");
        final script = type == FileSystemEntityType.directory
            ? r'''
Add-Type -AssemblyName Microsoft.VisualBasic
[Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory(
  'PATH',
  [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
  [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
)
'''
            : r'''
Add-Type -AssemblyName Microsoft.VisualBasic
[Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile(
  'PATH',
  [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
  [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
)
''';
        final result = await Process.run('powershell', <String>[
          '-NoProfile',
          '-Command',
          script.replaceFirst('PATH', escaped),
        ]);
        return result.exitCode == 0;
      }
    } catch (_) {
      // Fall back to directory-based trash move.
    }

    return false;
  }

  String _trashDirectoryPath() {
    final home = Platform.environment['HOME'] ?? _currentCwd;
    if (Platform.isMacOS) {
      return '$home/.Trash';
    }
    if (Platform.isLinux) {
      return '$home/.local/share/Trash/files';
    }
    return '$home/.Trash';
  }

  String _relativePath(String path, String rootPath) {
    final normalizedPath = path.replaceAll('\\', '/');
    final normalizedRoot = rootPath.replaceAll('\\', '/');
    final prefix = normalizedRoot.endsWith('/')
        ? normalizedRoot
        : '$normalizedRoot/';
    if (!normalizedPath.startsWith(prefix)) {
      return _basename(path);
    }
    return normalizedPath.substring(prefix.length);
  }

  RegExp _globToRegExp(String pattern) {
    final buffer = StringBuffer('^');
    final normalized = pattern.replaceAll('\\', '/');
    for (var i = 0; i < normalized.length; i += 1) {
      final char = normalized[i];
      if (char == '*') {
        final nextIsStar =
            i + 1 < normalized.length && normalized[i + 1] == '*';
        if (nextIsStar) {
          buffer.write('.*');
          i += 1;
        } else {
          buffer.write('[^/]*');
        }
        continue;
      }
      if (char == '?') {
        buffer.write('[^/]');
        continue;
      }
      if (r'\.[]{}()+-^$|'.contains(char)) {
        buffer.write('\\$char');
        continue;
      }
      buffer.write(char);
    }
    buffer.write(r'$');
    return RegExp(buffer.toString());
  }

  static Parameter _purposeParameter() {
    return Parameter(
      name: 'purpose',
      description: 'Optional human-readable purpose shown in approval UI.',
      schema: Schema(type: SchemaType.STRING),
      required: false,
    );
  }

  Future<void> _notifyFilesChanged() async {
    final callback = _onFilesChanged;
    if (callback == null) {
      return;
    }
    await callback();
  }

  String _resolvePath(String? input) {
    if (input == null || input.isEmpty) {
      return _currentCwd;
    }
    final expanded = _expandHome(input);
    if (_isAbsolutePath(expanded)) {
      return Directory(expanded).absolute.path;
    }
    final currentCwd = _currentCwd;
    final baseUri = Uri.directory(
      currentCwd.endsWith(Platform.pathSeparator)
          ? currentCwd
          : '$currentCwd${Platform.pathSeparator}',
    );
    return baseUri.resolve(expanded).toFilePath();
  }

  String _resolvePathFrom(String cwd, String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return cwd;
    }
    final expanded = _expandHome(trimmed);
    if (_isAbsolutePath(expanded)) {
      return Directory(expanded).absolute.path;
    }
    final baseUri = Uri.directory(
      cwd.endsWith(Platform.pathSeparator)
          ? cwd
          : '$cwd${Platform.pathSeparator}',
    );
    return baseUri.resolve(expanded).toFilePath();
  }

  String? _validateCommandArgs({
    required String command,
    required List<String> args,
    required String cwd,
  }) {
    for (final arg in args) {
      if (arg.contains('\u0000')) {
        return 'args contains invalid null byte.';
      }
    }

    if (command == 'sed' &&
        args.any((arg) => arg == '-i' || arg.startsWith('-i'))) {
      return 'sed -i is not allowed.';
    }

    if (command == 'find') {
      const banned = <String>{
        '-delete',
        '-exec',
        '-execdir',
        '-ok',
        '-okdir',
        '-quit',
      };
      for (final arg in args) {
        if (banned.contains(arg)) {
          return 'find flag not allowed: $arg';
        }
      }
      const allowedFlags = <String>{
        '-name',
        '-iname',
        '-path',
        '-ipath',
        '-type',
        '-maxdepth',
        '-mindepth',
        '-size',
        '-mtime',
        '-atime',
        '-ctime',
        '-user',
        '-group',
        '-perm',
        '-print',
      };
      for (var i = 0; i < args.length; i += 1) {
        final arg = args[i];
        if (arg.startsWith('-') && !allowedFlags.contains(arg)) {
          return 'find flag not allowed: $arg';
        }
      }
    }

    if (command == 'du') {
      const allowedFlags = <String>{
        '-h',
        '-s',
        '-a',
        '-k',
        '-m',
        '-d',
        '--max-depth',
      };
      for (var i = 0; i < args.length; i += 1) {
        final arg = args[i];
        if (arg.startsWith('-')) {
          if (RegExp(r'^-[A-Za-z]{2,}$').hasMatch(arg)) {
            return 'run_safe_command does not support combined short flags. Please pass each flag separately (for example, use "-s", "-h" instead of "-sh").';
          }
          if (!allowedFlags.contains(arg)) {
            return 'du flag not allowed: $arg';
          }
          if (arg == '-d' || arg == '--max-depth') {
            if (i + 1 >= args.length) {
              return 'du depth value is required after $arg.';
            }
            final depth = int.tryParse(args[i + 1]);
            if (depth == null || depth < 0 || depth > 5) {
              return 'du depth must be between 0 and 5.';
            }
          }
        }
      }
    }

    if (command == 'xattr') {
      for (final arg in args) {
        if (arg.startsWith('-') && arg != '-l') {
          return 'xattr flag not allowed: $arg';
        }
      }
    }

    if (command == 'mdls') {
      const allowedFlags = <String>{'-name', '-raw'};
      for (var i = 0; i < args.length; i += 1) {
        final arg = args[i];
        if (arg.startsWith('-') && !allowedFlags.contains(arg)) {
          return 'mdls flag not allowed: $arg';
        }
      }
    }

    if ((command == 'head' || command == 'tail' || command == 'wc') &&
        args.any((arg) => arg == '-0')) {
      return 'null-delimited mode is not allowed.';
    }

    // Validate any existing paths are within allowed roots.
    for (final arg in args) {
      if (arg.startsWith('-')) {
        continue;
      }
      final resolved = _resolvePathFrom(cwd, arg);
      final type = FileSystemEntity.typeSync(resolved, followLinks: false);
      if (type != FileSystemEntityType.notFound && !_isPathAllowed(resolved)) {
        return 'path is outside allowed roots: $arg';
      }
    }

    return null;
  }

  String? _resolveAllowedCwd(String? input) {
    final resolved = _resolvePath(input);
    if (_isPathAllowed(resolved)) {
      return resolved;
    }
    return null;
  }

  bool _isPathAllowed(String path) {
    final normalized = _normalizePath(path);
    final workspaceRoot = _workspaceRoot;
    if (workspaceRoot != null &&
        _isWithinDirectory(
          parent: _normalizePath(workspaceRoot),
          child: normalized,
        )) {
      return true;
    }

    final home = _normalizePath(_homeDirectory());
    final homeLibrary = _normalizePath('$home${Platform.pathSeparator}Library');
    if (_isWithinDirectory(parent: home, child: normalized)) {
      if (_isWithinDirectory(parent: homeLibrary, child: normalized)) {
        return false;
      }
      return true;
    }
    return false;
  }

  ({String text, bool truncated}) _truncateOutput(String value) {
    if (value.length <= _maxCommandOutputBytes) {
      return (text: value, truncated: false);
    }
    return (text: value.substring(0, _maxCommandOutputBytes), truncated: true);
  }

  String _expandHome(String path) {
    if (path == '~') {
      return _homeDirectory();
    }
    if (path.startsWith('~/') || path.startsWith('~\\')) {
      return '${_homeDirectory()}${path.substring(1)}';
    }
    return path;
  }

  bool _isAbsoluteQueryPath(String? path) {
    if (path == null || path.isEmpty) {
      return false;
    }
    return _isAbsolutePath(_expandHome(path));
  }

  String _homeDirectory() {
    if (Platform.isWindows) {
      return Platform.environment['USERPROFILE'] ?? _currentCwd;
    }
    return Platform.environment['HOME'] ?? _currentCwd;
  }

  String get _currentCwd => _cwd ??= Directory.current.path;

  bool _isAbsolutePath(String path) {
    if (path.startsWith(Platform.pathSeparator)) {
      return true;
    }
    return RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path);
  }

  Map<String, dynamic> _invalidArgument(String message) {
    return <String, dynamic>{
      'error': <String, dynamic>{
        'code': 'invalid_argument',
        'message': message,
      },
    };
  }

  static int _compareEntities(FileSystemEntity a, FileSystemEntity b) {
    final aIsDir = a is Directory;
    final bIsDir = b is Directory;
    if (aIsDir != bIsDir) {
      return aIsDir ? -1 : 1;
    }
    return _basename(
      a.path,
    ).toLowerCase().compareTo(_basename(b.path).toLowerCase());
  }

  static String _basename(String path) {
    final normalized = path.replaceAll('\\', '/');
    final trimmed = normalized.endsWith('/') && normalized.length > 1
        ? normalized.substring(0, normalized.length - 1)
        : normalized;
    final index = trimmed.lastIndexOf('/');
    return index >= 0 ? trimmed.substring(index + 1) : trimmed;
  }

  static bool _isHidden(String name) {
    return name.startsWith('.') && name.length > 1;
  }

  static String _extension(String name) {
    final index = name.lastIndexOf('.');
    if (index <= 0 || index == name.length - 1) {
      return '';
    }
    return name.substring(index + 1);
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

  static List<String> _asStringList(dynamic value) {
    if (value is! List) {
      return const <String>[];
    }
    return value
        .map((item) => item is String ? item.trim() : '')
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }

  String _normalizeSortBy(dynamic value) {
    final raw = _asString(value)?.trim().toLowerCase();
    return switch (raw) {
      'size' => 'size',
      'time' => 'time',
      _ => 'name',
    };
  }

  String _normalizeSortOrder(dynamic value) {
    final raw = _asString(value)?.trim().toLowerCase();
    return raw == 'desc' ? 'desc' : 'asc';
  }

  List<Map<String, dynamic>> _sortEntries(
    List<Map<String, dynamic>> entries, {
    required String sortBy,
    required String sortOrder,
  }) {
    final sorted = List<Map<String, dynamic>>.from(entries);
    sorted.sort((a, b) {
      final aIsDir = a['is_dir'] == true;
      final bIsDir = b['is_dir'] == true;
      if (sortBy != 'name' && aIsDir != bIsDir) {
        return aIsDir ? 1 : -1;
      }
      final result = switch (sortBy) {
        'size' => ((a['bytes'] as int?) ?? -1).compareTo(
          (b['bytes'] as int?) ?? -1,
        ),
        'time' => ((a['mtime'] as String?) ?? '').compareTo(
          (b['mtime'] as String?) ?? '',
        ),
        _ => ((a['relative_path'] as String?) ?? '').toLowerCase().compareTo(
          ((b['relative_path'] as String?) ?? '').toLowerCase(),
        ),
      };
      if (result != 0) {
        return sortOrder == 'desc' ? -result : result;
      }
      if (aIsDir != bIsDir) {
        return aIsDir ? -1 : 1;
      }
      return ((a['relative_path'] as String?) ?? '').toLowerCase().compareTo(
        ((b['relative_path'] as String?) ?? '').toLowerCase(),
      );
    });
    return sorted;
  }

  List<Map<String, dynamic>> _compactEntries(
    List<Map<String, dynamic>> entries,
  ) {
    final hasDepthGreaterThanOne = entries.any(
      (entry) =>
          (entry['depth'] as int?) != null && (entry['depth'] as int) > 1,
    );
    if (hasDepthGreaterThanOne) {
      return entries;
    }
    return entries
        .map((entry) {
          if (!entry.containsKey('depth')) {
            return entry;
          }
          final next = Map<String, dynamic>.from(entry);
          next.remove('depth');
          return next;
        })
        .toList(growable: false);
  }

  Map<String, dynamic> _withRelativePath(
    Map<String, dynamic> entry,
    String absolutePath,
    String rootPath, {
    required bool includeRelativePath,
  }) {
    if (!includeRelativePath) {
      return entry;
    }
    return <String, dynamic>{
      ...entry,
      'relative_path': _relativePath(absolutePath, rootPath),
    };
  }

  Map<String, dynamic> _buildEntryMap(
    FileSystemEntity entity, {
    required int depth,
    required bool includeBytes,
    required bool includeMtime,
    required bool includeAbsolutePath,
  }) {
    final isDir = entity is Directory;
    final entry = <String, dynamic>{if (isDir) 'is_dir': true};
    if (includeAbsolutePath) {
      entry['path'] = entity.path;
    }
    if (depth > 0) {
      entry['depth'] = depth;
    }
    if (!includeBytes && !includeMtime) {
      return entry;
    }
    final stat = entity.statSync();
    if (includeBytes) {
      entry['bytes'] = stat.size;
    }
    if (includeMtime) {
      entry['mtime'] = stat.modified.toUtc().toIso8601String();
    }
    return entry;
  }
}
