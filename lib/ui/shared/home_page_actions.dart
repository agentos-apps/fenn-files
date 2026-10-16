part of 'home_page.dart';

extension _HomePageActions on _SharedHomePageState {
  static const double _appSubmenuGap = 2;
  static const Duration _appSubmenuOpenDelay = Duration(milliseconds: 180);
  static const Duration _appSubmenuCloseDelay = Duration(milliseconds: 140);
  static const double _appSubmenuVerticalPadding = 4;
  static const double _appSubmenuMaxHeight = 360;

  void _cancelAppSubmenuOpen() {
    _openWithSubmenuOpenTimer?.cancel();
    _openWithSubmenuOpenTimer = null;
    _openWithSubmenuRequestId++;
  }

  String _platformShortcut(String key) {
    if (Platform.isMacOS) {
      if (key == 'Enter') {
        return '↵';
      }
      if (key == 'Shift+Enter') {
        return '⇧↵';
      }
      return '⌘$key';
    }
    return 'Ctrl+$key';
  }

  String _deleteShortcutLabel() {
    if (Platform.isMacOS) {
      return '⌫';
    }
    return 'Delete';
  }

  Future<void> _pasteIntoCurrentDirectory() async {
    await widget.state.pasteClipboardToCurrentDirectory();
    if (!mounted) {
      return;
    }
    _update(() {
      _selectedEntryPaths.clear();
      _selectionAnchorPath = null;
      _previewTargetPath = null;
    });
  }

  Future<void> _undoLastOperation() async {
    if (!mounted) {
      return;
    }
    try {
      final affectedCount = await widget.state.undoLastOperation();
      if (!mounted) {
        return;
      }
      if (affectedCount <= 0) {
        _showSnack(widget.text.nothingToUndo);
        return;
      }
      _update(() {
        _selectedEntryPaths.clear();
        _selectionAnchorPath = null;
        _previewTargetPath = null;
      });
    } catch (_) {
      if (mounted) {
        _showSnack(widget.text.undoFailed);
      }
    }
  }

  void _cancelAppSubmenuClose() {
    _openWithSubmenuCloseTimer?.cancel();
    _openWithSubmenuCloseTimer = null;
  }

  void _scheduleAppSubmenuOpen({
    required Offset origin,
    required double width,
    required Future<void> Function(Offset origin, double width, int requestId)
    openSubmenu,
  }) {
    _cancelAppSubmenuOpen();
    final requestId = _openWithSubmenuRequestId;
    _openWithSubmenuOpenTimer = Timer(_appSubmenuOpenDelay, () {
      _openWithSubmenuOpenTimer = null;
      if (!mounted || !_isPointerInOpenWithItem || _isOpenWithSubmenuOpen) {
        return;
      }
      unawaited(openSubmenu(origin, width, requestId));
    });
  }

  void _activateAppSubmenuItemExitSuppression() {
    _suppressOpenWithItemExit = true;
    _openWithSuppressItemExitTimer?.cancel();
    _openWithSuppressItemExitTimer = Timer(
      const Duration(milliseconds: 220),
      () => _suppressOpenWithItemExit = false,
    );
  }

  void _scheduleAppSubmenuClose() {
    _cancelAppSubmenuClose();
    _openWithSubmenuCloseTimer = Timer(_appSubmenuCloseDelay, () {
      if (!_isOpenWithSubmenuOpen ||
          _isPointerInOpenWithItem ||
          _isPointerInOpenWithSubmenu) {
        return;
      }
      _removeAppSubmenu(closePrimary: false);
    });
  }

  void _removeAppSubmenu({required bool closePrimary}) {
    _cancelAppSubmenuOpen();
    _openWithSubmenuEntry?.remove();
    _openWithSubmenuEntry = null;
    _isOpenWithSubmenuOpen = false;
    _isPointerInOpenWithSubmenu = false;
    _cancelAppSubmenuClose();
    if (closePrimary && _entryContextMenuOpening && mounted) {
      Navigator.of(context).pop('_dismissPrimaryAfterSubmenuOutsideTap');
    }
  }

  TextStyle _submenuTextStyle() {
    return TextStyle(
      color: _colors(context).normalText,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.1,
    );
  }

