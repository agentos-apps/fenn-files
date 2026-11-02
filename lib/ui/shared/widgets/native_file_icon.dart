import 'dart:async';
import 'dart:io';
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
    this.preferFastRendering = false,
  });

  final FsEntry entry;
  final double size;
  final Color fallbackColor;
  final bool preferFastRendering;

  @override
  State<NativeFileIcon> createState() => _NativeFileIconState();
}

class _NativeFileIconState extends State<NativeFileIcon> {
  static final Set<String> _resolvedImageThumbnailKeys = <String>{};

  static const Set<String> _imageExtensions = <String>{
    'png',
    'jpg',
    'jpeg',
    'gif',
    'bmp',
    'webp',
    'heic',
    'heif',
  };

  Uint8List? _bytes;
  int _requestId = 0;
  int _loadedChannelPixelSize = 0;
  Timer? _resolutionReloadTimer;

  bool get _shouldShowImageThumbnail {
    if (widget.entry.isDirectory) {
      return false;
    }
    final dotIndex = widget.entry.name.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex == widget.entry.name.length - 1) {
      return false;
    }
    final extension = widget.entry.name.substring(dotIndex + 1).toLowerCase();
    return _imageExtensions.contains(extension);
  }

  int _channelPixelSize(BuildContext context) {
    return FileIconService.channelIconPixelSize(
      logicalSize: widget.size,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
  }

  void _syncFromCache(BuildContext context) {
    final cached = FileIconService.cachedIconBytesForPath(
      widget.entry.path,
      size: widget.size,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    if (cached != null && cached.isNotEmpty) {
      _bytes = cached;
    }
  }

  void _scheduleResolutionReload(BuildContext context) {
    _resolutionReloadTimer?.cancel();
    _resolutionReloadTimer = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) {
        return;
      }
      _syncFromCache(context);
      _loadIcon(context, force: _bytes == null || _bytes!.isEmpty);
    });
  }

  @override
  void dispose() {
    _resolutionReloadTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final channelPixelSize = _channelPixelSize(context);
    if (_loadedChannelPixelSize == 0) {
      _loadedChannelPixelSize = channelPixelSize;
      _syncFromCache(context);
      _loadIcon(context);
      return;
    }
    if (channelPixelSize == _loadedChannelPixelSize) {
      return;
    }
    _loadedChannelPixelSize = channelPixelSize;
    _syncFromCache(context);
    _scheduleResolutionReload(context);
  }

  @override
  void didUpdateWidget(covariant NativeFileIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pathChanged =
        oldWidget.entry.path != widget.entry.path ||
        oldWidget.size != widget.size;
    final scrollEnded =
        oldWidget.preferFastRendering && !widget.preferFastRendering;
    if (!pathChanged && !scrollEnded) {
      return;
    }
    if (pathChanged) {
      _requestId += 1;
      _syncFromCache(context);
    }
    _loadIcon(context);
  }

  void _loadIcon(BuildContext context, {bool force = false}) {
    if (_shouldShowImageThumbnail) {
      return;
    }
    if (!force && _bytes != null && _bytes!.isNotEmpty) {
      return;
    }
    if (widget.preferFastRendering) {
      return;
    }
    final requestId = ++_requestId;
    FileIconService.iconBytesForPath(
      widget.entry.path,
      size: widget.size,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    ).then((bytes) {
      if (!mounted || requestId != _requestId) {
        return;
      }
      if (bytes == null || bytes.isEmpty) {
        return;
      }
      setState(() {
        _bytes = bytes;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: _shouldShowImageThumbnail
          ? _buildImageThumbnail(context)
          : _buildIconBody(context),
    );
  }

  Widget _buildIconBody(BuildContext context) {
    final bytes = _bytes;
    if (bytes != null && bytes.isNotEmpty) {
      return _buildMemoryIcon(bytes);
    }
    return _buildFallbackIcon();
  }

  Widget _buildImageThumbnail(BuildContext context) {
    final cacheSize = (widget.size * MediaQuery.devicePixelRatioOf(context))
        .clamp(widget.size, 256)
        .round();
    final thumbnailKey = '$cacheSize::${widget.entry.path}';

    if (widget.preferFastRendering &&
        !_resolvedImageThumbnailKeys.contains(thumbnailKey)) {
      return _buildFallbackIcon();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.size * 0.16),
      child: Image.file(
        File(widget.entry.path),
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.low,
        cacheWidth: cacheSize,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (frame != null || wasSynchronouslyLoaded) {
            _resolvedImageThumbnailKeys.add(thumbnailKey);
          }
          return child;
        },
        errorBuilder: (context, error, stackTrace) => _buildFallbackIcon(),
      ),
    );
  }

  Widget _buildMemoryIcon(Uint8List bytes) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Image.memory(
      bytes,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      filterQuality: dpr > 1.01 ? FilterQuality.medium : FilterQuality.low,
      gaplessPlayback: true,
    );
  }

  Widget _buildFallbackIcon() {
    return Icon(
      widget.entry.isDirectory
          ? CupertinoIcons.folder_fill
          : CupertinoIcons.doc,
      size: widget.size,
      color: widget.fallbackColor,
    );
  }
}
