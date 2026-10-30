import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class OpenWithApp {
  const OpenWithApp({
    required this.name,
    required this.path,
    this.version,
    this.isDefault = false,
  });

  final String name;
  final String path;
  final String? version;
  final bool isDefault;
}

class FileOpenService {
  FileOpenService._();

  static const MethodChannel _channel = MethodChannel('fenn_files/file_open');
  static final Map<String, Future<List<OpenWithApp>>> _openWithAppsCache =
      <String, Future<List<OpenWithApp>>>{};
  static final Map<String, Future<String?>> _defaultOpenWithAppPathCache =
      <String, Future<String?>>{};
  static final Map<String, Future<List<String>>> _openWithAppPathsCache =
      <String, Future<List<String>>>{};
  static final Map<String, Future<OpenWithApp?>> _appInfoCache =
      <String, Future<OpenWithApp?>>{};
  static Future<List<OpenWithApp>>? _terminalAppsFuture;

  static String _openWithCacheKey(String path) {
    if (Directory(path).existsSync()) {
      return 'dir';
    }

    final normalizedPath = path.trim().toLowerCase();
    final separatorIndex = normalizedPath.lastIndexOf(Platform.pathSeparator);
    final fileName = separatorIndex >= 0
        ? normalizedPath.substring(separatorIndex + 1)
        : normalizedPath;
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex > 0 && dotIndex < fileName.length - 1) {
      return 'ext:${fileName.substring(dotIndex + 1)}';
    }
    return 'file:$fileName';
  }

  static Future<bool> open(String path) async {
    if (!File(path).existsSync() && !Directory(path).existsSync()) {
      return false;
    }

    if (Platform.isMacOS) {
      try {
        final ok = await _channel.invokeMethod<bool>('openFile', {
          'path': path,
        });
        return ok ?? false;
      } catch (_) {
        return false;
      }
    }

    if (Platform.isWindows) {
      try {
        if (Directory(path).existsSync()) {
          final absolutePath = Directory(path).absolute.path;
          await Process.run('explorer.exe', <String>[absolutePath]);
          return true;
        }
        final result = await Process.run('cmd', <String>[
          '/c',
          'start',
          '',
          path,
        ]);
        return result.exitCode == 0;
      } catch (_) {
        return false;
      }
    }

    if (Platform.isLinux) {
      try {
        final result = await Process.run('xdg-open', <String>[path]);
        return result.exitCode == 0;
      } catch (_) {
        return false;
      }
    }

    return false;
  }

  static Future<bool> revealInFileManager(List<String> paths) async {
    final normalizedPaths = paths
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty)
        .toList(growable: false);
    if (normalizedPaths.isEmpty) {
      return false;
    }
    for (final path in normalizedPaths) {
      if (!File(path).existsSync() && !Directory(path).existsSync()) {
        return false;
      }
    }

    if (Platform.isMacOS || Platform.isWindows) {
      try {
        final ok = await _channel.invokeMethod<bool>('revealItems', {
          'paths': normalizedPaths,
        });
        return ok ?? false;
      } catch (_) {
        return false;
      }
    }

    return false;
  }

  static Future<bool> openPathForTool({
    required String path,
    required Future<bool> Function(String path) openDirectoryInApp,
    Future<bool> Function(String path)? openFilePath,
  }) async {
    if (Directory(path).existsSync()) {
      return openDirectoryInApp(path);
    }
    return (openFilePath ?? open)(path);
  }

  static Future<List<OpenWithApp>> listOpenWithApps(String path) async {
    if (!Platform.isMacOS) {
      return const <OpenWithApp>[];
    }

    final cacheKey = _openWithCacheKey(path);
    return _openWithAppsCache.putIfAbsent(cacheKey, () async {
      try {
        final raw = await _channel.invokeMethod<List<dynamic>>(
          'listOpenWithApps',
          {'path': path},
        );
        if (raw == null) {
          return const <OpenWithApp>[];
        }
        return raw
            .map((item) => item as Map<dynamic, dynamic>)
            .map(
              (item) => OpenWithApp(
                name: (item['name'] ?? '').toString(),
                path: (item['path'] ?? '').toString(),
                version: (item['version'] ?? '').toString().trim().isEmpty
                    ? null
                    : (item['version'] ?? '').toString().trim(),
                isDefault: item['isDefault'] == true,
              ),
            )
            .where((item) => item.name.isNotEmpty && item.path.isNotEmpty)
            .toList(growable: false);
      } catch (_) {
        _openWithAppsCache.remove(cacheKey);
        return const <OpenWithApp>[];
      }
    });
  }

  static Future<String?> defaultOpenWithAppPath(String path) async {
    if (!Platform.isMacOS) {
      return null;
    }

    final cacheKey = _openWithCacheKey(path);
    return _defaultOpenWithAppPathCache.putIfAbsent(cacheKey, () async {
      try {
        final value = await _channel.invokeMethod<String>(
          'defaultOpenWithAppPath',
          {'path': path},
        );
        final result = value?.trim();
        return (result == null || result.isEmpty) ? null : result;
      } catch (_) {
        _defaultOpenWithAppPathCache.remove(cacheKey);
        return null;
      }
    });
  }

  static Future<List<String>> listOpenWithAppPaths(String path) async {
    if (!Platform.isMacOS) {
      return const <String>[];
    }

    final cacheKey = _openWithCacheKey(path);
    return _openWithAppPathsCache.putIfAbsent(cacheKey, () async {
      try {
        final raw = await _channel.invokeMethod<List<dynamic>>(
          'listOpenWithAppPaths',
          {'path': path},
        );
        if (raw == null) {
          return const <String>[];
        }
        return raw
            .map((item) => item?.toString().trim() ?? '')
            .where((item) => item.isNotEmpty)
            .toList(growable: false);
      } catch (_) {
        _openWithAppPathsCache.remove(cacheKey);
        return const <String>[];
      }
    });
  }

  static Future<OpenWithApp?> appInfoForPath(
    String appPath, {
    bool isDefault = false,
  }) async {
    if (!Platform.isMacOS) {
      return null;
    }

    final future = _appInfoCache.putIfAbsent(appPath, () async {
      try {
        final item = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'getOpenWithAppInfo',
          {'appPath': appPath},
        );
        if (item == null) {
          return null;
        }
        final name = (item['name'] ?? '').toString().trim();
        final path = (item['path'] ?? '').toString().trim();
        final versionText = (item['version'] ?? '').toString().trim();
        if (name.isEmpty || path.isEmpty) {
          return null;
        }
        return OpenWithApp(
          name: name,
          path: path,
          version: versionText.isEmpty ? null : versionText,
        );
      } catch (_) {
        _appInfoCache.remove(appPath);
        return null;
      }
    });

    final app = await future;
    if (app == null) {
      return null;
    }
    if (app.isDefault == isDefault) {
      return app;
    }
    return OpenWithApp(
      name: app.name,
      path: app.path,
      version: app.version,
      isDefault: isDefault,
    );
  }

  static Future<List<OpenWithApp>> listTerminalApps() async {
    if (!Platform.isMacOS) {
      return const <OpenWithApp>[];
    }

    final future = _terminalAppsFuture ??= () async {
      try {
        final raw = await _channel.invokeMethod<List<dynamic>>(
          'listTerminalApps',
        );
        if (raw == null) {
          return const <OpenWithApp>[];
        }
        return raw
            .map((item) => item as Map<dynamic, dynamic>)
            .map(
              (item) => OpenWithApp(
                name: (item['name'] ?? '').toString(),
                path: (item['path'] ?? '').toString(),
                version: (item['version'] ?? '').toString().trim().isEmpty
                    ? null
                    : (item['version'] ?? '').toString().trim(),
                isDefault: item['isDefault'] == true,
              ),
            )
            .where((item) => item.name.isNotEmpty && item.path.isNotEmpty)
            .toList(growable: false);
      } catch (_) {
        _terminalAppsFuture = null;
        return const <OpenWithApp>[];
      }
    }();
    return future;
  }

  static Future<bool> openWith({
    required String path,
    required String appPath,
  }) async {
    if (!File(path).existsSync() && !Directory(path).existsSync()) {
      return false;
    }

    if (Platform.isMacOS || Platform.isWindows) {
      try {
        final ok = await _channel.invokeMethod<bool>('openFileWithApp', {
          'path': path,
          'appPath': appPath,
        });
        return ok ?? false;
      } catch (_) {
        return false;
      }
    }

    try {
      final result = await Process.run(appPath, <String>[path]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openDirectoryInTerminal({
    required String directoryPath,
    required String appPath,
  }) async {
    if (!Directory(directoryPath).existsSync()) {
      return false;
    }

    if (!Platform.isMacOS) {
      return false;
    }

    try {
      final escapedPath = directoryPath.replaceAll("'", r"'\''");
      final command = "cd '$escapedPath'; clear";
      final appName = appPath.toLowerCase().contains('iterm')
          ? 'iTerm'
          : 'Terminal';
      final appleScript = appName == 'iTerm'
          ? '''
tell application "iTerm"
  activate
  create window with default profile command "$command"
end tell
'''
          : '''
tell application "Terminal"
  if not (exists window 1) then
    reopen
  end if
  activate
  do script "$command" in window 1
end tell
''';
      final result = await Process.run('osascript', <String>[
        '-e',
        appleScript,
      ]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> askAppPath(
    BuildContext context, {
    required String title,
    required String hint,
    required String confirm,
    required String cancel,
  }) async {
    final input = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: input,
            autofocus: true,
            decoration: InputDecoration(hintText: hint),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(input.text.trim()),
              child: Text(confirm),
            ),
          ],
        );
      },
    );

    if (value == null || value.isEmpty) {
      return null;
    }
    return value;
  }

  static Future<bool> showOpenWithSystemPicker(String path) async {
    if (!Platform.isWindows) {
      return false;
    }
    final absolutePath = _absoluteExistingPath(path);
    if (absolutePath == null) {
      return false;
    }

    try {
      final ok = await _channel.invokeMethod<bool>('showOpenWithSystemPicker', {
        'path': absolutePath,
      });
      if (ok == true) {
        return true;
      }
    } catch (_) {}

    return _showOpenWithViaRundll32(absolutePath);
  }

  static String? _absoluteExistingPath(String path) {
    final file = File(path);
    if (file.existsSync()) {
      return file.absolute.path;
    }
    final directory = Directory(path);
    if (directory.existsSync()) {
      return directory.absolute.path;
    }
    return null;
  }

  static Future<bool> _showOpenWithViaRundll32(String absolutePath) async {
    try {
      final result = await Process.run(
        'cmd.exe',
        <String>[
          '/c',
          'rundll32.exe',
          'shell32.dll,OpenAs_RunDLL',
          absolutePath,
        ],
      );
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