  double _openWithMenuWidth(List<String> labels, TextStyle style) {
    final textDirection = Directionality.of(context);
    var maxTextWidth = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        maxLines: 1,
        textDirection: textDirection,
      )..layout();
      if (painter.width > maxTextWidth) {
        maxTextWidth = painter.width;
      }
    }
    return (maxTextWidth + 52).clamp(160, 380).toDouble();
  }

  Offset _resolveSubmenuPosition({
    required Offset anchorOrigin,
    required double anchorWidth,
    required double submenuWidth,
    required double submenuHeight,
  }) {
    final mediaSize = MediaQuery.sizeOf(context);
    final desiredRight = anchorOrigin.dx + anchorWidth + _appSubmenuGap;
    final desiredLeft = anchorOrigin.dx - submenuWidth - _appSubmenuGap;

    double left = desiredRight;
    if (left + submenuWidth > mediaSize.width) {
      left = desiredLeft;
    }
    if (left < 0) {
      left = (mediaSize.width - submenuWidth).clamp(0, mediaSize.width);
    }
    if (left + submenuWidth > mediaSize.width) {
      left = mediaSize.width - submenuWidth;
    }

    double top = anchorOrigin.dy;
    if (top + submenuHeight > mediaSize.height) {
      top = mediaSize.height - submenuHeight;
    }
    if (top < 0) {
      top = 0;
    }

    return Offset(left, top);
  }

  PopupMenuItem<String> _buildSubmenuMenuItem({
    required String label,
    required Future<void> Function(Offset origin, double width, int requestId)
    openSubmenu,
  }) {
    return PopupMenuItem<String>(
      enabled: false,
      value: '_openWithDisabled',
      height: _menuItemHeight,
      child: Builder(
        builder: (itemContext) {
          return MouseRegion(
            onEnter: (_) {
              if (!Platform.isMacOS) {
                return;
              }
              final box = itemContext.findRenderObject() as RenderBox?;
              if (box == null) {
                return;
              }
              _isPointerInOpenWithItem = true;
              _cancelAppSubmenuClose();
              _scheduleAppSubmenuOpen(
                origin: box.localToGlobal(Offset.zero),
                width: box.size.width,
                openSubmenu: openSubmenu,
              );
            },
            onExit: (_) {
              _isPointerInOpenWithItem = false;
              _cancelAppSubmenuOpen();
              if (_suppressOpenWithItemExit) {
                _scheduleAppSubmenuClose();
                return;
              }
              _scheduleAppSubmenuClose();
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                final box = itemContext.findRenderObject() as RenderBox?;
                if (box == null) {
                  return;
                }
                _isPointerInOpenWithItem = true;
                _cancelAppSubmenuClose();
                _cancelAppSubmenuOpen();
                final requestId = _openWithSubmenuRequestId;
                unawaited(
                  openSubmenu(
                    box.localToGlobal(Offset.zero),
                    box.size.width,
                    requestId,
                  ),
                );
              },
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _colors(context).normalText,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        height: 1.1,
                      ),
                    ),
                  ),
                  Icon(
                    CupertinoIcons.chevron_right,
                    size: 11,
                    color: _colors(context).subtleText,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  PopupMenuItem<String> _buildOpenWithMenuItem({
    required String path,
    required String label,
  }) {
    return _buildSubmenuMenuItem(
      label: label,
      openSubmenu: (origin, width, requestId) async {
        if (_isOpenWithSubmenuOpen) {
          return;
        }
        _activateAppSubmenuItemExitSuppression();
        await _showOpenWithSubmenu(
          anchorOrigin: origin,
          anchorWidth: width,
          path: path,
          requestId: requestId,
        );
      },
    );
  }

  PopupMenuItem<String> _buildOpenInTerminalMenuItem({required String label}) {
    return _menuItem('openInTerminal', label);
  }

  PopupMenuItem<String> _buildOpenInFileManagerMenuItem({
    required String label,
  }) {
    return _menuItem('openInFileManager', label);
  }

  PopupMenuItem<String> _buildAgentMenuItem({
    required String label,
    required List<FsEntry> selectedEntries,
  }) {
    return _buildSubmenuMenuItem(
      label: label,
      openSubmenu: (origin, width, requestId) async {
        if (_isOpenWithSubmenuOpen) {
          return;
        }
        _activateAppSubmenuItemExitSuppression();
        final canAddToAgent = await _canAddSelectedImageToAgent(
          selectedEntries,
        );
        _showAgentActionsSubmenu(
          anchorOrigin: origin,
          anchorWidth: width,
          selectedEntries: selectedEntries,
          canAddToAgent: canAddToAgent,
          requestId: requestId,
        );
      },
    );
  }

  Future<void> _openEntry(String path) async {
    final ok = await FileOpenService.open(path);
    if (!ok) {
      _showSnack(widget.text.openFailed);
    }
  }

  Future<void> _openCurrentFolderInFileManager() async {
    final currentPath = widget.state.activeTab.currentPath;
    final ok = await FileOpenService.open(currentPath);
    if (!ok && mounted) {
      _showSnack(widget.text.openInFileManagerFailed);
    }
  }

  Future<void> _revealEntriesInFileManager(List<FsEntry> entries) async {
    if (entries.isEmpty) {
      return;
    }

    if (entries.length == 1 && entries.first.isDirectory) {
      final ok = await FileOpenService.open(entries.first.path);
      if (!ok && mounted) {
        _showSnack(widget.text.openInFileManagerFailed);
      }
      return;
    }

    final groups = <String, List<String>>{};
    for (final entry in entries) {
      final parentPath = p.dirname(entry.path);
      groups.putIfAbsent(parentPath, () => <String>[]).add(entry.path);
    }

    var allSucceeded = true;
    for (final paths in groups.values) {
      final ok = await FileOpenService.revealInFileManager(paths);
      if (!ok) {
        allSucceeded = false;
      }
    }

    if (!allSucceeded && mounted) {
      _showSnack(widget.text.openInFileManagerFailed);
    }
  }

  Future<void> _openEntryInFileManager(FsEntry entry) async {
    final entries = _selectedEntriesForContext(entry);
    final okEntries = entries.isNotEmpty ? entries : <FsEntry>[entry];
    await _revealEntriesInFileManager(okEntries);
  }

  Future<void> _openSelectedEntriesInFileManager(List<FsEntry> entries) async {
    await _revealEntriesInFileManager(entries);
  }

  FsEntry? _findEntryByPath(String path) {
    for (final entry in widget.state.activeEntries) {
      if (entry.path == path) {
        return entry;
      }
    }
    return null;
  }

  FsEntry? _singleSelectedEntry(List<FsEntry> entries) {
    final selectedPath = _singleSelectedPath();
    if (selectedPath == null) {
      return null;
    }
    for (final entry in entries) {
      if (entry.path == selectedPath) {
        return entry;
      }
    }
    return _findEntryByPath(selectedPath);
  }

  Future<void> _openEntryWith(String path) async {
    String? appPath;
    if (Platform.isMacOS) {
      final apps = await FileOpenService.listOpenWithApps(path);
      if (apps.isEmpty) {
        _showSnack(widget.text.noCompatibleApps);
        return;
      }
      if (!mounted) {
        return;
      }
      appPath = await showDialog<String>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Text(widget.text.chooseApplication),
            content: SizedBox(
              width: 420,
              height: 320,
              child: ListView.separated(
                itemCount: apps.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final app = apps[index];
                  return ListTile(
                    dense: true,
                    title: Text(
                      app.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      app.path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.of(context).pop(app.path),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(widget.text.cancel),
              ),
            ],
          );
        },
      );
    } else {
      appPath = await FileOpenService.askAppPath(
        context,
        title: widget.text.chooseApplication,
        hint: widget.text.appPathHint,
        confirm: widget.text.confirm,
        cancel: widget.text.cancel,
      );
    }

    if (appPath == null || appPath.isEmpty) {
      return;
    }

    final ok = await FileOpenService.openWith(path: path, appPath: appPath);
    if (!ok) {
      _showSnack(widget.text.openWithFailed);
    }
  }

  Future<void> _showOpenWithSubmenu({
    required Offset anchorOrigin,
    required double anchorWidth,
    required String path,
    required int requestId,
  }) async {
    if (Platform.isMacOS) {
      final submenuStyle = _submenuTextStyle();
      final menuState = ValueNotifier<_OpenWithSubmenuState>(
        _OpenWithSubmenuState.loading(),
      );
      final submenuWidthNotifier = ValueNotifier<double>(
        _openWithMenuWidth(<String>[widget.text.loading], submenuStyle),
      );
      final submenuPosition = _resolveSubmenuPosition(
        anchorOrigin: anchorOrigin,
        anchorWidth: anchorWidth,
        submenuWidth: submenuWidthNotifier.value,
        submenuHeight: (_menuItemHeight * 3) + (_appSubmenuVerticalPadding * 2),
      );

      _showAppSubmenuOverlay(
        globalPosition: submenuPosition,
        submenuWidthListenable: submenuWidthNotifier,
        child: ValueListenableBuilder<_OpenWithSubmenuState>(
          valueListenable: menuState,
          builder: (context, state, _) {
            return _buildOpenWithSubmenuContent(
              state: state,
              path: path,
              style: submenuStyle,
            );
          },
        ),
      );
      unawaited(
        _populateOpenWithSubmenu(
          path: path,
          requestId: requestId,
          stateNotifier: menuState,
          widthNotifier: submenuWidthNotifier,
          style: submenuStyle,
        ),
      );
      return;
    }

    await _openEntryWith(path);
  }

  Future<void> _populateOpenWithSubmenu({
    required String path,
    required int requestId,
    required ValueNotifier<_OpenWithSubmenuState> stateNotifier,
    required ValueNotifier<double> widthNotifier,
    required TextStyle style,
  }) async {
    try {
      final defaultPath = await FileOpenService.defaultOpenWithAppPath(path);
      if (!mounted || requestId != _openWithSubmenuRequestId) {
        return;
      }
      if (defaultPath != null) {
        stateNotifier.value = stateNotifier.value.copyWith(
          defaultApp: _OpenWithAppRow.loading(defaultPath, isDefault: true),
        );
        _updateOpenWithSubmenuWidth(
          state: stateNotifier.value,
          widthNotifier: widthNotifier,
          style: style,
        );

        unawaited(
          FileOpenService.appInfoForPath(defaultPath, isDefault: true).then((
            app,
          ) {
            if (!mounted ||
                requestId != _openWithSubmenuRequestId ||
                app == null) {
              return;
            }
            stateNotifier.value = stateNotifier.value.copyWith(
              defaultApp: _OpenWithAppRow.loaded(app),
              hasResolvedAnyResult: true,
            );
            _updateOpenWithSubmenuWidth(
              state: stateNotifier.value,
              widthNotifier: widthNotifier,
              style: style,
            );
          }),
        );
      }

      final appPaths = await FileOpenService.listOpenWithAppPaths(path);
      if (!mounted || requestId != _openWithSubmenuRequestId) {
        return;
      }
      if (appPaths.isEmpty) {
        stateNotifier.value = _OpenWithSubmenuState.empty();
        return;
      }

      final otherPaths = appPaths
          .where((appPath) => appPath != defaultPath)
          .toList(growable: false);
      stateNotifier.value = stateNotifier.value.copyWith(
        others: otherPaths
            .map((appPath) => _OpenWithAppRow.loading(appPath))
            .toList(growable: false),
        isLoadingOthers: otherPaths.isNotEmpty,
        hasResolvedAnyResult: defaultPath != null,
      );
      _updateOpenWithSubmenuWidth(
        state: stateNotifier.value,
        widthNotifier: widthNotifier,
        style: style,
      );

      if (defaultPath == null && otherPaths.isEmpty) {
        stateNotifier.value = _OpenWithSubmenuState.empty();
        return;
      }

      for (final appPath in otherPaths) {
        unawaited(
          FileOpenService.appInfoForPath(appPath).then((app) {
            if (!mounted ||
                requestId != _openWithSubmenuRequestId ||
                app == null) {
              return;
            }
            final currentOthers = List<_OpenWithAppRow>.from(
              stateNotifier.value.others,
            );
            final index = currentOthers.indexWhere(
              (item) => item.path == appPath,
            );
            if (index == -1) {
              return;
            }
            currentOthers[index] = _OpenWithAppRow.loaded(app);
            final unresolved = currentOthers.any((item) => item.app == null);
            stateNotifier.value = stateNotifier.value.copyWith(
              others: currentOthers,
              isLoadingOthers: unresolved,
              hasResolvedAnyResult: true,
            );
            _updateOpenWithSubmenuWidth(
              state: stateNotifier.value,
              widthNotifier: widthNotifier,
              style: style,
            );
          }),
        );
      }
    } catch (_) {
      if (!mounted || requestId != _openWithSubmenuRequestId) {
        return;
      }
      stateNotifier.value = _OpenWithSubmenuState.empty();
    }
  }

  void _updateOpenWithSubmenuWidth({
    required _OpenWithSubmenuState state,
    required ValueNotifier<double> widthNotifier,
    required TextStyle style,
  }) {
    final labels = <String>[];
    if (state.defaultApp case final defaultRow?) {
      labels.add(defaultRow.displayLabel(widget.text.loading));
    }
    labels.addAll(
      state.others.map((row) => row.displayLabel(widget.text.loading)),
    );
    if (labels.isEmpty) {
      labels.add(widget.text.loading);
    }
    widthNotifier.value = _openWithMenuWidth(labels, style);
  }

  Widget _buildOpenWithSubmenuContent({
    required _OpenWithSubmenuState state,
    required String path,
    required TextStyle style,
  }) {
    final colors = _colors(context);
    if (state.isEmpty) {
      return SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            widget.text.noCompatibleApps,
            style: style.copyWith(color: colors.subtleText),
          ),
        ),
      );
    }

    final children = <Widget>[
      if (state.defaultApp case final row?)
        _buildOpenWithAppRowWidget(row: row, path: path, style: style),
      if (state.defaultApp != null && state.others.isNotEmpty)
        Divider(height: 1, color: colors.divider),
      for (final row in state.others)
        _buildOpenWithAppRowWidget(row: row, path: path, style: style),
    ];

    if (children.isEmpty) {
      children.add(
        _buildOpenWithLoadingRow(label: widget.text.loading, style: style),
      );
      children.add(
        _buildOpenWithLoadingRow(label: widget.text.loading, style: style),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4),
      shrinkWrap: true,
      children: children,
    );
  }

  Widget _buildOpenWithAppRowWidget({
    required _OpenWithAppRow row,
    required String path,
    required TextStyle style,
  }) {
    final app = row.app;
    if (app == null) {
      return _buildOpenWithLoadingRow(
        label: row.displayLabel(widget.text.loading),
        style: style,
      );
    }
    return _buildOpenWithAppItem(
      app: app,
      path: path,
      label: row.displayLabel(widget.text.loading),
      style: style,
    );
  }

  Widget _buildOpenWithLoadingRow({
    required String label,
    required TextStyle style,
  }) {
    final colors = _colors(context);
    return SizedBox(
      height: _menuItemHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 1.6,
                color: colors.subtleText,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style.copyWith(color: colors.subtleText),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAgentActionsSubmenu({
    required Offset anchorOrigin,
    required double anchorWidth,
    required List<FsEntry> selectedEntries,
    required bool canAddToAgent,
    required int requestId,
  }) {
    if (!mounted || requestId != _openWithSubmenuRequestId) {
      return;
    }
    final submenuStyle = _submenuTextStyle();
    final submenuWidth = _openWithMenuWidth(<String>[
      widget.text.agentAddAction,
      widget.text.agentReferenceAction,
    ], submenuStyle);
    final estimatedHeight =
        ((_menuItemHeight * 2) + (_appSubmenuVerticalPadding * 2)).toDouble();
    final submenuPosition = _resolveSubmenuPosition(
      anchorOrigin: anchorOrigin,
      anchorWidth: anchorWidth,
      submenuWidth: submenuWidth,
      submenuHeight: estimatedHeight,
    );

    _showAppSubmenuOverlay(
      globalPosition: submenuPosition,
      submenuWidthListenable: ValueNotifier<double>(submenuWidth),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 4),
        shrinkWrap: true,
        children: [
          _buildAgentActionItem(
            label: widget.text.agentAddAction,
            style: submenuStyle,
            enabled: canAddToAgent,
            onTap: () async {
              _removeAppSubmenu(closePrimary: true);
              await _addImageEntryToAgent(selectedEntries);
            },
          ),
          _buildAgentActionItem(
            label: widget.text.agentReferenceAction,
            style: submenuStyle,
            onTap: () async {
              _removeAppSubmenu(closePrimary: true);
              await _quoteEntriesToAgent(selectedEntries);
            },
          ),
        ],
      ),
    );
  }

  void _showAppSubmenuOverlay({
    required Offset globalPosition,
    required ValueNotifier<double> submenuWidthListenable,
    required Widget child,
  }) {
    _isOpenWithSubmenuOpen = true;
    _isPointerInOpenWithSubmenu = false;
    _openWithSubmenuOpenTimer = null;
    _cancelAppSubmenuClose();
    _openWithSubmenuEntry?.remove();
    final overlay = Overlay.of(context, rootOverlay: true);
    final popupTheme = PopupMenuTheme.of(context);
    final menuColor = popupTheme.color ?? _colors(context).panel;
    final menuShape =
        popupTheme.shape ??
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

    _openWithSubmenuEntry = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (_) {
                  _removeAppSubmenu(closePrimary: true);
                },
              ),
            ),
            Positioned(
              left: globalPosition.dx,
              top: globalPosition.dy,
              child: MouseRegion(
                onEnter: (_) {
                  _isPointerInOpenWithSubmenu = true;
                  _cancelAppSubmenuClose();
                },
                onExit: (_) {
                  _isPointerInOpenWithSubmenu = false;
                  _scheduleAppSubmenuClose();
                },
                child: Material(
                  color: Colors.transparent,
                  child: ValueListenableBuilder<double>(
                    valueListenable: submenuWidthListenable,
                    builder: (context, submenuWidth, _) {
                      return Container(
                        constraints: BoxConstraints(
                          minWidth: submenuWidth,
                          maxWidth: submenuWidth,
                          maxHeight: _appSubmenuMaxHeight,
                        ),
                        decoration: ShapeDecoration(
                          color: menuColor,
                          shape: menuShape,
                          shadows: const [
                            BoxShadow(
                              blurRadius: 18,
                              offset: Offset(0, 8),
                              color: Color(0x33000000),
                            ),
                          ],
                        ),
                        child: child,
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    overlay.insert(_openWithSubmenuEntry!);
  }

  Widget _buildOpenWithAppItem({
    required OpenWithApp app,
    required String path,
    required String label,
    required TextStyle style,
  }) {
    final colors = _colors(context);
    final hasVersion = app.version != null && app.version!.isNotEmpty;
    final content = Row(
      children: [
        _OpenWithAppIcon(appPath: app.path),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
    return _HoverMenuItem(
      height: _menuItemHeight,
      hoverColor: colors.hover.withAlpha(26),
      onTap: () async {
        _removeAppSubmenu(closePrimary: true);
        final ok = await FileOpenService.openWith(
          path: path,
          appPath: app.path,
        );
        if (!ok) {
          _showSnack(widget.text.openWithFailed);
        }
      },
      child: hasVersion
          ? content
          : Tooltip(
              message: app.path,
              waitDuration: const Duration(milliseconds: 250),
              child: content,
            ),
    );
  }

  Widget _buildAgentActionItem({
    required String label,
    required TextStyle style,
    bool enabled = true,
    required Future<void> Function() onTap,
  }) {
    final colors = _colors(context);
    return _HoverMenuItem(
      height: _menuItemHeight,
      hoverColor: colors.hover.withAlpha(26),
      enabled: enabled,
      onTap: enabled ? onTap : null,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(color: enabled ? style.color : colors.subtleText),
      ),
    );
  }

  List<FsEntry> _selectedEntriesForContext(FsEntry entry) {
    final selectedPaths = _selectedEntryPaths.contains(entry.path)
        ? _selectedEntryPaths.toList()
        : <String>[entry.path];
    final entries = <FsEntry>[];
    for (final path in selectedPaths) {
      final selectedEntry = _findEntryByPath(path);
      if (selectedEntry == null) {
        continue;
      }
      entries.add(selectedEntry);
    }
    return entries;
  }

  String _quoteValue(String value) {
    return jsonEncode(value);
  }

  String _formatAgentReferenceEntry(FsEntry entry) {
    final fields = <String>[
      'path: ${_quoteValue(entry.path)}',
      'createTime: ${_quoteValue(entry.createdAt.toIso8601String())}',
      'updateTime: ${_quoteValue(entry.updatedAt.toIso8601String())}',
      'size: ${entry.size}',
      if (entry.isDirectory) 'isDir: true',
    ];
    return '{${fields.join(', ')}}';
  }

  String _buildAgentReferenceDraft(List<FsEntry> selectedEntries) {
    final payload = selectedEntries.length == 1
        ? _formatAgentReferenceEntry(selectedEntries.first)
        : '[${selectedEntries.map(_formatAgentReferenceEntry).join(', ')}]';
    return '```\n$payload\n```\n';
  }

  static const Set<String> _agentImageExtensions = <String>{
    '.png',
    '.jpg',
    '.jpeg',
    '.gif',
    '.webp',
    '.bmp',
    '.heic',
  };

  bool _isImagePath(String path) {
    return _agentImageExtensions.contains(p.extension(path).toLowerCase());
  }

  String _mimeTypeForImagePath(String path) {
    switch (p.extension(path).toLowerCase()) {
      case '.png':
        return 'image/png';
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.gif':
        return 'image/gif';
      case '.webp':
        return 'image/webp';
      case '.bmp':
        return 'image/bmp';
      case '.heic':
        return 'image/heic';
      default:
        return 'image/png';
    }
  }

  Future<bool> _supportsAgentImageInput() async {
    try {
      final sessionController = widget.agentRuntime.sessionController;
      final models = await sessionController.listLlmModels();
      if (models.isEmpty) {
        return false;
      }
      final selection = sessionController.llmSelection;
      final currentModelName = sessionController.currentModelName?.trim();
      if (!selection.isAuto) {
        final selectedId = selection.modelId?.trim();
        if (selectedId != null && selectedId.isNotEmpty) {
          for (final model in models) {
            if (model.id == selectedId) {
              return model.isVisionLanguage;
            }
          }
        }
      }
      if (currentModelName == null || currentModelName.isEmpty) {
        return false;
      }
      final normalizedCurrentName = currentModelName.toLowerCase();
      for (final model in models) {
        final alias = model.alias?.trim().toLowerCase();
        if (model.name.trim().toLowerCase() == normalizedCurrentName ||
            (alias != null &&
                alias.isNotEmpty &&
                alias == normalizedCurrentName)) {
          return model.isVisionLanguage;
        }
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<bool> _canAddSelectedImageToAgent(
    List<FsEntry> selectedEntries,
  ) async {
    if (selectedEntries.length != 1) {
      return false;
    }
    final entry = selectedEntries.first;
    if (entry.isDirectory || !_isImagePath(entry.path)) {
      return false;
    }
    return _supportsAgentImageInput();
  }

  Future<void> _quoteEntriesToAgent(List<FsEntry> selectedEntries) async {
    if (selectedEntries.isEmpty) {
      return;
    }
    widget.state.openPanelTab(SidePanelTab.aiChat);
    if (mounted) {
      _update(() {});
    }
    final draft = _buildAgentReferenceDraft(selectedEntries);
    try {
      if (_agentSidebarController.isAttached) {
        await _agentSidebarController.addDraft(draft);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!_agentSidebarController.isAttached) {
            return;
          }
          await _agentSidebarController.addDraft(draft);
        });
      }
    } catch (_) {
      if (mounted) {
        _showSnack(widget.text.openFailed);
      }
    }
  }

  Future<void> _addImageEntryToAgent(List<FsEntry> selectedEntries) async {
    if (!await _canAddSelectedImageToAgent(selectedEntries)) {
      return;
    }
    final entry = selectedEntries.first;
    try {
      final bytes = await File(entry.path).readAsBytes();
      if (bytes.isEmpty) {
        return;
      }
      widget.state.openPanelTab(SidePanelTab.aiChat);
      if (mounted) {
        _update(() {});
      }
      final dataUrl =
          'data:${_mimeTypeForImagePath(entry.path)};base64,${base64Encode(bytes)}';
      if (_agentSidebarController.isAttached) {
        await _agentSidebarController.addDraftImage(dataUrl);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!_agentSidebarController.isAttached) {
            return;
          }
          await _agentSidebarController.addDraftImage(dataUrl);
        });
      }
    } catch (_) {
      if (mounted) {
        _showSnack(widget.text.openFailed);
      }
    }
  }

  PopupMenuItem<String> _menuItem(
    String value,
    String label, {
    String? shortcut,
    Widget? trailing,
    bool enabled = true,
  }) {
    final trailingWidget = trailing ?? const SizedBox.shrink();
    final colors = _colors(context);
    return PopupMenuItem<String>(
      value: value,
      enabled: enabled,
      height: _menuItemHeight,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: enabled ? colors.normalText : colors.subtleText,
                fontSize: 12,
                fontWeight: FontWeight.w400,
                height: 1.1,
              ),
            ),
          ),
          if (shortcut != null) ...[
            const SizedBox(width: 12),
            Text(
              shortcut,
              style: TextStyle(
                color: colors.subtleText,
                fontSize: 11,
                fontWeight: FontWeight.w400,
                height: 1.1,
              ),
            ),
          ],
          if (trailing != null) const SizedBox(width: 8),
          trailingWidget,
        ],
      ),
    );
  }

  Future<void> _navigateByAddress() async {
    final ok = await widget.state.openFolderInCurrentTab(
      _addressController.text.trim(),
    );
    if (!ok) {
      _showSnack(widget.text.invalidPath);
    }
  }

  Future<void> _openFolderInNewTab(String path) async {
    final ok = await widget.state.openFolderInNewTab(path);
    if (!ok) {
      _showSnack(widget.text.invalidPath);
      return;
    }
    if (!mounted) {
      return;
    }
  }

  Future<void> _showEntryContextMenu(
    TapDownDetails details,
    FsEntry entry,
  ) async {
    _entryContextMenuOpening = true;
    if (Platform.isMacOS && !entry.isDirectory) {
      unawaited(FileOpenService.listOpenWithApps(entry.path));
    }
    final t = widget.text;
    final selectedPaths = _selectedEntryPaths.contains(entry.path)
        ? _selectedEntryPaths.toList()
        : <String>[entry.path];
    final isMultiSelection = selectedPaths.length > 1;
    final selectedEntries = _selectedEntriesForContext(entry);
    final canQuoteToAgent = selectedEntries.isNotEmpty;

    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        details.globalPosition.dx,
        details.globalPosition.dy,
        details.globalPosition.dx,
        details.globalPosition.dy,
      ),
      items: [
        if (!isMultiSelection && entry.isDirectory)
          _menuItem(
            'newTab',
            t.openInNewTab,
            shortcut: _platformShortcut('Shift+Enter'),
          ),
        if (!isMultiSelection && entry.isDirectory)
          _buildOpenInFileManagerMenuItem(label: t.openInFileManager),
        if (!isMultiSelection && !entry.isDirectory)
          _menuItem('open', t.open, shortcut: _platformShortcut('Enter')),
        if (!isMultiSelection && !entry.isDirectory)
          _buildOpenWithMenuItem(path: entry.path, label: t.openWith),
        if (selectedEntries.isNotEmpty &&
            (isMultiSelection || !entry.isDirectory))
          _buildOpenInFileManagerMenuItem(label: t.openInFileManager),
        if (!isMultiSelection) const PopupMenuDivider(height: 8),
        if (!isMultiSelection)
          _menuItem('preview', t.preview, shortcut: 'Space'),
        if (!isMultiSelection) const PopupMenuDivider(height: 8),
        if (!isMultiSelection && entry.isDirectory)
          _menuItem('favorite', t.addFavorite),
        if (!isMultiSelection && entry.isDirectory)
          const PopupMenuDivider(height: 8),
        if (!isMultiSelection) _menuItem('rename', t.rename, shortcut: 'F2'),
        _menuItem('copy', t.copy, shortcut: _platformShortcut('C')),
        _menuItem('cut', t.cut, shortcut: _platformShortcut('X')),
        _menuItem(
          'delete',
          widget.deleteMenuLabel,
          shortcut: _deleteShortcutLabel(),
        ),
        if (canQuoteToAgent) const PopupMenuDivider(height: 8),
        if (canQuoteToAgent)
          _buildAgentMenuItem(
            label: widget.text.agentActionMenu,
            selectedEntries: selectedEntries,
          ),
        if (!isMultiSelection) const PopupMenuDivider(height: 8),
        if (!isMultiSelection) _menuItem('property', t.property),
      ],
    );
    _entryContextMenuOpening = false;

    if (action == null) {
      return;
    }

    switch (action) {
      case 'newTab':
        await _openFolderInNewTab(entry.path);
        break;
      case 'open':
        await _openEntry(entry.path);
        break;
      case 'openInFileManager':
        if (isMultiSelection) {
          await _openSelectedEntriesInFileManager(selectedEntries);
        } else {
          await _openEntryInFileManager(entry);
        }
        break;
      case 'preview':
        _openPreviewForSelection();
        break;
      case 'openWith':
        _cancelAppSubmenuOpen();
        await _showOpenWithSubmenu(
          anchorOrigin: details.globalPosition,
          anchorWidth: 0,
          path: entry.path,
          requestId: _openWithSubmenuRequestId,
        );
        break;
      case '_openWithDisabled':
      case '_dismissPrimaryAfterSubmenuOutsideTap':
        break;
      case 'rename':
        await _renameEntry(entry);
        break;
      case 'favorite':
        _addFavoriteFolder(entry.path);
        break;
      case 'copy':
        widget.state.setClipboard(selectedPaths, ClipboardAction.copy);
        break;
      case 'cut':
        widget.state.setClipboard(selectedPaths, ClipboardAction.cut);
        break;
      case 'delete':
        await _performDelete(
          paths: selectedPaths,
          permanent: false,
          sampleName: entry.name,
        );
        break;
      case 'property':
        widget.state.openProperty(entry.path);
        break;
      default:
        break;
    }
  }

  Future<void> _showBlankContextMenu(TapDownDetails details) async {
    await Future<void>.delayed(Duration.zero);
    if (!mounted || _entryContextMenuOpening) {
      return;
    }

    _entryContextMenuOpening = true;
    final t = widget.text;
    final canPaste = widget.state.hasPasteableClipboard;
    final canUndo = widget.state.canUndoLastOperation;
    final canOpenInTerminal = widget.state.isFolderTab;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        details.globalPosition.dx,
        details.globalPosition.dy,
        details.globalPosition.dx,
        details.globalPosition.dy,
      ),
      items: [
        _menuItem('newFolder', t.newFolder),
        const PopupMenuDivider(height: 8),
        _menuItem(
          'paste',
          t.paste,
          shortcut: _platformShortcut('V'),
          enabled: canPaste,
        ),
        _menuItem(
          'undo',
          t.undo,
          shortcut: _platformShortcut('Z'),
          enabled: canUndo,
        ),
        if (canOpenInTerminal) const PopupMenuDivider(height: 8),
        if (canOpenInTerminal)
          _buildOpenInFileManagerMenuItem(label: t.openInFileManager),
        if (canOpenInTerminal) const PopupMenuDivider(height: 8),
        if (canOpenInTerminal)
          _buildOpenInTerminalMenuItem(label: t.openInTerminal),
        const PopupMenuDivider(height: 8),
        _menuItem('property', t.property),
      ],
    );
    _entryContextMenuOpening = false;

    if (action == 'newFolder') {
      await _createFolder();
    } else if (action == 'paste') {
      await _pasteIntoCurrentDirectory();
    } else if (action == 'undo') {
      await _undoLastOperation();
    } else if (action == 'openInFileManager') {
      await _openCurrentFolderInFileManager();
    } else if (action == 'openInTerminal') {
      await _openEmbeddedTerminal(
        workingDirectory: widget.state.activeTab.currentPath,
      );
    } else if (action == '_openWithDisabled' ||
        action == '_dismissPrimaryAfterSubmenuOutsideTap') {
      return;
    } else if (action == 'property') {
      widget.state.openProperty(
        widget.state.isFolderTab ? widget.state.activeTab.currentPath : null,
      );
    }
  }

  Future<void> _renameEntry(FsEntry entry) async {
    _startInlineRename(entry);
  }

  Future<void> _performDelete({
    required List<String> paths,
    required bool permanent,
    required String sampleName,
  }) async {
    if (paths.isEmpty || !mounted) {
      return;
    }
    final targetCount = paths.toSet().length;
    if (!permanent) {
      try {
        await widget.state.deletePaths(paths);
      } catch (_) {
        _showSnack(widget.text.deleteFailed);
      }
      return;
    }

    final confirmed = await _showDeleteConfirmDialog(
      permanent: permanent,
      targetCount: targetCount,
      sampleName: sampleName,
      secondStep: false,
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final warningConfirmed = await _showDeleteConfirmDialog(
      permanent: permanent,
      targetCount: targetCount,
      sampleName: sampleName,
      secondStep: true,
    );
    if (warningConfirmed != true || !mounted) {
      return;
    }

    try {
      if (permanent) {
        await widget.state.permanentlyDeletePaths(paths);
      } else {
        await widget.state.deletePaths(paths);
      }
    } catch (_) {
      _showSnack(
        permanent
            ? widget.text.deletePermanentFailed
            : widget.text.deleteFailed,
      );
    }
  }

  Future<bool?> _showDeleteConfirmDialog({
    required bool permanent,
    required int targetCount,
    required String sampleName,
    required bool secondStep,
  }) {
    final t = widget.text;
    final title = permanent
        ? (secondStep ? t.permanentDeleteWarningTitle : t.permanentDeleteTitle)
        : (secondStep ? t.moveToTrashWarningTitle : t.moveToTrashTitle);
    final content = secondStep
        ? (permanent
              ? t.permanentDeleteWarningMessage(targetCount: targetCount)
              : t.moveToTrashWarningMessage(targetCount: targetCount))
        : t.deleteConfirmMessage(
            targetCount: targetCount,
            sampleName: sampleName,
          );
    final confirmLabel = permanent
        ? t.permanentDeleteAction
        : t.moveToTrashAction;
    final actionColor = Theme.of(context).colorScheme.error;

    return showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: Text(content),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(t.cancel),
            ),
            FilledButton(
              style: secondStep
                  ? FilledButton.styleFrom(backgroundColor: actionColor)
                  : null,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
  }

  Future<void> _createFolder() async {
    final input = TextEditingController();
    final folderName = await showDialog<String>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final canConfirm = input.text.trim().isNotEmpty;
            return AlertDialog(
              title: Text(widget.text.newFolder),
              content: TextField(
                controller: input,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: widget.text.createFolderHint,
                ),
                onChanged: (_) => setDialogState(() {}),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(widget.text.cancel),
                ),
                FilledButton(
                  onPressed: canConfirm
                      ? () => Navigator.of(context).pop(input.text.trim())
                      : null,
                  child: Text(widget.text.confirm),
                ),
              ],
            );
          },
        );
      },
    );
    input.dispose();

    if (folderName == null || folderName.isEmpty) {
      return;
    }
    await widget.state.createFolderInCurrentPath(folderName);
  }

  String _formatDate(DateTime dt) {
    final yyyy = dt.year.toString().padLeft(4, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$yyyy-$mm-$dd $hh:$mi';
  }

  String _formatSize(int size) {
    const units = <String>['B', 'KB', 'MB', 'GB', 'TB'];
    var value = size.toDouble();
    var unitIndex = 0;
    while (value >= 1024 && unitIndex < units.length - 1) {
      value /= 1024;
      unitIndex += 1;
    }
    if (unitIndex == 0) {
      return '${value.toInt()} ${units[unitIndex]}';
    }
    return '${value.toStringAsFixed(1)} ${units[unitIndex]}';
  }

  List<FsEntry> _sortedEntriesForList(List<FsEntry> source) {
    final sortColumn = widget.state.activeTab.listSortColumn;
    final sortAscending = widget.state.activeTab.listSortAscending;
    final cached = _sortedEntriesCache;
    if (cached != null &&
        identical(_sortedEntriesSourceRef, source) &&
        _sortedEntriesSortColumn == sortColumn &&
        _sortedEntriesSortAscending == sortAscending) {
      return cached;
    }

    final entries = List<FsEntry>.from(source);

    int compareValue(FsEntry a, FsEntry b) {
      switch (sortColumn) {
        case FolderListSortColumn.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case FolderListSortColumn.createdTime:
          return a.createdAt.compareTo(b.createdAt);
        case FolderListSortColumn.updatedTime:
          return a.updatedAt.compareTo(b.updatedAt);
        case FolderListSortColumn.size:
          final aSize = a.isDirectory ? -1 : a.size;
          final bSize = b.isDirectory ? -1 : b.size;
          return aSize.compareTo(bSize);
      }
    }

    entries.sort((a, b) {
      final primary = compareValue(a, b);
      if (primary != 0) {
        return sortAscending ? primary : -primary;
      }
      final fallback = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return sortAscending ? fallback : -fallback;
    });

    _sortedEntriesSourceRef = source;
    _sortedEntriesSortColumn = sortColumn;
    _sortedEntriesSortAscending = sortAscending;
    _sortedEntriesCache = entries;
    return entries;
  }

  void _changeSort(FolderListSortColumn column) {
    final currentColumn = widget.state.activeTab.listSortColumn;
    final currentAscending = widget.state.activeTab.listSortAscending;
    final nextAscending = currentColumn == column ? !currentAscending : true;
    _update(() {
      _sortedEntriesCache = null;
      _sortedEntriesSourceRef = null;
      _sortedEntriesSortColumn = null;
      _sortedEntriesSortAscending = null;
    });
    widget.state.setListSort(column: column, ascending: nextAscending);
  }

  void _resizeListColumns({
    required int leftColumnIndex,
    required double deltaDx,
    required double columnsTotalWidth,
  }) {
    if (leftColumnIndex < 0 || leftColumnIndex > 2 || columnsTotalWidth <= 0) {
      return;
    }
    final pairTotal =
        _listColumnRatios[leftColumnIndex] +
        _listColumnRatios[leftColumnIndex + 1];
    final deltaRatio = deltaDx / columnsTotalWidth;
    final minLeftRatio =
        _listMinColumnWidths[leftColumnIndex] / columnsTotalWidth;
    final minRightRatio =
        _listMinColumnWidths[leftColumnIndex + 1] / columnsTotalWidth;
    final newLeft = (_listColumnRatios[leftColumnIndex] + deltaRatio)
        .clamp(minLeftRatio, pairTotal - minRightRatio)
        .toDouble();
    final nextRatios = List<double>.from(_listColumnRatios);
    nextRatios[leftColumnIndex] = newLeft;
    nextRatios[leftColumnIndex + 1] = pairTotal - newLeft;
    _update(() {
      _listColumnRatios = nextRatios;
    });
  }

  void _startInlineRename(FsEntry entry) {
    final name = entry.name;
    var selectEnd = name.length;
    if (!entry.isDirectory) {
      final dotIndex = name.lastIndexOf('.');
      if (dotIndex > 0) {
        selectEnd = dotIndex;
      }
    }

    widget.state.setDirectoryWatchPaused(true);
    _update(() {
      _renamingEntryPath = entry.path;
      _inlineRenameHasFocused = false;
      _renameController.text = name;
      _renameController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: selectEnd,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _renamingEntryPath != entry.path) {
        return;
      }
      _renameFocusNode.requestFocus();
    });
  }

  Future<void> _commitInlineRename({bool cancel = false}) async {
    final targetPath = _renamingEntryPath;
    if (targetPath == null) {
      widget.state.setDirectoryWatchPaused(false);
      return;
    }
    final entry = _findEntryByPath(targetPath);
    final nextName = _renameController.text.trim();
    final oldName = entry?.name ?? '';

    _update(() {
      _renamingEntryPath = null;
      _inlineRenameHasFocused = false;
      _renameController.clear();
    });

    if (cancel || entry == null || nextName.isEmpty || nextName == oldName) {
      widget.state.setDirectoryWatchPaused(false);
      return;
    }

    try {
      await widget.state.renameEntry(entry, nextName);
    } catch (_) {
      widget.state.setDirectoryWatchPaused(false);
      if (mounted) {
        _showSnack(widget.text.operationDone);
      }
      return;
    }
    widget.state.setDirectoryWatchPaused(false);

    final newPath =
        '${File(entry.path).parent.path}${Platform.pathSeparator}$nextName';
    _update(() {
      _selectedEntryPaths
        ..clear()
        ..add(newPath);
      _selectionAnchorPath = newPath;
      _previewTargetPath = newPath;
    });
  }

  Widget _buildInlineRenameField({required TextStyle style}) {
    final fontSize = style.fontSize ?? 14;
    final fieldStyle = style.copyWith(height: 1.0);
    return SizedBox(
      height: 30,
      child: TextField(
        controller: _renameController,
        focusNode: _renameFocusNode,
        maxLines: 1,
        style: fieldStyle,
        strutStyle: StrutStyle(
          fontSize: fontSize,
          height: 1.0,
          forceStrutHeight: true,
        ),
        cursorHeight: fontSize,
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          isDense: true,
          isCollapsed: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 0,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
        ),
        onSubmitted: (_) => unawaited(_commitInlineRename()),
        onEditingComplete: () => unawaited(_commitInlineRename()),
      ),
    );
  }

  bool _focusTreeContainsEditableText(FocusNode? node) {
    FocusNode? current = node;
    while (current != null) {
      if (current.context?.widget is EditableText) {
        return true;
      }
      current = current.parent;
    }
    return false;
  }

  bool _isEditingText() {
    if (_renameFocusNode.hasFocus || _renameFocusNode.hasPrimaryFocus) {
      return true;
    }
    return _focusTreeContainsEditableText(FocusManager.instance.primaryFocus);
  }

  List<FsEntry> _orderedEntriesForKeyboard(List<FsEntry> entries) {
    final state = widget.state;
    if (state.activeTab.viewMode == FolderViewMode.list) {
      return _sortedEntriesForList(entries);
    }
    return entries;
  }

  void _moveSelectionByArrow({
    required List<FsEntry> entries,
    required int delta,
  }) {
    if (entries.isEmpty) {
      return;
    }

    int? nextIndex;
    _update(() {
      final anchor = _selectionAnchorPath;
      final currentPath = anchor != null && _selectedEntryPaths.contains(anchor)
          ? anchor
          : _singleSelectedPath();
      final currentIndex = currentPath == null
          ? -1
          : entries.indexWhere((entry) => entry.path == currentPath);
      nextIndex = currentIndex == -1
          ? (delta > 0 ? 0 : entries.length - 1)
          : (currentIndex + delta).clamp(0, entries.length - 1);
      final nextPath = entries[nextIndex!].path;
      _selectedEntryPaths
        ..clear()
        ..add(nextPath);
      _selectionAnchorPath = nextPath;
      _previewTargetPath = nextPath;
    });
    if (nextIndex != null) {
      _ensureSelectionVisible(index: nextIndex!);
    }
  }

  void _ensureSelectionVisible({required int index}) {
    final viewMode = widget.state.activeTab.viewMode;
    if (viewMode == FolderViewMode.list) {
      _ensureListSelectionVisible(index: index);
      return;
    }
    _ensureGridSelectionVisible(index: index);
  }

  void _ensureListSelectionVisible({required int index}) {
    if (!_listScrollController.hasClients) {
      return;
    }
    const rowExtent = 35.0; // 34 row + 1 separator
    final itemTop = index * rowExtent;
    final itemBottom = itemTop + rowExtent;
    final position = _listScrollController.position;
    var targetOffset = position.pixels;

    if (itemBottom > position.pixels + position.viewportDimension) {
      targetOffset = itemBottom - position.viewportDimension;
    } else if (itemTop < position.pixels) {
      targetOffset = itemTop;
    } else {
      return;
    }

    targetOffset = targetOffset.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((targetOffset - position.pixels).abs() < 0.5) {
      return;
    }
    unawaited(
      _listScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
      ),
    );
  }

  void _ensureGridSelectionVisible({required int index}) {
    if (!_gridScrollController.hasClients || _gridViewportWidth <= 0) {
      return;
    }

    const crossAxisCount = 5;
    const crossAxisSpacing = 10.0;
    const mainAxisSpacing = 10.0;
    const padding = 12.0;
    const aspectRatio = 1.35;

    final contentWidth =
        _gridViewportWidth -
        (padding * 2) -
        (crossAxisSpacing * (crossAxisCount - 1));
    if (contentWidth <= 0) {
      return;
    }
    final tileWidth = contentWidth / crossAxisCount;
    final tileHeight = tileWidth / aspectRatio;
    final row = index ~/ crossAxisCount;
    final itemTop = padding + (row * (tileHeight + mainAxisSpacing));
    final itemBottom = itemTop + tileHeight;

    final position = _gridScrollController.position;
    var targetOffset = position.pixels;
    if (itemBottom > position.pixels + position.viewportDimension) {
      targetOffset = itemBottom - position.viewportDimension;
    } else if (itemTop < position.pixels) {
      targetOffset = itemTop;
    } else {
      return;
    }

    targetOffset = targetOffset.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((targetOffset - position.pixels).abs() < 0.5) {
      return;
    }
    unawaited(
      _gridScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
      ),
    );
  }

  void _togglePreviewBySpace() {
    final state = widget.state;
    if (state.isRightPanelOpen &&
        state.activeRightTab == SidePanelTab.preview) {
      state.closeRightPanel();
      _disposePreviewMediaController();
      return;
    }

    final selectedPath = _singleSelectedPath();
    if (selectedPath == null) {
      return;
    }

    _update(() {
      _previewTargetPath = selectedPath;
    });
    state.openPanelTab(SidePanelTab.preview);
  }

  void _openPreviewForSelection() {
    final selectedPath = _singleSelectedPath();
    if (selectedPath == null) {
      return;
    }
    _update(() {
      _previewTargetPath = selectedPath;
    });
    widget.state.openPanelTab(SidePanelTab.preview);
  }

  KeyEventResult _handleKeyboardEvent(KeyEvent event, List<FsEntry> entries) {
    final state = widget.state;
    final isKeyDown = event is KeyDownEvent;
    final isKeyRepeat = event is KeyRepeatEvent;
    if ((!isKeyDown && !isKeyRepeat) || !state.isFolderTab) {
      return KeyEventResult.ignored;
    }

    final allowSingleActionOnly = isKeyDown;

    final isRenameShortcut = _isRenameShortcut(event);

    if (_renamingEntryPath != null && isRenameShortcut) {
      return KeyEventResult.handled;
    }
    if (_renamingEntryPath != null &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      unawaited(_commitInlineRename(cancel: true));
      return KeyEventResult.handled;
    }
    if (_isEditingText()) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.space && allowSingleActionOnly) {
      _togglePreviewBySpace();
      return KeyEventResult.handled;
    }

    final isCommandModifierPressed = Platform.isMacOS
        ? HardwareKeyboard.instance.isMetaPressed
        : HardwareKeyboard.instance.isControlPressed;

    if (allowSingleActionOnly && isCommandModifierPressed) {
      if (event.logicalKey == LogicalKeyboardKey.keyZ) {
        unawaited(_undoLastOperation());
        return KeyEventResult.handled;
      }
      final selectedPaths = _selectedEntryPaths.toList();
      if (event.logicalKey == LogicalKeyboardKey.keyC) {
        if (selectedPaths.isNotEmpty) {
          widget.state.setClipboard(selectedPaths, ClipboardAction.copy);
        }
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyX) {
        if (selectedPaths.isNotEmpty) {
          widget.state.setClipboard(selectedPaths, ClipboardAction.cut);
        }
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyV) {
        unawaited(_pasteIntoCurrentDirectory());
        return KeyEventResult.handled;
      }
    }

    if (event.logicalKey == LogicalKeyboardKey.delete &&
        allowSingleActionOnly) {
      final selectedPaths = _selectedEntryPaths.toList();
      if (selectedPaths.isEmpty) {
        return KeyEventResult.handled;
      }
      final firstSelectedPath = selectedPaths.first;
      final sampleName =
          _findEntryByPath(firstSelectedPath)?.name ??
          widget.state.folderName(firstSelectedPath);
      final permanent = HardwareKeyboard.instance.isShiftPressed;
      unawaited(
        _performDelete(
          paths: selectedPaths,
          permanent: permanent,
          sampleName: sampleName,
        ),
      );
      return KeyEventResult.handled;
    }

    if (isRenameShortcut && allowSingleActionOnly) {
      final entry = _singleSelectedEntry(entries);
      if (entry != null) {
        _startInlineRename(entry);
      }
      return KeyEventResult.handled;
    }

    if ((event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter) &&
        allowSingleActionOnly) {
      final entry = _singleSelectedEntry(entries);
      if (entry == null) {
        return KeyEventResult.handled;
      }
      final shiftPressed = HardwareKeyboard.instance.isShiftPressed;
      if (entry.isDirectory) {
        if (shiftPressed) {
          unawaited(_openFolderInNewTab(entry.path));
        } else {
          unawaited(widget.state.openFolderInCurrentTab(entry.path));
        }
      } else {
        unawaited(_openEntry(entry.path));
      }
      return KeyEventResult.handled;
    }

    final isGridView = state.activeTab.viewMode == FolderViewMode.grid;
    final logicalKey = event.logicalKey;
    final delta = switch (logicalKey) {
      LogicalKeyboardKey.arrowDown => isGridView ? 5 : 1,
      LogicalKeyboardKey.arrowUp => isGridView ? -5 : -1,
      LogicalKeyboardKey.arrowLeft when isGridView => -1,
      LogicalKeyboardKey.arrowRight when isGridView => 1,
      _ => null,
    };
    if (delta != null) {
      final orderedEntries = _orderedEntriesForKeyboard(entries);
      _moveSelectionByArrow(entries: orderedEntries, delta: delta);
      return KeyEventResult.handled;
    }

    if (allowSingleActionOnly && _handleTypeAheadSelection(event, entries)) {
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  bool _handleTypeAheadSelection(KeyEvent event, List<FsEntry> entries) {
    final char = event.character;
    if (char == null || char.isEmpty) {
      return false;
    }
    if (HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return false;
    }
    if (char.trim().isEmpty) {
      return false;
    }

    final orderedEntries = _orderedEntriesForKeyboard(entries);
    if (orderedEntries.isEmpty) {
      _clearTypeAheadBuffer();
      return false;
    }

    _typeAheadBuffer += char.toLowerCase();
    _typeAheadClearTimer?.cancel();
    _typeAheadClearTimer = Timer(const Duration(seconds: 1), () {
      _typeAheadBuffer = '';
      _typeAheadClearTimer = null;
    });

    final targetIndex = orderedEntries.indexWhere(
      (entry) => entry.name.toLowerCase().startsWith(_typeAheadBuffer),
    );
    if (targetIndex == -1) {
      return true;
    }

    final targetPath = orderedEntries[targetIndex].path;
    _update(() {
      _selectedEntryPaths
        ..clear()
        ..add(targetPath);
      _selectionAnchorPath = targetPath;
      _previewTargetPath = targetPath;
    });
    _ensureSelectionVisible(index: targetIndex);
    return true;
  }

  bool _isRenameShortcut(KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.f2) {
      return true;
    }

    final isFnPressed = HardwareKeyboard.instance.logicalKeysPressed.contains(
      LogicalKeyboardKey.fn,
    );
    return isFnPressed && event.physicalKey == PhysicalKeyboardKey.f2;
  }
}

