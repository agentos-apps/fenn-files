import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

class FileIconService {
  FileIconService._();

  static const MethodChannel _channel = MethodChannel('fenn_files/file_icons');
  static const int _maxBatchSize = 24;
  static const int _maxCacheEntries = 800;
  static const Duration _flushCoalesceDelay = Duration(milliseconds: 48);
  static const Duration _interBatchDelay = Duration(milliseconds: 12);

  static final Map<String, Uint8List?> _iconCache = <String, Uint8List?>{};
  static final Map<String, Completer<Uint8List?>> _inflight =
      <String, Completer<Uint8List?>>{};
  static final List<_IconRequest> _pending = <_IconRequest>[];
  static final Map<String, String> _resolvedPathCache = <String, String>{};
  static Timer? _flushTimer;
  static bool _flushInProgress = false;

  /// macOS native applies screen scale; Windows uses snapped pixel buckets.
  static int channelIconPixelSize({
    required double logicalSize,
    required double devicePixelRatio,
  }) {
    if (Platform.isMacOS) {
      return logicalSize.clamp(12, 64).round();
    }
    if (Platform.isWindows) {
      final raw = (logicalSize * devicePixelRatio).round();
      return _snapWindowsIconPixelSize(raw);
    }
    return logicalSize.round();
  }

  static int _snapWindowsIconPixelSize(int pixels) {
    const buckets = <int>[16, 24, 32, 48, 64, 96, 128];
    for (final bucket in buckets) {
      if (pixels <= bucket) {
        return bucket;
      }
    }
    return 128;
  }

  static String _cacheKey(String resolvedPath, int iconSize) =>
      '$iconSize::$resolvedPath';

  static Uint8List? cachedIconBytesForPath(
    String path, {
    double size = 16,
    double devicePixelRatio = 1.0,
  }) {
    final iconSize = channelIconPixelSize(
      logicalSize: size,
      devicePixelRatio: devicePixelRatio,
    );
    final resolvedPath = _resolveIconPath(path);
    return _iconCache[_cacheKey(resolvedPath, iconSize)];
  }

  static String _resolveIconPath(String path) {
    if (!Platform.isWindows) {
      return path;
    }
    final cached = _resolvedPathCache[path];
    if (cached != null) {
      return cached;
    }
    var resolved = path;
    try {
      final type = FileSystemEntity.typeSync(path, followLinks: false);
      if (type == FileSystemEntityType.file) {
        resolved = File(path).absolute.path;
      } else if (type == FileSystemEntityType.directory) {
        resolved = Directory(path).absolute.path;
      }
    } catch (_) {}
    _resolvedPathCache[path] = resolved;
    return resolved;
  }

  static Uint8List? _decodeIconBytes(Object? value) {
    if (value is Uint8List) {
      return value;
    }
    if (value is ByteData) {
      return value.buffer.asUint8List(
        value.offsetInBytes,
        value.lengthInBytes,
      );
    }
    if (value is List) {
      return Uint8List.fromList(
        value.map((item) => (item as num).toInt()).toList(growable: false),
      );
    }
    return null;
  }

  static Uint8List? _lookupIconBytes(Map<Object?, Object?>? raw, String path) {
    if (raw == null) {
      return null;
    }
    final direct = _decodeIconBytes(raw[path]);
    if (direct != null) {
      return direct;
    }
    for (final entry in raw.entries) {
      if (entry.key?.toString() == path) {
        return _decodeIconBytes(entry.value);
      }
    }
    return null;
  }

  static void _trimIconCache() {
    while (_iconCache.length > _maxCacheEntries) {
      if (_iconCache.isEmpty) {
        break;
      }
      _iconCache.remove(_iconCache.keys.first);
    }
  }

  static Future<Uint8List?> iconBytesForPath(
    String path, {
    double size = 16,
    double devicePixelRatio = 1.0,
  }) {
    if (!Platform.isMacOS && !Platform.isWindows) {
      return Future<Uint8List?>.value(null);
    }

    final resolvedPath = _resolveIconPath(path);
    final iconSize = channelIconPixelSize(
      logicalSize: size,
      devicePixelRatio: devicePixelRatio,
    );
    final cacheKey = _cacheKey(resolvedPath, iconSize);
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
      _IconRequest(
        path: resolvedPath,
        iconSize: iconSize,
        cacheKey: cacheKey,
      ),
    );
    _scheduleFlush();
    return completer.future;
  }

  static void _scheduleFlush() {
    if (_flushInProgress) {
      return;
    }
    _flushTimer ??= Timer(_flushCoalesceDelay, () {
      _flushTimer = null;
      unawaited(_flushPendingIcons());
    });
  }

  static Future<void> _flushPendingIcons() async {
    if (_flushInProgress || _pending.isEmpty) {
      return;
    }
    _flushInProgress = true;
    try {
      while (_pending.isNotEmpty) {
        final takeCount =
            _pending.length > _maxBatchSize ? _maxBatchSize : _pending.length;
        final batch = _pending.sublist(0, takeCount);
        _pending.removeRange(0, takeCount);

        final bySize = <int, List<_IconRequest>>{};
        for (final request in batch) {
          bySize
              .putIfAbsent(request.iconSize, () => <_IconRequest>[])
              .add(request);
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
              final icon = _lookupIconBytes(raw, request.path);
              _iconCache[request.cacheKey] = icon;
              _inflight.remove(request.cacheKey)?.complete(icon);
            }
            _trimIconCache();
          } catch (_) {
            for (final request in requests) {
              _iconCache[request.cacheKey] = null;
              _inflight.remove(request.cacheKey)?.complete(null);
            }
          }
        }

        if (_pending.isNotEmpty) {
          await Future<void>.delayed(_interBatchDelay);
        }
      }
    } finally {
      _flushInProgress = false;
      if (_pending.isNotEmpty) {
        _scheduleFlush();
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
