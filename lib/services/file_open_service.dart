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

  static Future<List<OpenWithApp>> listOpenWithApps(String path) async {
    if (!Platform.isMacOS) {
      return const <OpenWithApp>[];
    }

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
          .toList();
    } catch (_) {
      return const <OpenWithApp>[];
    }
  }

  static Future<bool> openWith({
    required String path,
    required String appPath,
  }) async {
    if (!File(path).existsSync() && !Directory(path).existsSync()) {
      return false;
    }

    if (Platform.isMacOS) {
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
}