class _OpenWithSubmenuState {
  const _OpenWithSubmenuState({
    this.defaultApp,
    this.others = const <_OpenWithAppRow>[],
    this.isLoadingOthers = false,
    this.isEmpty = false,
    this.hasResolvedAnyResult = false,
  });

  final _OpenWithAppRow? defaultApp;
  final List<_OpenWithAppRow> others;
  final bool isLoadingOthers;
  final bool isEmpty;
  final bool hasResolvedAnyResult;

  factory _OpenWithSubmenuState.loading() =>
      const _OpenWithSubmenuState(isLoadingOthers: true);

  factory _OpenWithSubmenuState.empty() =>
      const _OpenWithSubmenuState(isEmpty: true);

  _OpenWithSubmenuState copyWith({
    _OpenWithAppRow? defaultApp,
    List<_OpenWithAppRow>? others,
    bool? isLoadingOthers,
    bool? isEmpty,
    bool? hasResolvedAnyResult,
  }) {
    return _OpenWithSubmenuState(
      defaultApp: defaultApp ?? this.defaultApp,
      others: others ?? this.others,
      isLoadingOthers: isLoadingOthers ?? this.isLoadingOthers,
      isEmpty: isEmpty ?? this.isEmpty,
      hasResolvedAnyResult: hasResolvedAnyResult ?? this.hasResolvedAnyResult,
    );
  }
}

