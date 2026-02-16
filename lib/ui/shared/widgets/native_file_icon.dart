import 'dart:typed_data';

import 'package:flutter/cupertino.dart';

import '../../../models/fs_entry.dart';
import '../../../services/file_icon_service.dart';

class NativeFileIcon extends StatefulWidget {
  const NativeFileIcon({
    super.key,
    required this.entry,
    required this.size,
    required this.fallbackColor,
  });

  final FsEntry entry;
  final double size;
  final Color fallbackColor;

  @override
  State<NativeFileIcon> createState() => _NativeFileIconState();
}

class _NativeFileIconState extends State<NativeFileIcon> {
  late Future<Uint8List?> _iconFuture;

  @override
  void initState() {
    super.initState();
    _iconFuture = FileIconService.iconBytesForPath(
      widget.entry.path,
      size: widget.size,
    );
  }

  @override
  void didUpdateWidget(covariant NativeFileIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.path != widget.entry.path ||
        oldWidget.size != widget.size) {
      _iconFuture = FileIconService.iconBytesForPath(
        widget.entry.path,
        size: widget.size,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _iconFuture,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            width: widget.size,
            height: widget.size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.low,
          );
        }

        return Icon(
          widget.entry.isDirectory
              ? CupertinoIcons.folder_fill
              : CupertinoIcons.doc,
          size: widget.size,
          color: widget.fallbackColor,
        );
      },
    );
  }
}
