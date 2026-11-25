part of 'home_page.dart';

extension _HomePageSettingsAndPanel on _SharedHomePageState {
  Widget _buildSettingsPage(BlueBizColors colors) {
    final headingStyle = TextStyle(
      color: colors.highlightText,
      fontSize: 14,
      fontWeight: FontWeight.w500,
    );
    final subtitleStyle = TextStyle(
      color: colors.subtleText,
      fontSize: 12,
      fontWeight: FontWeight.w400,
    );

    return Container(
      color: colors.chromeBottom,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Container(
            color: colors.surface,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              children: [
                Text(
                  widget.text.settings,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: colors.highlightText,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  widget.text.language.toUpperCase(),
                  style: TextStyle(
                    color: colors.subtleText,
                    fontSize: 11,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                _settingsRow(
                  title: widget.text.language,
                  subtitle: widget.text.languageChoiceHint,
                  trailing: _settingsDropdown<AppLanguageChoice>(
                    value: widget.languageChoice,
                    labels: <AppLanguageChoice, String>{
                      AppLanguageChoice.system: widget.text.followSystem,
                      AppLanguageChoice.zh: widget.text.chinese,
                      AppLanguageChoice.en: widget.text.english,
                    },
                    onSelected: widget.onLanguageChanged,
                  ),
                  headingStyle: headingStyle,
                  subtitleStyle: subtitleStyle,
                ),
                const SizedBox(height: 18),
                Text(
                  widget.text.theme.toUpperCase(),
                  style: TextStyle(
                    color: colors.subtleText,
                    fontSize: 11,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                _settingsRow(
                  title: widget.text.theme,
                  subtitle: widget.text.themeChoiceHint,
                  trailing: _settingsDropdown<AppThemeChoice>(
                    value: widget.themeChoice,
                    labels: <AppThemeChoice, String>{
                      AppThemeChoice.system: widget.text.followSystem,
                      AppThemeChoice.light: widget.text.lightMode,
                      AppThemeChoice.dark: widget.text.darkMode,
                    },
                    onSelected: widget.onThemeChanged,
                  ),
                  headingStyle: headingStyle,
                  subtitleStyle: subtitleStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _settingsRow({
    required String title,
    required String subtitle,
    required Widget trailing,
    required TextStyle headingStyle,
    required TextStyle subtitleStyle,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _colors(context).divider),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: headingStyle),
                const SizedBox(height: 4),
                Text(subtitle, style: subtitleStyle),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }

  Widget _settingsDropdown<T>({
    required T value,
    required Map<T, String> labels,
    required ValueChanged<T> onSelected,
  }) {
    return PopupMenuButton<T>(
      initialValue: value,
      onSelected: onSelected,
      itemBuilder: (context) => labels.entries
          .map(
            (entry) =>
                PopupMenuItem<T>(value: entry.key, child: Text(entry.value)),
          )
          .toList(),
      child: Container(
        constraints: const BoxConstraints(minWidth: 120),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _colors(context).divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                labels[value] ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _colors(context).normalText,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              CupertinoIcons.chevron_down,
              size: 12,
              color: _colors(context).subtleText,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightPanel(BlueBizColors colors, List<FsEntry> entries) {
    final state = widget.state;
    final labels = <SidePanelTab, String>{
      SidePanelTab.preview: widget.text.preview,
      SidePanelTab.property: widget.text.property,
      SidePanelTab.aiChat: widget.text.aiChat,
    };

    return Container(
      decoration: BoxDecoration(color: colors.sidebar),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Row(
              children: [
                for (final tab in SidePanelTab.values)
                  Expanded(
                    child: _miniTab(
                      label: labels[tab]!,
                      leadingIcon: tab == SidePanelTab.aiChat
                          ? CupertinoIcons.sparkles
                          : null,
                      selected: state.activeRightTab == tab,
                      onTap: () => state.openPanelTab(tab),
                      colors: colors,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Offstage(
                    offstage: state.activeRightTab != SidePanelTab.aiChat,
                    child: ExcludeFocus(
                      excluding: state.activeRightTab != SidePanelTab.aiChat,
                      child: AgentChatPanel(
                        text: widget.text,
                        config: widget.agentConfig,
                        runtime: widget.agentRuntime,
                        initialLlmSelection: widget.initialAgentLlmSelection,
                        controller: _agentSidebarController,
                        onConfigSaved: widget.onAgentConfigSaved,
                        onLogout: widget.onAgentLogout,
                        onLlmModelSelectionChanged:
                            widget.onAgentLlmSelectionChanged,
                      ),
                    ),
                  ),
                ),
                if (state.activeRightTab != SidePanelTab.aiChat)
                  Positioned.fill(
                    child: switch (state.activeRightTab) {
                      SidePanelTab.preview => _buildPreviewPanel(colors),
                      SidePanelTab.property => _buildPropertyPanel(
                        colors,
                        entries,
                      ),
                      SidePanelTab.aiChat => const SizedBox.shrink(),
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewPanel(BlueBizColors colors) {
    final state = widget.state;
    final target = (_previewTargetPath == null || _previewTargetPath!.isEmpty)
        ? (state.isFolderTab ? state.activeTab.currentPath : '')
        : _previewTargetPath!;
    if (target.isEmpty) {
      _disposePreviewMediaController();
      return _buildPreviewPlaceholder(colors);
    }
    final name = widget.state.folderName(target);
    _compactPreviewFutureCache(_pathMetaFutures);
    final metaFuture = _pathMetaFutures.putIfAbsent(
      target,
      () => _loadPathMeta(target),
    );
    return FutureBuilder<_PathMeta?>(
      future: metaFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final meta = snapshot.data;
        if (meta == null) {
          _disposePreviewMediaController();
          return _buildPreviewPlaceholder(colors);
        }

        final previewKind = _resolvePreviewKind(
          path: target,
          isDirectory: meta.isDirectory,
        );
        final previewEntry = FsEntry(
          path: target,
          name: name,
          isDirectory: meta.isDirectory,
          createdAt:
              meta.stat?.changed ?? DateTime.fromMillisecondsSinceEpoch(0),
          updatedAt:
              meta.stat?.modified ?? DateTime.fromMillisecondsSinceEpoch(0),
          size: meta.stat?.size ?? 0,
        );

        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  NativeFileIcon(
                    entry: previewEntry,
                    size: 24,
                    fallbackColor: meta.isDirectory
                        ? colors.accent
                        : colors.subtleText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _EllipsisTooltipText(
                      name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.highlightText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 28,
                    child: TextButton(
                      onPressed: () async {
                        if (meta.isDirectory) {
                          final ok = await widget.state.openFolderInCurrentTab(
                            target,
                          );
                          if (!ok) {
                            _showSnack(widget.text.invalidPath);
                          }
                          return;
                        }
                        await _openEntry(target);
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Open'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.divider),
                    color: colors.panel,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _buildPreviewContent(
                      path: target,
                      entry: previewEntry,
                      kind: previewKind,
                      colors: colors,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPreviewPlaceholder(BlueBizColors colors) {
    return Center(
      child: Text(
        widget.text.placeholderPreview,
        style: TextStyle(color: colors.subtleText),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildPreviewContent({
    required String path,
    required FsEntry entry,
    required _PreviewKind kind,
    required BlueBizColors colors,
  }) {
    if (kind != _PreviewKind.audio && kind != _PreviewKind.video) {
      _disposePreviewMediaController();
    }
    return switch (kind) {
      _PreviewKind.image => _buildImagePreview(path: path, colors: colors),
      _PreviewKind.ico => _buildIcoPreview(path: path, colors: colors),
      _PreviewKind.text => _buildTextPreview(path: path, colors: colors),
      _PreviewKind.pdf => _buildPdfPreview(
        path: path,
        entry: entry,
        colors: colors,
      ),
      _PreviewKind.archive => _buildZipPreview(path: path, colors: colors),
      _PreviewKind.quickLook => _buildQuickLookPreview(
        path: path,
        entry: entry,
        colors: colors,
      ),
      _PreviewKind.audio => _buildMediaPreview(
        path: path,
        colors: colors,
        isVideo: false,
      ),
      _PreviewKind.video => _buildMediaPreview(
        path: path,
        colors: colors,
        isVideo: true,
      ),
      _PreviewKind.folder => _buildFolderPreview(path: path, colors: colors),
      _PreviewKind.other => _buildUnsupportedPreview(
        entry: entry,
        colors: colors,
      ),
    };
  }

  Widget _buildUnsupportedPreview({
    required FsEntry entry,
    required BlueBizColors colors,
  }) {
    return Center(
      child: NativeFileIcon(
        entry: entry,
        size: 128,
        fallbackColor: entry.isDirectory ? colors.accent : colors.subtleText,
      ),
    );
  }

  Widget _buildImagePreview({
    required String path,
    required BlueBizColors colors,
  }) {
    return Container(
      color: colors.surface.withAlpha(120),
      child: InteractiveViewer(
        minScale: 0.5,
        maxScale: 4,
        child: Center(
          child: Image.file(
            File(path),
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) =>
                _buildPreviewPlaceholder(colors),
          ),
        ),
      ),
    );
  }

  Widget _buildIcoPreview({
    required String path,
    required BlueBizColors colors,
  }) {
    _compactPreviewFutureCache(_icoPreviewFutures);
    final previewFuture = _icoPreviewFutures.putIfAbsent(
      path,
      () => IcoPreviewService.pngBytesForPath(path),
    );

    return FutureBuilder<Uint8List?>(
      future: previewFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          return _buildPreviewPlaceholder(colors);
        }

        return Container(
          color: colors.surface.withAlpha(120),
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4,
            child: Center(
              child: Image.memory(
                bytes,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    _buildPreviewPlaceholder(colors),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTextPreview({
    required String path,
    required BlueBizColors colors,
  }) {
    _compactPreviewFutureCache(_textPreviewFutures);
    final previewFuture = _textPreviewFutures.putIfAbsent(
      path,
      () => _loadTextPreview(path),
    );
    return FutureBuilder<_TextPreviewData>(
      future: previewFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        final data =
            snapshot.data ??
            _TextPreviewData(
              content: widget.text.placeholderPreview,
              encodingLabel: 'Unknown',
            );
        final language = _highlightLanguageForPath(path);
        final theme = Theme.of(context).brightness == Brightness.dark
            ? darculaTheme
            : githubTheme;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: HighlightView(
                  data.content,
                  language: language,
                  theme: theme,
                  padding: const EdgeInsets.all(12),
                  textStyle: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: colors.normalText,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildQuickLookPreview({
    required String path,
    required FsEntry entry,
    required BlueBizColors colors,
  }) {
    _compactPreviewFutureCache(_quickLookThumbnailFutures);
    final thumbnailFuture = _quickLookThumbnailFutures.putIfAbsent(
      path,
      () => _loadQuickLookThumbnailPath(path),
    );

    return FutureBuilder<String?>(
      future: thumbnailFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final thumbnailPath = snapshot.data;
        if (thumbnailPath == null) {
          return _buildPdfFallback(entry: entry, colors: colors);
        }

        return Container(
          color: colors.surface.withAlpha(120),
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4,
            child: Center(
              child: Image.file(
                File(thumbnailPath),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    _buildPdfFallback(entry: entry, colors: colors),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPdfPreview({
    required String path,
    required FsEntry entry,
    required BlueBizColors colors,
  }) {
    _compactPreviewFutureCache(_pdfPreviewFutures);
    final previewFuture = _pdfPreviewFutures.putIfAbsent(
      path,
      () => PdfPreviewService.renderPreviewPages(path),
    );

    return FutureBuilder<List<String>>(
      future: previewFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final pagePaths = snapshot.data ?? const <String>[];
        if (pagePaths.isEmpty) {
          return _buildQuickLookPreview(
            path: path,
            entry: entry,
            colors: colors,
          );
        }

        return Container(
          color: colors.surface.withAlpha(120),
          child: ScrollConfiguration(
            behavior: const MaterialScrollBehavior().copyWith(
              scrollbars: false,
            ),
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: pagePaths.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final pageNumber = index + 1;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Page $pageNumber',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.subtleText,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.divider),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(12),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(pagePaths[index]),
                          fit: BoxFit.fitWidth,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildPdfFallback(entry: entry, colors: colors),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildPdfFallback({
    required FsEntry entry,
    required BlueBizColors colors,
  }) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NativeFileIcon(
            entry: entry,
            size: 120,
            fallbackColor: colors.subtleText,
          ),
          const SizedBox(height: 10),
          Text(
            'Document preview unavailable',
            style: TextStyle(fontSize: 12, color: colors.subtleText),
          ),
        ],
      ),
    );
  }

  Future<String?> _loadQuickLookThumbnailPath(String path) async {
    if (!Platform.isMacOS) {
      return null;
    }

    try {
      final source = File(path);
      if (!await source.exists()) {
        return null;
      }

      final stat = await source.stat();
      final modifiedAtMs = stat.modified.millisecondsSinceEpoch;
      final baseName = widget.state.folderName(path);
      final safeBaseName = baseName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final cacheDir = Directory(
        '${Directory.systemTemp.path}/fenn_pdf_preview',
      );
      if (!await cacheDir.exists()) {
        await cacheDir.create(recursive: true);
      }

      final outputFile = File(
        '${cacheDir.path}/${path.hashCode}_${modifiedAtMs}_$safeBaseName.png',
      );
      if (await outputFile.exists()) {
        return outputFile.path;
      }

      final result = await Process.run('/usr/bin/qlmanage', <String>[
        '-t',
        '-s',
        '1200',
        '-o',
        cacheDir.path,
        path,
      ]);
      if (result.exitCode != 0) {
        return null;
      }

      final quickLookOutput = File('${cacheDir.path}/$safeBaseName.png');
      if (!await quickLookOutput.exists()) {
        return null;
      }
      await quickLookOutput.copy(outputFile.path);
      return outputFile.path;
    } catch (_) {
      return null;
    }
  }

  String? _highlightLanguageForPath(String path) {
    final ext = _extensionOf(path);
    const mapping = <String, String>{
      'dart': 'dart',
      'js': 'javascript',
      'ts': 'typescript',
      'jsx': 'jsx',
      'tsx': 'tsx',
      'json': 'json',
      'md': 'markdown',
      'yaml': 'yaml',
      'yml': 'yaml',
      'xml': 'xml',
      'html': 'xml',
      'css': 'css',
      'scss': 'scss',
      'sh': 'bash',
      'zsh': 'bash',
      'py': 'python',
      'java': 'java',
      'kt': 'kotlin',
      'swift': 'swift',
      'go': 'go',
      'rs': 'rust',
      'sql': 'sql',
      'c': 'c',
      'h': 'cpp',
      'cc': 'cpp',
      'cpp': 'cpp',
      'hpp': 'cpp',
      'm': 'objectivec',
      'mm': 'objectivec',
      'txt': 'plaintext',
      'log': 'plaintext',
      'ini': 'ini',
      'csv': 'plaintext',
    };
    return mapping[ext];
  }

  Widget _buildMediaPreview({
    required String path,
    required BlueBizColors colors,
    required bool isVideo,
  }) {
    _ensureMediaController(path: path, isVideo: isVideo);
    final controller = _previewMediaController;
    final initializeFuture = _previewMediaInitializeFuture;
    if (controller == null || initializeFuture == null) {
      return _buildPreviewPlaceholder(colors);
    }

    return FutureBuilder<void>(
      future: initializeFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        if (snapshot.hasError || !controller.value.isInitialized) {
          return Center(
            child: Text(
              widget.text.placeholderPreview,
              style: TextStyle(color: colors.subtleText),
            ),
          );
        }

        return ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: controller,
          builder: (context, value, child) {
            final duration = value.duration;
            final position = value.position > duration
                ? duration
                : value.position;
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isVideo)
                    Expanded(
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: value.aspectRatio == 0
                              ? 16 / 9
                              : value.aspectRatio,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: colors.divider),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: VideoPlayer(controller),
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      height: 120,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.divider),
                      ),
                      child: Center(
                        child: Icon(
                          CupertinoIcons.music_note,
                          size: 42,
                          color: colors.subtleText,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  VideoProgressIndicator(
                    controller,
                    allowScrubbing: true,
                    padding: EdgeInsets.zero,
                    colors: VideoProgressColors(
                      playedColor: colors.accent,
                      bufferedColor: colors.subtleText.withAlpha(80),
                      backgroundColor: colors.divider,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () async {
                          final seekTo = position - const Duration(seconds: 5);
                          await controller.seekTo(
                            seekTo < Duration.zero ? Duration.zero : seekTo,
                          );
                        },
                        icon: const Icon(Icons.replay_5_rounded),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () async {
                          if (value.isPlaying) {
                            await controller.pause();
                          } else {
                            await controller.play();
                          }
                        },
                        icon: Icon(
                          value.isPlaying
                              ? CupertinoIcons.pause_solid
                              : CupertinoIcons.play_fill,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () async {
                          final seekTo = position + const Duration(seconds: 5);
                          await controller.seekTo(
                            seekTo > duration ? duration : seekTo,
                          );
                        },
                        icon: const Icon(Icons.forward_5_rounded),
                      ),
                      if (isVideo)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            await controller.setVolume(
                              value.volume == 0 ? 1 : 0,
                            );
                          },
                          icon: Icon(
                            value.volume == 0
                                ? CupertinoIcons.speaker_slash_fill
                                : CupertinoIcons.speaker_2_fill,
                          ),
                        ),
                      const Spacer(),
                      Text(
                        '${_formatDuration(position)} / ${_formatDuration(duration)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.subtleText,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _ensureMediaController({required String path, required bool isVideo}) {
    if (_previewMediaController != null && _previewMediaPath == path) {
      return;
    }

    _disposePreviewMediaController();
    final controller = VideoPlayerController.file(File(path));
    _previewMediaController = controller;
    _previewMediaPath = path;
    _previewMediaInitializeFuture = controller.initialize().then((_) async {
      await controller.setLooping(isVideo);
      await controller.setVolume(isVideo ? 0 : 1);
      await controller.play();
    });
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Widget _buildFolderPreview({
    required String path,
    required BlueBizColors colors,
  }) {
    _compactPreviewFutureCache(_folderPreviewFutures);
    final infoFuture = _folderPreviewFutures.putIfAbsent(
      path,
      () => _loadFolderPreviewInfo(path),
    );
    return FutureBuilder<_FolderPreviewInfo>(
      future: infoFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final info = snapshot.data;
        if (info == null || info.errorMessage != null) {
          return _buildPreviewPlaceholder(colors);
        }
        final hasMoreSamples = info.totalCount > info.sampleNames.length;

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.divider),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _folderCountCell(
                      label: widget.text.items,
                      value: '${info.totalCount}',
                      colors: colors,
                    ),
                  ),
                  Expanded(
                    child: _folderCountCell(
                      label: widget.text.folder,
                      value: '${info.folderCount}',
                      colors: colors,
                    ),
                  ),
                  Expanded(
                    child: _folderCountCell(
                      label: widget.text.file,
                      value: '${info.fileCount}',
                      colors: colors,
                    ),
                  ),
                ],
              ),
            ),
            if (info.sampleNames.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                widget.text.folderOrFile,
                style: TextStyle(fontSize: 12, color: colors.subtleText),
              ),
              const SizedBox(height: 6),
              for (final name in info.sampleNames)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: colors.normalText),
                  ),
                ),
              if (hasMoreSamples)
                Text(
                  '...',
                  style: TextStyle(fontSize: 12, color: colors.subtleText),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildZipPreview({
    required String path,
    required BlueBizColors colors,
  }) {
    _compactPreviewFutureCache(_zipPreviewFutures);
    final infoFuture = _zipPreviewFutures.putIfAbsent(
      path,
      () => _loadZipPreviewInfo(path),
    );
    return FutureBuilder<_ZipPreviewInfo>(
      future: infoFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final info = snapshot.data;
        if (info == null || info.errorMessage != null) {
          return _buildPreviewPlaceholder(colors);
        }
        final hasMoreSamples = info.totalCount > info.sampleNames.length;

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.divider),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _folderCountCell(
                      label: widget.text.items,
                      value: '${info.totalCount}',
                      colors: colors,
                    ),
                  ),
                  Expanded(
                    child: _folderCountCell(
                      label: widget.text.folder,
                      value: '${info.folderCount}',
                      colors: colors,
                    ),
                  ),
                  Expanded(
                    child: _folderCountCell(
                      label: widget.text.file,
                      value: '${info.fileCount}',
                      colors: colors,
                    ),
                  ),
                ],
              ),
            ),
            if (info.sampleNames.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Archive Entries',
                style: TextStyle(fontSize: 12, color: colors.subtleText),
              ),
              const SizedBox(height: 6),
              for (final name in info.sampleNames)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: colors.normalText),
                  ),
                ),
              if (hasMoreSamples)
                Text(
                  '...',
                  style: TextStyle(fontSize: 12, color: colors.subtleText),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _folderCountCell({
    required String label,
    required String value,
    required BlueBizColors colors,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: colors.normalText,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11, color: colors.subtleText)),
      ],
    );
  }

  _PreviewKind _resolvePreviewKind({
    required String path,
    required bool isDirectory,
  }) {
    if (isDirectory) {
      return _PreviewKind.folder;
    }

    final ext = _extensionOf(path);
    const imageExts = <String>{
      'png',
      'jpg',
      'jpeg',
      'gif',
      'bmp',
      'webp',
      'heic',
      'heif',
      'tif',
      'tiff',
      'svg',
    };
    const icoExts = <String>{'ico'};
    const textExts = <String>{
      'txt',
      'md',
      'json',
      'yaml',
      'yml',
      'xml',
      'csv',
      'log',
      'ini',
      'dart',
      'js',
      'ts',
      'jsx',
      'tsx',
      'java',
      'kt',
      'swift',
      'm',
      'mm',
      'h',
      'hpp',
      'c',
      'cc',
      'cpp',
      'py',
      'go',
      'rs',
      'sh',
      'zsh',
      'html',
      'css',
      'scss',
      'sql',
    };
    const audioExts = <String>{'mp3', 'wav', 'aac', 'm4a', 'flac', 'ogg'};
    const videoExts = <String>{
      'mp4',
      'mov',
      'mkv',
      'avi',
      'webm',
      'm4v',
      'wmv',
    };

    if (imageExts.contains(ext)) {
      return _PreviewKind.image;
    }
    if (icoExts.contains(ext)) {
      return _PreviewKind.ico;
    }
    if (textExts.contains(ext)) {
      return _PreviewKind.text;
    }
    const pdfExts = <String>{'pdf'};
    const quickLookDocExts = <String>{
      'doc',
      'docx',
      'xls',
      'xlsx',
      'ppt',
      'pptx',
      'pages',
      'numbers',
      'key',
    };
    const archiveExts = <String>{'zip'};

    if (archiveExts.contains(ext)) {
      return _PreviewKind.archive;
    }
    if (pdfExts.contains(ext)) {
      return _PreviewKind.pdf;
    }
    if (quickLookDocExts.contains(ext)) {
      return _PreviewKind.quickLook;
    }
    if (audioExts.contains(ext)) {
      return _PreviewKind.audio;
    }
    if (videoExts.contains(ext)) {
      return _PreviewKind.video;
    }
    return _PreviewKind.other;
  }

  String _extensionOf(String path) {
    final lower = path.toLowerCase();
    final slash = lower.lastIndexOf('/');
    final backslash = lower.lastIndexOf(r'\');
    final separator = slash > backslash ? slash : backslash;
    final dot = lower.lastIndexOf('.');
    if (dot <= separator) {
      return '';
    }
    return lower.substring(dot + 1);
  }

  Future<_TextPreviewData> _loadTextPreview(String path) async {
    const maxBytes = 64 * 1024;
    try {
      final file = File(path);
      final raf = await file.open(mode: FileMode.read);
      final length = await raf.length();
      final size = length > maxBytes ? maxBytes : length;
      final bytes = await raf.read(size);
      await raf.close();

      final decoded = _decodeTextBytes(bytes);
      final suffix = length > maxBytes ? '\n\n... (truncated)' : '';
      return _TextPreviewData(
        content: '${decoded.content}$suffix',
        encodingLabel: decoded.encodingLabel,
      );
    } catch (_) {
      return _TextPreviewData(
        content: widget.text.placeholderPreview,
        encodingLabel: 'Unknown',
      );
    }
  }

  _DecodedText _decodeTextBytes(List<int> bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      return _DecodedText(
        content: utf8.decode(bytes.sublist(3), allowMalformed: true),
        encodingLabel: 'UTF-8 (BOM)',
      );
    }
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      return _DecodedText(
        content: _decodeUtf16(bytes.sublist(2), littleEndian: true),
        encodingLabel: 'UTF-16 LE',
      );
    }
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return _DecodedText(
        content: _decodeUtf16(bytes.sublist(2), littleEndian: false),
        encodingLabel: 'UTF-16 BE',
      );
    }
    if (_isValidUtf8(bytes)) {
      return _DecodedText(
        content: utf8.decode(bytes, allowMalformed: false),
        encodingLabel: 'UTF-8',
      );
    }
    return _DecodedText(
      content: latin1.decode(bytes, allowInvalid: true),
      encodingLabel: 'Latin-1',
    );
  }

  bool _isValidUtf8(List<int> bytes) {
    try {
      utf8.decode(bytes, allowMalformed: false);
      return true;
    } catch (_) {
      return false;
    }
  }

  String _decodeUtf16(List<int> bytes, {required bool littleEndian}) {
    final units = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      final unit = littleEndian
          ? (bytes[i] | (bytes[i + 1] << 8))
          : ((bytes[i] << 8) | bytes[i + 1]);
      units.add(unit);
    }
    return String.fromCharCodes(units);
  }

  Future<_FolderPreviewInfo> _loadFolderPreviewInfo(String path) async {
    var files = 0;
    var folders = 0;
    var total = 0;
    var truncated = false;
    final sampleNames = <String>[];

    try {
      await for (final entity in Directory(path).list(followLinks: false)) {
        total += 1;
        if (entity is Directory) {
          folders += 1;
        } else {
          files += 1;
        }
        if (sampleNames.length < 8) {
          sampleNames.add(widget.state.folderName(entity.path));
        }
        if (total >= 20000) {
          truncated = true;
          break;
        }
      }
      return _FolderPreviewInfo(
        totalCount: total,
        fileCount: files,
        folderCount: folders,
        truncated: truncated,
        sampleNames: sampleNames,
      );
    } catch (_) {
      return const _FolderPreviewInfo(
        totalCount: 0,
        fileCount: 0,
        folderCount: 0,
        truncated: false,
        sampleNames: <String>[],
        errorMessage: 'load_error',
      );
    }
  }

  Future<_ZipPreviewInfo> _loadZipPreviewInfo(String path) async {
    RandomAccessFile? raf;
    try {
      final file = File(path);
      if (!await file.exists()) {
        return const _ZipPreviewInfo(
          totalCount: 0,
          fileCount: 0,
          folderCount: 0,
          sampleNames: <String>[],
          errorMessage: 'not_found',
        );
      }

      raf = await file.open(mode: FileMode.read);
      final fileLength = await raf.length();
      if (fileLength < 22) {
        return const _ZipPreviewInfo(
          totalCount: 0,
          fileCount: 0,
          folderCount: 0,
          sampleNames: <String>[],
          errorMessage: 'invalid_zip',
        );
      }

      const maxTailBytes = 128 * 1024;
      final tailLength = fileLength < maxTailBytes ? fileLength : maxTailBytes;
      await raf.setPosition(fileLength - tailLength);
      final tailBytes = await raf.read(tailLength);
      final eocdIndex = _findZipEocdIndex(tailBytes);
      if (eocdIndex == -1) {
        return const _ZipPreviewInfo(
          totalCount: 0,
          fileCount: 0,
          folderCount: 0,
          sampleNames: <String>[],
          errorMessage: 'invalid_zip',
        );
      }

      final totalEntries = _readU16LE(tailBytes, eocdIndex + 10);
      final centralDirSize = _readU32LE(tailBytes, eocdIndex + 12);
      final centralDirOffset = _readU32LE(tailBytes, eocdIndex + 16);
      final zip64Marker = 0xFFFF;
      final zip64Marker32 = 0xFFFFFFFF;
      if (totalEntries == zip64Marker ||
          centralDirSize == zip64Marker32 ||
          centralDirOffset == zip64Marker32) {
        return const _ZipPreviewInfo(
          totalCount: 0,
          fileCount: 0,
          folderCount: 0,
          sampleNames: <String>[],
          errorMessage: 'zip64_unsupported',
        );
      }

      final directoryEnd = centralDirOffset + centralDirSize;
      if (directoryEnd > fileLength) {
        return const _ZipPreviewInfo(
          totalCount: 0,
          fileCount: 0,
          folderCount: 0,
          sampleNames: <String>[],
          errorMessage: 'invalid_zip',
        );
      }

      await raf.setPosition(centralDirOffset);
      var parsed = 0;
      var files = 0;
      var folders = 0;
      var total = 0;
      var truncated = false;
      final sampleNames = <String>[];

      while (parsed < totalEntries) {
        final pos = await raf.position();
        if (pos + 46 > directoryEnd) {
          break;
        }

        final header = await raf.read(46);
        if (header.length < 46) {
          break;
        }
        if (_readU32LE(header, 0) != 0x02014B50) {
          break;
        }

        final flags = _readU16LE(header, 8);
        final nameLen = _readU16LE(header, 28);
        final extraLen = _readU16LE(header, 30);
        final commentLen = _readU16LE(header, 32);
        final remain = directoryEnd - await raf.position();
        if (nameLen + extraLen + commentLen > remain) {
          break;
        }

        final nameBytes = await raf.read(nameLen);
        final isUtf8 = (flags & (1 << 11)) != 0;
        final rawName = isUtf8
            ? utf8.decode(nameBytes, allowMalformed: true)
            : latin1.decode(nameBytes, allowInvalid: true);
        final name = rawName.trim();
        final skipLen = extraLen + commentLen;
        if (skipLen > 0) {
          final skipFrom = await raf.position();
          await raf.setPosition(skipFrom + skipLen);
        }

        if (name.isNotEmpty) {
          total += 1;
          final isDirectory = name.endsWith('/') || name.endsWith(r'\');
          if (isDirectory) {
            folders += 1;
          } else {
            files += 1;
          }
          if (sampleNames.length < 8) {
            sampleNames.add(name);
          }
        }
        parsed += 1;

        if (total >= 20000) {
          truncated = true;
          break;
        }
      }

      return _ZipPreviewInfo(
        totalCount: total,
        fileCount: files,
        folderCount: folders,
        truncated: truncated,
        sampleNames: sampleNames,
      );
    } catch (_) {
      return const _ZipPreviewInfo(
        totalCount: 0,
        fileCount: 0,
        folderCount: 0,
        sampleNames: <String>[],
        errorMessage: 'load_error',
      );
    } finally {
      await raf?.close();
    }
  }

  int _findZipEocdIndex(List<int> bytes) {
    for (var i = bytes.length - 22; i >= 0; i -= 1) {
      if (_readU32LE(bytes, i) == 0x06054B50) {
        return i;
      }
    }
    return -1;
  }

  int _readU16LE(List<int> bytes, int offset) {
    return bytes[offset] | (bytes[offset + 1] << 8);
  }

  int _readU32LE(List<int> bytes, int offset) {
    return bytes[offset] |
        (bytes[offset + 1] << 8) |
        (bytes[offset + 2] << 16) |
        (bytes[offset + 3] << 24);
  }

  void _compactPreviewFutureCache<T>(Map<String, Future<T>> cache) {
    const maxEntries = 120;
    if (cache.length <= maxEntries) {
      return;
    }
    final removeCount = cache.length - maxEntries;
    final staleKeys = cache.keys.take(removeCount).toList();
    for (final key in staleKeys) {
      cache.remove(key);
    }
  }

  Widget _miniTab({
    required String label,
    IconData? leadingIcon,
    required bool selected,
    required VoidCallback onTap,
    required BlueBizColors colors,
  }) {
    final textColor = selected ? colors.highlightText : colors.subtleText;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: selected ? colors.activeTab : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingIcon != null) ...[
                Icon(leadingIcon, size: 12, color: colors.accent),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: textColor,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPropertyPanel(BlueBizColors colors, List<FsEntry> entries) {
    final state = widget.state;
    final selectedPaths = _selectedEntryPaths.toList(growable: false);

    if (selectedPaths.length > 1) {
      return _buildMultiSelectionPropertyPanel(
        colors: colors,
        selectedPaths: selectedPaths,
      );
    }

    final target = selectedPaths.isEmpty
        ? (state.isFolderTab ? state.activeTab.currentPath : '')
        : selectedPaths.first;
    if (target.isEmpty) {
      return const SizedBox.shrink();
    }
    _compactPreviewFutureCache(_pathMetaFutures);
    final metaFuture = _pathMetaFutures.putIfAbsent(
      target,
      () => _loadPathMeta(target),
    );
    return FutureBuilder<_PathMeta?>(
      future: metaFuture,
      builder: (context, metaSnapshot) {
        if (metaSnapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final meta = metaSnapshot.data;
        if (meta == null) {
          return const SizedBox.shrink();
        }

        final stat = meta.stat;
        if (!meta.isDirectory) {
          _compactPreviewFutureCache(_kindLabelFutures);
          final kindFuture = _kindLabelFutures.putIfAbsent(
            target,
            () => _resolveKindLabel(target, isDirectory: false),
          );
          return FutureBuilder<String>(
            future: kindFuture,
            builder: (context, snapshot) {
              final kind = snapshot.data ?? widget.text.file;
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _propertyRow(
                    widget.text.name,
                    state.folderName(target),
                    colors,
                  ),
                  _propertyRow(widget.text.absolutePath, target, colors),
                  _propertyRow(widget.text.kind, kind, colors),
                  if (stat != null) ...[
                    _propertyRow(
                      widget.text.createdTime,
                      _formatDate(meta.createdAt ?? stat.changed),
                      colors,
                    ),
                    _propertyRow(
                      widget.text.updatedTime,
                      _formatDate(stat.modified),
                      colors,
                    ),
                    _propertyRow(
                      widget.text.size,
                      _formatSize(stat.size),
                      colors,
                    ),
                    if (selectedPaths.isEmpty)
                      _propertyRow(
                        widget.text.clipboard,
                        _clipboardActionLabel(state),
                        colors,
                      ),
                  ],
                ],
              );
            },
          );
        }

        _compactPreviewFutureCache(_selectionSizeFutures);
        final folderSizeFuture = _selectionSizeFutures.putIfAbsent(
          'dir::$target',
          () => _computeSelectionTotalSizeMaybe(<String>[target]),
        );
        return FutureBuilder<int?>(
          future: folderSizeFuture,
          builder: (context, snapshot) {
            final sizeValue =
                snapshot.connectionState == ConnectionState.waiting
                ? '...'
                : (snapshot.data == null ? '-' : _formatSize(snapshot.data!));
            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _propertyRow(
                  widget.text.name,
                  state.folderName(target),
                  colors,
                ),
                _propertyRow(widget.text.absolutePath, target, colors),
                _propertyRow(widget.text.kind, widget.text.folder, colors),
                if (stat != null) ...[
                  _propertyRow(
                    widget.text.createdTime,
                    _formatDate(meta.createdAt ?? stat.changed),
                    colors,
                  ),
                  _propertyRow(
                    widget.text.updatedTime,
                    _formatDate(stat.modified),
                    colors,
                  ),
                  _propertyRow(widget.text.size, sizeValue, colors),
                  if (selectedPaths.isEmpty)
                    _propertyRow(
                      widget.text.clipboard,
                      _clipboardActionLabel(state),
                      colors,
                    ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Future<_PathMeta?> _loadPathMeta(String path) async {
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return null;
    }

    FileStat? stat;
    try {
      stat = await FileStat.stat(path);
    } catch (_) {
      stat = null;
    }
    final nativeDates = await FileMetadataService.datesForPath(path);
    return _PathMeta(
      isDirectory: type == FileSystemEntityType.directory,
      stat: stat,
      createdAt: nativeDates?.createdAt ?? nativeDates?.dateAddedAt,
    );
  }

  Future<String> _resolveKindLabel(
    String path, {
    required bool isDirectory,
  }) async {
    if (isDirectory) {
      return widget.text.folder;
    }

    if (Platform.isMacOS) {
      try {
        final result = await Process.run('mdls', <String>[
          '-name',
          'kMDItemKind',
          '-raw',
          path,
        ]);
        if (result.exitCode == 0) {
          final raw = result.stdout.toString().trim();
          if (raw.isNotEmpty && raw != '(null)') {
            return raw;
          }
        }
      } catch (_) {
        // Fall through to extension fallback.
      }
    }

    final ext = _extensionOf(path);
    if (ext.isEmpty) {
      return widget.text.file;
    }
    return widget.text.fileKindWithExtension(ext);
  }

  Widget _buildMultiSelectionPropertyPanel({
    required BlueBizColors colors,
    required List<String> selectedPaths,
  }) {
    final state = widget.state;
    var folderCount = 0;
    var fileCount = 0;
    for (final path in selectedPaths) {
      final type = FileSystemEntity.typeSync(path);
      if (type == FileSystemEntityType.directory) {
        folderCount += 1;
      } else if (type == FileSystemEntityType.file) {
        fileCount += 1;
      }
    }

    final sizeKey = selectedPaths.join('\u0001');
    _compactPreviewFutureCache(_selectionSizeFutures);
    final sizeFuture = _selectionSizeFutures.putIfAbsent(
      sizeKey,
      () => _computeSelectionTotalSizeMaybe(selectedPaths),
    );

    return FutureBuilder<int?>(
      future: sizeFuture,
      builder: (context, snapshot) {
        final computedSize = snapshot.data;
        final itemValue = computedSize == null
            ? '${selectedPaths.length}'
            : '${selectedPaths.length} (${_formatSize(computedSize)})';

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _propertyRow(widget.text.items, itemValue, colors),
            _propertyRow(widget.text.folder, '$folderCount', colors),
            _propertyRow(widget.text.file, '$fileCount', colors),
            const SizedBox(height: 8),
            Text(
              widget.text.folderOrFile,
              style: TextStyle(fontSize: 12, color: colors.subtleText),
            ),
            const SizedBox(height: 6),
            for (final path in selectedPaths)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  state.folderName(path),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: colors.normalText),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<int?> _computeSelectionTotalSizeMaybe(List<String> paths) async {
    final deadline = DateTime.now().add(const Duration(milliseconds: 2000));
    var total = 0;
    for (final path in paths) {
      if (DateTime.now().isAfter(deadline)) {
        return null;
      }
      final type = FileSystemEntity.typeSync(path);
      if (type == FileSystemEntityType.file) {
        try {
          total += File(path).lengthSync();
        } catch (_) {
          // Ignore inaccessible files.
        }
      } else if (type == FileSystemEntityType.directory) {
        final dirSize = await _computeDirectorySizeMaybe(path, deadline);
        if (dirSize == null) {
          return null;
        }
        total += dirSize;
      }
    }
    return total;
  }

  Future<int?> _computeDirectorySizeMaybe(
    String path,
    DateTime deadline,
  ) async {
    var total = 0;
    try {
      await for (final entity in Directory(
        path,
      ).list(recursive: true, followLinks: false)) {
        if (DateTime.now().isAfter(deadline)) {
          return null;
        }
        if (entity is File) {
          try {
            total += await entity.length();
          } catch (_) {
            // Ignore inaccessible files.
          }
        }
      }
      return total;
    } catch (_) {
      return total;
    }
  }

  String _clipboardActionLabel(ExplorerState state) {
    final action = state.pendingClipboard?.action;
    if (action == null) {
      return '-';
    }
    return widget.text.clipboardActionLabel(action);
  }

  Widget _propertyRow(String key, String value, BlueBizColors colors) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.divider),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 88,
                child: Text(
                  key,
                  style: TextStyle(fontSize: 12, color: colors.subtleText),
                ),
              ),
              Expanded(
                child: SelectableText(
                  value,
                  style: TextStyle(fontSize: 12, color: colors.normalText),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PathMeta {
  const _PathMeta({
    required this.isDirectory,
    required this.stat,
    required this.createdAt,
  });

  final bool isDirectory;
  final FileStat? stat;
  final DateTime? createdAt;
}

enum _PreviewKind {
  folder,
  image,
  ico,
  text,
  pdf,
  archive,
  quickLook,
  audio,
  video,
  other,
}

class _FolderPreviewInfo {
  const _FolderPreviewInfo({
    required this.totalCount,
    required this.fileCount,
    required this.folderCount,
    required this.truncated,
    required this.sampleNames,
    this.errorMessage,
  });

  final int totalCount;
  final int fileCount;
  final int folderCount;
  final bool truncated;
  final List<String> sampleNames;
  final String? errorMessage;
}

class _ZipPreviewInfo {
  const _ZipPreviewInfo({
    required this.totalCount,
    required this.fileCount,
    required this.folderCount,
    required this.sampleNames,
    this.truncated = false,
    this.errorMessage,
  });

  final int totalCount;
  final int fileCount;
  final int folderCount;
  final List<String> sampleNames;
  final bool truncated;
  final String? errorMessage;
}

class _TextPreviewData {
  const _TextPreviewData({required this.content, required this.encodingLabel});

  final String content;
  final String encodingLabel;
}

class _DecodedText {
  const _DecodedText({required this.content, required this.encodingLabel});

  final String content;
  final String encodingLabel;
}
