import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

class PdfPreviewService {
  PdfPreviewService._();

  static const MethodChannel _channel = MethodChannel(
    'fenn_files/pdf_preview',
  );

  static Future<List<String>> renderPreviewPages(String path) async {
    if (!Platform.isMacOS) {
      return const <String>[];
    }

    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'renderPdfPreview',
        <String, Object?>{'path': path},
      ).timeout(const Duration(seconds: 2));
      if (raw == null) {
        return const <String>[];
      }
      return raw.whereType<String>().where((item) => item.isNotEmpty).toList();
    } catch (_) {
      return const <String>[];
    }
  }
}