class _OpenWithAppRow {
  const _OpenWithAppRow({
    required this.path,
    required this.isDefault,
    this.app,
  });

  final String path;
  final bool isDefault;
  final OpenWithApp? app;

  factory _OpenWithAppRow.loading(String path, {bool isDefault = false}) =>
      _OpenWithAppRow(path: path, isDefault: isDefault);

  factory _OpenWithAppRow.loaded(OpenWithApp app) =>
      _OpenWithAppRow(path: app.path, isDefault: app.isDefault, app: app);

  String displayLabel(String fallback) {
    final currentApp = app;
    if (currentApp == null) {
      final name = p.basenameWithoutExtension(path).trim();
      return name.isEmpty ? fallback : name;
    }
    final version = currentApp.version;
    if (version != null && version.isNotEmpty) {
      return '${currentApp.name} $version';
    }
    return currentApp.name;
  }
}

class _OpenWithAppIcon extends StatefulWidget {
  const _OpenWithAppIcon({required this.appPath});

  final String appPath;

  @override
  State<_OpenWithAppIcon> createState() => _OpenWithAppIconState();
}

class _OpenWithAppIconState extends State<_OpenWithAppIcon> {
  late Future<Uint8List?> _iconFuture;

  @override
  void initState() {
    super.initState();
    _iconFuture = FileIconService.iconBytesForPath(widget.appPath, size: 16);
  }

  @override
  void didUpdateWidget(covariant _OpenWithAppIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appPath != widget.appPath) {
      _iconFuture = FileIconService.iconBytesForPath(widget.appPath, size: 16);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return FutureBuilder<Uint8List?>(
      future: _iconFuture,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            width: 16,
            height: 16,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.low,
          );
        }

        return Icon(
          CupertinoIcons.app_fill,
          size: 16,
          color: colorScheme.onSurface.withAlpha(150),
        );
      },
    );
  }
}

class _HoverMenuItem extends StatefulWidget {
  const _HoverMenuItem({
    required this.child,
    required this.onTap,
    required this.hoverColor,
    required this.height,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color hoverColor;
  final double height;
  final bool enabled;

  @override
  State<_HoverMenuItem> createState() => _HoverMenuItemState();
}

class _HoverMenuItemState extends State<_HoverMenuItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) {
        if (!widget.enabled) {
          return;
        }
        setState(() => _hovered = true);
      },
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.centerLeft,
          color: _hovered && widget.enabled
              ? widget.hoverColor
              : Colors.transparent,
          child: widget.child,
        ),
      ),
    );
  }
}
