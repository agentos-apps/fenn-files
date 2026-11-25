import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

class IcoPreviewService {
  IcoPreviewService._();

  static final Map<String, Uint8List?> _cache = <String, Uint8List?>{};

  static Future<Uint8List?> pngBytesForPath(String path) async {
    if (_cache.containsKey(path)) {
      return _cache[path];
    }

    try {
      final source = File(path);
      if (!await source.exists()) {
        _cache[path] = null;
        return null;
      }

      final bytes = await source.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        _cache[path] = null;
        return null;
      }

      final pngBytes = Uint8List.fromList(img.encodePng(decoded));
      _cache[path] = pngBytes;
      return pngBytes;
    } catch (_) {
      _cache[path] = null;
      return null;
    }
  }
}
