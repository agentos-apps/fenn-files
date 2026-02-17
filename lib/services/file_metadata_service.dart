import 'dart:io';

import 'package:flutter/services.dart';

class FileNativeDates {
  const FileNativeDates({this.createdAt, this.dateAddedAt});

  final DateTime? createdAt;
  final DateTime? dateAddedAt;
}

class FileMetadataService {
  FileMetadataService._();

  static const MethodChannel _channel = MethodChannel(
    'fenn_files/file_metadata',
  );

  static Future<Map<String, FileNativeDates>> datesForPaths(
    List<String> paths,
  ) async {
    if (!Platform.isMacOS || paths.isEmpty) {
      return const <String, FileNativeDates>{};
    }

    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getFileDatesBatch',
        {'paths': paths},
      );
      if (raw == null || raw.isEmpty) {
        return const <String, FileNativeDates>{};
      }

      final result = <String, FileNativeDates>{};
      raw.forEach((key, value) {
        if (key is! String || value is! Map) {
          return;
        }
        final createdAt = _msToDate(value['createdAtMs']);
        final dateAddedAt = _msToDate(value['dateAddedMs']);
        result[key] = FileNativeDates(
          createdAt: createdAt,
          dateAddedAt: dateAddedAt,
        );
      });
      return result;
    } catch (_) {
      return const <String, FileNativeDates>{};
    }
  }

  static Future<FileNativeDates?> datesForPath(String path) async {
    final map = await datesForPaths(<String>[path]);
    return map[path];
  }

  static DateTime? _msToDate(dynamic value) {
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    if (value is double) {
      return DateTime.fromMillisecondsSinceEpoch(value.round());
    }
    return null;
  }
}
