import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

class FileIconService {
  FileIconService._();

  static const MethodChannel _channel = MethodChannel('fenn_files/file_icons');
  static final Map<String, Uint8List?> _iconCache = <String, Uint8List?>{};
  static final Map<String, Completer<Uint8List?>> _inflight =
      <String, Completer<Uint8List?>>{};
  static final List<_IconRequest> _pending = <_IconRequest>[];
  static bool _flushScheduled = false;

  static Uint8List? cachedIconBytesForPath(String path, {double size = 16}) {
    final iconSize = size.clamp(12, 64).round();
    return _iconCache['$iconSize::$path'];
  }

  static Future<Uint8List?> iconBytesForPath(String path, {double size = 16}) {
    if (!Platform.isMacOS) {
      return Future<Uint8List?>.value(null);
    }

    final iconSize = size.clamp(12, 64).round();
    final cacheKey = '$iconSize::$path';
    if (_iconCache.containsKey(cacheKey)) {
      return Future<Uint8List?>.value(_iconCache[cacheKey]);
    }
    final existing = _inflight[cacheKey];
    if (existing != null) {
      return existing.future;
    }

    final completer = Completer<Uint8List?>();
    _inflight[cacheKey] = completer;
    _pending.add(
      _IconRequest(path: path, iconSize: iconSize, cacheKey: cacheKey),
    );
    if (!_flushScheduled) {
      _flushScheduled = true;
      scheduleMicrotask(_flushPendingIcons);
    }
    return completer.future;
  }

  static Future<void> _flushPendingIcons() async {
    _flushScheduled = false;
    if (_pending.isEmpty) {
      return;
    }
    final batch = List<_IconRequest>.of(_pending);
    _pending.clear();
    final bySize = <int, List<_IconRequest>>{};
    for (final request in batch) {
      bySize.putIfAbsent(request.iconSize, () => <_IconRequest>[]).add(request);
    }

    for (final entry in bySize.entries) {
      final requests = entry.value;
      try {
        final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
          'getFileIcons',
          <String, Object>{
            'paths': requests.map((request) => request.path).toList(),
            'size': entry.key,
          },
        );
        for (final request in requests) {
          final bytes = raw?[request.path];
          final icon = bytes is Uint8List ? bytes : null;
          _iconCache[request.cacheKey] = icon;
          _inflight.remove(request.cacheKey)?.complete(icon);
        }
      } catch (_) {
        for (final request in requests) {
          _iconCache[request.cacheKey] = null;
          _inflight.remove(request.cacheKey)?.complete(null);
        }
      }
    }
  }
}

class _IconRequest {
  const _IconRequest({
    required this.path,
    required this.iconSize,
    required this.cacheKey,
  });

  final String path;
  final int iconSize;
  final String cacheKey;
}
