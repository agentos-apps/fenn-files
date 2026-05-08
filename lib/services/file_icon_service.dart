import 'dart:io';

import 'package:flutter/services.dart';

class FileIconService {
  FileIconService._();

  static const MethodChannel _channel = MethodChannel('fenn_files/file_icons');
  static final Map<String, Uint8List?> _iconCache = <String, Uint8List?>{};

  static Uint8List? cachedIconBytesForPath(String path, {double size = 16}) {
    final iconSize = size.clamp(12, 64).round();
    return _iconCache['$iconSize::$path'];
  }

  static Future<Uint8List?> iconBytesForPath(
    String path, {
    double size = 16,
  }) async {
    if (!Platform.isMacOS) {
      return null;
    }

    final iconSize = size.clamp(12, 64).round();
    final cacheKey = '$iconSize::$path';
    if (_iconCache.containsKey(cacheKey)) {
      return _iconCache[cacheKey];
    }

    try {
      final bytes = await _channel.invokeMethod<Uint8List>('getFileIcon', {
        'path': path,
        'size': iconSize,
      });
      _iconCache[cacheKey] = bytes;
      return bytes;
    } catch (_) {
      _iconCache[cacheKey] = null;
      return null;
    }
  }
}
