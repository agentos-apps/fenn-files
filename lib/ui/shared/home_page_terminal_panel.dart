part of 'home_page.dart';

extension _HomePageTerminalPanel on _SharedHomePageState {
  static const double _terminalTabWidth = 190;
  static const double _terminalTabGap = 6;
  static const double _terminalToolbarButtonWidth = 30;
  static const double _terminalAutoScrollZone = 18;
  static const Duration _terminalAutoScrollInterval = Duration(
    milliseconds: 32,
  );

  String _terminalBasename(String path) {
    final normalized = path.replaceAll('\\', '/');
    final parts = normalized
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return path;
    }
    return parts.last;
  }

  String _terminalLabelForPath(String path) {
    final name = _terminalBasename(path);
    return name.isEmpty ? widget.text.terminal : name;
  }

  String _terminalWorkingDirectoryForNewTab() {
    final state = widget.state;
    if (state.isFolderTab) {
      return state.activeTab.currentPath;
    }
    if (Directory(_defaultFolderPath).existsSync()) {
      return _defaultFolderPath;
    }
    return state.userHomePath;
  }

  Future<bool> _handlePtyInput(String input) async {
    if (_isTerminalPanelOpen &&
        _terminalSessions.isNotEmpty &&
        _activeTerminalTabIndex >= 0 &&
        _activeTerminalTabIndex < _terminalSessions.length) {
      _terminalSessions[_activeTerminalTabIndex].writeInput(input);
      return true;
    }

    await _openEmbeddedTerminal(initialCommand: input);
    return _isTerminalPanelOpen && _terminalSessions.isNotEmpty;
  }

  Future<void> _openEmbeddedTerminal({
    String? workingDirectory,
    String? initialCommand,
  }) async {
    final directoryPath =
        workingDirectory ?? _terminalWorkingDirectoryForNewTab();
    if (!Directory(directoryPath).existsSync()) {
      _showSnack(widget.text.openInTerminalFailed);
      return;
    }

    final session = _EmbeddedTerminalSession(
      id: 'terminal-${DateTime.now().microsecondsSinceEpoch}',
      workingDirectory: directoryPath,
      title: _terminalLabelForPath(directoryPath),
      initialCommand: initialCommand,
      exitMessageBuilder: (code) =>
          widget.text.terminalExitedTemplate.replaceAll('{code}', '$code'),
      errorMessageBuilder: (message) => widget.text.terminalLaunchFailedTemplate
          .replaceAll('{message}', message),
    );

    await session.start();
    if (!mounted) {
      session.dispose();
      return;
    }

    _update(() {
      _terminalSessions.add(session);
      _activeTerminalTabIndex = _terminalSessions.length - 1;
      _isTerminalPanelOpen = true;
    });
  }

  void _selectTerminalTab(int index) {
    if (index < 0 || index >= _terminalSessions.length) {
      return;
    }
    _update(() {
      _activeTerminalTabIndex = index;
      _isTerminalPanelOpen = true;
    });
  }

  void _disposeTerminalSessions() {
    for (final session in _terminalSessions) {
      session.dispose();
    }
    _terminalSessions.clear();
  }

  Future<void> _collapseTerminalPanel() async {
    if (_terminalSessions.isEmpty) {
      _update(() {
        _isTerminalPanelOpen = false;
      });
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(widget.text.terminalCloseAllConfirmTitle),
          content: Text(widget.text.terminalCloseAllConfirmMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(widget.text.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(widget.text.confirm),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }

    _update(() {
      _disposeTerminalSessions();
      _activeTerminalTabIndex = 0;
      _isTerminalPanelOpen = false;
    });
  }

  Future<void> _closeTerminalTab(int index) async {
    if (index < 0 || index >= _terminalSessions.length) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(widget.text.terminalCloseTabConfirmTitle),
          content: Text(widget.text.terminalCloseTabConfirmMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(widget.text.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(widget.text.confirm),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }

    final session = _terminalSessions[index];
    _update(() {
      session.dispose();
      _terminalSessions.removeAt(index);
      if (_terminalSessions.isEmpty) {
        _activeTerminalTabIndex = 0;
        _isTerminalPanelOpen = false;
        return;
      }
      if (_activeTerminalTabIndex >= _terminalSessions.length) {
        _activeTerminalTabIndex = _terminalSessions.length - 1;
      } else if (_activeTerminalTabIndex > index) {
        _activeTerminalTabIndex -= 1;
      }
    });
  }

  Widget _buildTerminalPanelTab({
    required _EmbeddedTerminalSession session,
    required int index,
    required BlueBizColors colors,
  }) {
    final selected = index == _activeTerminalTabIndex;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _selectTerminalTab(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        height: 30,
        width: _terminalTabWidth,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? colors.surface : colors.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
          border: Border.all(color: colors.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.terminal,
              size: 14,
              color: selected ? colors.highlightText : colors.subtleText,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                session.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? colors.highlightText : colors.normalText,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Tooltip(
              message: widget.text.terminalCloseTab,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  unawaited(_closeTerminalTab(index));
                },
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: Icon(
                    CupertinoIcons.xmark,
                    size: 11,
                    color: selected ? colors.normalText : colors.subtleText,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTerminalToolbarButton({
    required IconData icon,
    required String tooltip,
    required BlueBizColors colors,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 30,
          height: 30,
          child: Center(child: Icon(icon, size: 16, color: colors.normalText)),
        ),
      ),
    );
  }

  TerminalTheme _terminalTheme(BlueBizColors colors) {
    return TerminalTheme(
      cursor: colors.highlightText,
      selection: colors.hover.withAlpha(90),
      foreground: colors.highlightText,
      background: colors.surface,
      black: const Color(0xFF1F2937),
      red: const Color(0xFFDC2626),
      green: const Color(0xFF16A34A),
      yellow: const Color(0xFFD97706),
      blue: const Color(0xFF2563EB),
      magenta: const Color(0xFFC026D3),
      cyan: const Color(0xFF0891B2),
      white: const Color(0xFFF3F4F6),
      brightBlack: const Color(0xFF6B7280),
      brightRed: const Color(0xFFEF4444),
      brightGreen: const Color(0xFF22C55E),
      brightYellow: const Color(0xFFF59E0B),
      brightBlue: const Color(0xFF60A5FA),
      brightMagenta: const Color(0xFFE879F9),
      brightCyan: const Color(0xFF22D3EE),
      brightWhite: const Color(0xFFFFFFFF),
      searchHitBackground: colors.accent.withAlpha(30),
      searchHitBackgroundCurrent: colors.accent.withAlpha(70),
      searchHitForeground: colors.highlightText,
    );
  }

  void _handleTerminalTapUp(
    _EmbeddedTerminalSession session,
    CellOffset offset,
  ) {
    if (HardwareKeyboard.instance.isShiftPressed &&
        session.selectionAnchorOffset != null) {
      _setTerminalSelection(session, session.selectionAnchorOffset!, offset);
      return;
    }
    session.controller.clearSelection();
    session.selectionAnchorOffset = offset;
  }

  void _focusTerminal(_EmbeddedTerminalSession session) {
    final state = session.terminalViewKey.currentState;
    if (state == null) {
      return;
    }
    if (!state.hasInputConnection) {
      state.requestKeyboard();
    }
  }

  void _handleTerminalTapDown(
    _EmbeddedTerminalSession session,
    TapDownDetails details,
  ) {
    _focusTerminal(session);
    if (!HardwareKeyboard.instance.isShiftPressed) {
      session.selectionAnchorOffset = _cellOffsetAt(
        session,
        details.localPosition,
      );
    }
  }

  void _handleTerminalDragStart(
    _EmbeddedTerminalSession session,
    DragStartDetails details,
  ) {
    _focusTerminal(session);
    session.isPointerSelecting = true;
    session.lastPointerLocalPosition = details.localPosition;
    if (!HardwareKeyboard.instance.isShiftPressed) {
      session.selectionAnchorOffset = _cellOffsetAt(
        session,
        details.localPosition,
      );
    }
    _updateTerminalSelectionFromPointer(session, details.localPosition);
    _syncTerminalAutoScroll(session, details.localPosition);
  }

  void _handleTerminalDragUpdate(
    _EmbeddedTerminalSession session,
    DragUpdateDetails details,
  ) {
    if (!session.isPointerSelecting) {
      return;
    }
    session.lastPointerLocalPosition = details.localPosition;
    _updateTerminalSelectionFromPointer(session, details.localPosition);
    _syncTerminalAutoScroll(session, details.localPosition);
  }

  void _handleTerminalDragEnd(_EmbeddedTerminalSession session) {
    session.isPointerSelecting = false;
    _stopTerminalAutoScroll(session);
  }

  void _handleTerminalPointerSignal(
    _EmbeddedTerminalSession session,
    PointerSignalEvent event,
  ) {
    if (!session.isPointerSelecting || event is! PointerScrollEvent) {
      return;
    }
    final controller = session.scrollController;
    if (!controller.hasClients) {
      return;
    }
    final nextOffset = (controller.offset + event.scrollDelta.dy).clamp(
      controller.position.minScrollExtent,
      controller.position.maxScrollExtent,
    );
    controller.jumpTo(nextOffset.toDouble());
    final pointer = session.lastPointerLocalPosition;
    if (pointer != null) {
      _updateTerminalSelectionFromPointer(session, pointer);
    }
  }

  void _syncTerminalAutoScroll(
    _EmbeddedTerminalSession session,
    Offset localPosition,
  ) {
    final viewState = session.terminalViewKey.currentState;
    if (viewState == null) {
      return;
    }
    final height = viewState.renderTerminal.size.height;
    double direction = 0;
    if (localPosition.dy < _terminalAutoScrollZone) {
      direction = -1;
    } else if (localPosition.dy > height - _terminalAutoScrollZone) {
      direction = 1;
    }

    if (direction == 0) {
      _stopTerminalAutoScroll(session);
      return;
    }
    if (session.autoScrollDirection == direction &&
        session.autoScrollTimer != null) {
      return;
    }

    _stopTerminalAutoScroll(session);
    session.autoScrollDirection = direction;
    session.autoScrollTimer = Timer.periodic(_terminalAutoScrollInterval, (_) {
      final state = session.terminalViewKey.currentState;
      final controller = session.scrollController;
      if (state == null || !controller.hasClients) {
        _stopTerminalAutoScroll(session);
        return;
      }
      final lineHeight = state.renderTerminal.lineHeight;
      final nextOffset = (controller.offset + (direction * lineHeight)).clamp(
        controller.position.minScrollExtent,
        controller.position.maxScrollExtent,
      );
      if (nextOffset == controller.offset) {
        return;
      }
      controller.jumpTo(nextOffset.toDouble());
      final pointer = session.lastPointerLocalPosition;
      if (pointer != null) {
        _updateTerminalSelectionFromPointer(session, pointer);
      }
    });
  }

  void _stopTerminalAutoScroll(_EmbeddedTerminalSession session) {
    session.autoScrollTimer?.cancel();
    session.autoScrollTimer = null;
    session.autoScrollDirection = 0;
  }

  CellOffset? _cellOffsetAt(_EmbeddedTerminalSession session, Offset local) {
    final viewState = session.terminalViewKey.currentState;
    if (viewState == null) {
      return null;
    }
    final renderTerminal = viewState.renderTerminal;
    final clamped = Offset(
      local.dx.clamp(0, renderTerminal.size.width - 1),
      local.dy.clamp(0, renderTerminal.size.height - 1),
    );
    return renderTerminal.getCellOffset(clamped);
  }

  void _updateTerminalSelectionFromPointer(
    _EmbeddedTerminalSession session,
    Offset localPosition,
  ) {
    final anchor = session.selectionAnchorOffset;
    final extent = _cellOffsetAt(session, localPosition);
    if (anchor == null || extent == null) {
      return;
    }
    _setTerminalSelection(session, anchor, extent);
  }

  void _setTerminalSelection(
    _EmbeddedTerminalSession session,
    CellOffset from,
    CellOffset to,
  ) {
    final normalizedEnd = CellOffset(to.x >= from.x ? to.x + 1 : to.x, to.y);
    session.controller.setSelection(
      session.terminal.buffer.createAnchorFromOffset(from),
      session.terminal.buffer.createAnchorFromOffset(normalizedEnd),
    );
  }

  Widget _buildTerminalPanel(BlueBizColors colors) {
    final sessionCount = _terminalSessions.length;
    final showPanel = _isTerminalPanelOpen && sessionCount > 0;
    final activeSession = showPanel
        ? _terminalSessions[_activeTerminalTabIndex]
        : null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      height: showPanel ? _terminalPanelHeight : 0,
      child: showPanel
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.divider)),
              ),
              child: Column(
                children: [
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: colors.chromeBottom.withAlpha(220),
                      border: Border(bottom: BorderSide(color: colors.divider)),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final actionAreaWidth =
                            _terminalToolbarButtonWidth +
                            4 +
                            _terminalToolbarButtonWidth;
                        final collapsedActionAreaWidth =
                            _terminalToolbarButtonWidth + 4;
                        final inlineTabsWidth =
                            (sessionCount * _terminalTabWidth) +
                            ((sessionCount - 1).clamp(0, sessionCount) *
                                _terminalTabGap) +
                            8 +
                            _terminalToolbarButtonWidth;
                        final hasOverflow =
                            inlineTabsWidth >
                            constraints.maxWidth - collapsedActionAreaWidth;

                        return Row(
                          children: [
                            Expanded(
                              child: hasOverflow
                                  ? ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemBuilder: (context, index) {
                                        return _buildTerminalPanelTab(
                                          session: _terminalSessions[index],
                                          index: index,
                                          colors: colors,
                                        );
                                      },
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(
                                            width: _terminalTabGap,
                                          ),
                                      itemCount: sessionCount,
                                    )
                                  : Align(
                                      alignment: Alignment.centerLeft,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (
                                            var index = 0;
                                            index < sessionCount;
                                            index += 1
                                          ) ...[
                                            _buildTerminalPanelTab(
                                              session: _terminalSessions[index],
                                              index: index,
                                              colors: colors,
                                            ),
                                            if (index < sessionCount - 1)
                                              const SizedBox(
                                                width: _terminalTabGap,
                                              ),
                                          ],
                                          const SizedBox(width: 8),
                                          _buildTerminalToolbarButton(
                                            icon: Icons.add,
                                            tooltip: widget.text.terminalNewTab,
                                            colors: colors,
                                            onTap: () {
                                              unawaited(
                                                _openEmbeddedTerminal(),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                            SizedBox(
                              width: hasOverflow
                                  ? actionAreaWidth + 4
                                  : collapsedActionAreaWidth,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (hasOverflow) ...[
                                    _buildTerminalToolbarButton(
                                      icon: Icons.add,
                                      tooltip: widget.text.terminalNewTab,
                                      colors: colors,
                                      onTap: () {
                                        unawaited(_openEmbeddedTerminal());
                                      },
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  _buildTerminalToolbarButton(
                                    icon: CupertinoIcons.xmark,
                                    tooltip: widget.text.terminalCloseAll,
                                    colors: colors,
                                    onTap: () {
                                      unawaited(_collapseTerminalPanel());
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _activeTerminalTabIndex,
                      children: [
                        for (final session in _terminalSessions)
                          ColoredBox(
                            color: colors.surface,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: TerminalView(
                                    session.terminal,
                                    key: session.terminalViewKey,
                                    controller: session.controller,
                                    scrollController: session.scrollController,
                                    autofocus: identical(
                                      session,
                                      activeSession,
                                    ),
                                    backgroundOpacity: 0,
                                    theme: _terminalTheme(colors),
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      12,
                                      12,
                                      10,
                                    ),
                                  ),
                                ),
                                Positioned.fill(
                                  child: Listener(
                                    behavior: HitTestBehavior.translucent,
                                    onPointerSignal: (event) {
                                      _handleTerminalPointerSignal(
                                        session,
                                        event,
                                      );
                                    },
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.translucent,
                                      onTapDown: (details) {
                                        _handleTerminalTapDown(
                                          session,
                                          details,
                                        );
                                      },
                                      onTapUp: (details) {
                                        final offset = _cellOffsetAt(
                                          session,
                                          details.localPosition,
                                        );
                                        if (offset != null) {
                                          _handleTerminalTapUp(session, offset);
                                        }
                                      },
                                      onPanStart: (details) {
                                        _handleTerminalDragStart(
                                          session,
                                          details,
                                        );
                                      },
                                      onPanUpdate: (details) {
                                        _handleTerminalDragUpdate(
                                          session,
                                          details,
                                        );
                                      },
                                      onPanEnd: (_) {
                                        _handleTerminalDragEnd(session);
                                      },
                                      onPanCancel: () {
                                        _handleTerminalDragEnd(session);
                                      },
                                      onSecondaryTapDown: (details) {
                                        unawaited(
                                          _showTerminalContextMenu(
                                            details: details,
                                            session: session,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }

  Future<void> _showTerminalContextMenu({
    required TapDownDetails details,
    required _EmbeddedTerminalSession session,
  }) async {
    final selection = session.controller.selection;
    final selectedText = selection == null
        ? null
        : session.terminal.buffer.getText(selection);
    final clipboardData = await Clipboard.getData('text/plain');
    final pasteText = clipboardData?.text;
    final canCopy = selectedText != null && selectedText.isNotEmpty;
    final canPaste = pasteText != null && pasteText.isNotEmpty;

    if (!mounted) {
      return;
    }

    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        details.globalPosition.dx,
        details.globalPosition.dy,
        details.globalPosition.dx,
        details.globalPosition.dy,
      ),
      items: [
        _menuItem('copy', widget.text.copyAction, enabled: canCopy),
        _menuItem('paste', widget.text.pasteAction, enabled: canPaste),
        const PopupMenuDivider(height: 8),
        _menuItem(
          'sendToAgent',
          widget.text.sendToAgentAction,
          enabled: canCopy,
        ),
      ],
    );

    if (action == 'copy' && canCopy) {
      await Clipboard.setData(ClipboardData(text: selectedText));
      session.controller.clearSelection();
      return;
    }

    if (action == 'paste' && canPaste) {
      session.terminal.paste(pasteText);
      return;
    }

    if (action == 'sendToAgent' && canCopy) {
      session.controller.clearSelection();
      await _sendTerminalSelectionToAgent(selectedText);
    }
  }

  Future<void> _sendTerminalSelectionToAgent(String text) async {
    widget.state.openPanelTab(SidePanelTab.aiChat);
    if (mounted) {
      _update(() {});
    }
    try {
      if (_agentSidebarController.isAttached) {
        await _agentSidebarController.addDraft(text);
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!_agentSidebarController.isAttached) {
          return;
        }
        await _agentSidebarController.addDraft(text);
      });
    } catch (_) {
      if (mounted) {
        _showSnack(widget.text.openFailed);
      }
    }
  }
}

class _EmbeddedTerminalSession {
  _EmbeddedTerminalSession({
    required this.id,
    required this.workingDirectory,
    required this.title,
    required this.initialCommand,
    required this.exitMessageBuilder,
    required this.errorMessageBuilder,
  }) : terminal = Terminal(maxLines: 10000),
       controller = TerminalController(suspendPointerInput: true);

  final String id;
  final String workingDirectory;
  final String title;
  final String? initialCommand;
  final String Function(int code) exitMessageBuilder;
  final String Function(String message) errorMessageBuilder;
  final Terminal terminal;
  final TerminalController controller;
  final GlobalKey<TerminalViewState> terminalViewKey =
      GlobalKey<TerminalViewState>();
  final ScrollController scrollController = ScrollController();

  Pty? _pty;
  StreamSubscription<String>? _outputSubscription;
  bool _started = false;
  CellOffset? selectionAnchorOffset;
  Offset? lastPointerLocalPosition;
  Timer? autoScrollTimer;
  double autoScrollDirection = 0;
  bool isPointerSelecting = false;

  Future<void> start() async {
    if (_started) {
      return;
    }
    _started = true;

    try {
      final environment = await _buildEnvironment();
      _pty = Pty.start(
        _defaultShell(),
        columns: terminal.viewWidth,
        rows: terminal.viewHeight,
        environment: environment,
        workingDirectory: workingDirectory,
      );
      _outputSubscription = _pty!.output
          .cast<List<int>>()
          .transform(const Utf8Decoder(allowMalformed: true))
          .listen(terminal.write);
      terminal.onOutput = (data) {
        _pty?.write(const Utf8Encoder().convert(data));
      };
      terminal.onResize = (width, height, _, _) {
        _pty?.resize(height, width);
      };
      _pty!.exitCode.then((code) {
        terminal.write('\r\n[${exitMessageBuilder(code)}]\r\n');
      });
      final command = initialCommand;
      if (command != null && command.isNotEmpty) {
        unawaited(_prefillCommand(command));
      }
    } catch (error) {
      terminal.write('\r\n[${errorMessageBuilder('$error')}]\r\n');
    }
  }

  void dispose() {
    autoScrollTimer?.cancel();
    _outputSubscription?.cancel();
    _pty?.kill();
    scrollController.dispose();
    controller.dispose();
  }

  void writeInput(String input) {
    final pty = _pty;
    if (pty == null || input.isEmpty) {
      return;
    }
    pty.write(const Utf8Encoder().convert(input));
  }

  String _defaultShell() {
    if (Platform.isWindows) {
      return 'cmd.exe';
    }
    return Platform.environment['SHELL'] ?? '/bin/bash';
  }

  Future<Map<String, String>> _buildEnvironment() async {
    final opentoolCliPath = await _findOpentoolCliBinary();
    final opentoolBinDir = opentoolCliPath == null
        ? null
        : p.dirname(opentoolCliPath);
    final originalPath = Platform.environment['PATH'] ?? '';
    final pathSeparator = Platform.isWindows ? ';' : ':';
    final nextPath = (opentoolBinDir == null || opentoolBinDir.isEmpty)
        ? originalPath
        : '$opentoolBinDir$pathSeparator$originalPath';

    return <String, String>{
      ...Platform.environment,
      'PATH': nextPath,
      'TERM': 'xterm-256color',
      'LANG': Platform.environment['LANG'] ?? 'en_US.UTF-8',
    };
  }

  Future<String?> _findOpentoolCliBinary() async {
    final fromPath = await _findExecutableOnPath(
      Platform.isWindows ? 'opentool.exe' : 'opentool',
    );
    if (fromPath != null) {
      return fromPath;
    }

    final platformInfo = _detectPlatform();
    if (platformInfo == null) {
      return null;
    }

    final binaryName = Platform.isWindows ? 'opentool.exe' : 'opentool';
    final executableDir = p.dirname(Platform.resolvedExecutable);
    final candidates = <String>[
      p.join(executableDir, 'bin', 'opentool-cli', platformInfo, binaryName),
      p.join(
        executableDir,
        '..',
        'Resources',
        'bin',
        'opentool-cli',
        platformInfo,
        binaryName,
      ),
      p.join(
        Directory.current.path,
        'assets',
        'bin',
        'opentool-cli',
        platformInfo,
        binaryName,
      ),
      p.join(
        Directory.current.path,
        '..',
        'assets',
        'bin',
        'opentool-cli',
        platformInfo,
        binaryName,
      ),
      p.join(
        Directory.current.path,
        '..',
        'agentos-desktop',
        'assets',
        'bin',
        'opentool-cli',
        platformInfo,
        binaryName,
      ),
    ];

    for (final candidate in candidates) {
      final file = File(p.normalize(candidate));
      if (await file.exists()) {
        if (!Platform.isWindows) {
          try {
            await Process.run('chmod', ['+x', file.path]);
          } catch (_) {}
        }
        return file.path;
      }
    }
    return null;
  }

  Future<String?> _findExecutableOnPath(String executable) async {
    final pathValue = Platform.environment['PATH'];
    if (pathValue == null || pathValue.isEmpty) {
      return null;
    }

    for (final directory in pathValue.split(Platform.isWindows ? ';' : ':')) {
      if (directory.isEmpty) {
        continue;
      }
      final candidate = File(p.join(directory, executable));
      if (await candidate.exists()) {
        return candidate.path;
      }
    }
    return null;
  }

  String? _detectPlatform() {
    String os;
    if (Platform.isMacOS) {
      os = 'darwin';
    } else if (Platform.isLinux) {
      os = 'linux';
    } else if (Platform.isWindows) {
      os = 'windows';
    } else {
      return null;
    }

    final version = Platform.version;
    final arch = version.contains('arm64') || version.contains('aarch64')
        ? 'arm64'
        : 'x64';
    return '$os-$arch';
  }

  Future<void> _prefillCommand(String command) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _pty?.write(const Utf8Encoder().convert(command));
  }
}
