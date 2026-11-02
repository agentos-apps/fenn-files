import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/darcula.dart';
import 'package:flutter_highlight/themes/github.dart';
import 'package:path/path.dart' as p;
import 'package:video_player/video_player.dart';
import 'package:chatkit_dart/chatkit_dart.dart';
import 'package:xterm/xterm.dart';

import '../../l10n/app_text.dart';
import '../../models/enums.dart';
import '../../models/fs_entry.dart';
import '../../services/file_open_service.dart';
import '../../services/opentool_cli_locator.dart';
import '../../services/file_metadata_service.dart';
import '../../services/file_icon_service.dart';
import '../../services/ico_preview_service.dart';
import '../../services/pdf_preview_service.dart';
import '../../services/windows_pty_working_directory.dart';
import '../../state/explorer_state.dart';
import 'theme/blue_biz_colors.dart';
import 'widgets/agent_chat_panel.dart';
import 'widgets/native_file_icon.dart';

part 'home_page_actions.dart';
part 'home_page_tab_strip.dart';
part 'home_page_nav_bar.dart';
part 'home_page_quick_access.dart';
part 'home_page_folder_views.dart';
part 'home_page_settings_right_panel.dart';
part 'home_page_terminal_panel.dart';
part 'home_page_types.dart';

class SharedHomePage extends StatefulWidget {
  const SharedHomePage({
    super.key,
    required this.state,
    required this.text,
    required this.deleteMenuLabel,
    required this.themeChoice,
    required this.languageChoice,
    required this.onThemeChanged,
    required this.onLanguageChanged,
    required this.onLeftPaneWidthChanged,
    required this.onRightPaneWidthChanged,
    required this.onShowHiddenChanged,
    required this.initialFavorites,
    required this.initialFolderSectionCollapsed,
    required this.initialFavoriteSectionCollapsed,
    required this.onFavoritesChanged,
    required this.onFolderSectionCollapsedChanged,
    required this.onFavoriteSectionCollapsedChanged,
    required this.initialDefaultFolderPath,
    required this.onDefaultFolderPathChanged,
    required this.agentConfig,
    required this.agentRuntime,
    required this.initialAgentLlmSelection,
    required this.onAgentConfigSaved,
    required this.onAgentLogout,
    required this.onAgentLlmSelectionChanged,
    required this.onTerminalPtyInputHandlerChanged,
  });

  final ExplorerState state;
  final AppText text;
  final String deleteMenuLabel;
  final AppThemeChoice themeChoice;
  final AppLanguageChoice languageChoice;
  final ValueChanged<AppThemeChoice> onThemeChanged;
  final ValueChanged<AppLanguageChoice> onLanguageChanged;
  final ValueChanged<double> onLeftPaneWidthChanged;
  final ValueChanged<double> onRightPaneWidthChanged;
  final ValueChanged<bool> onShowHiddenChanged;
  final List<String> initialFavorites;
  final bool initialFolderSectionCollapsed;
  final bool initialFavoriteSectionCollapsed;
  final ValueChanged<List<String>> onFavoritesChanged;
  final ValueChanged<bool> onFolderSectionCollapsedChanged;
  final ValueChanged<bool> onFavoriteSectionCollapsedChanged;
  final String initialDefaultFolderPath;
  final ValueChanged<String> onDefaultFolderPathChanged;
  final AgentOsConfig agentConfig;
  final ChatKitRuntime agentRuntime;
  final ChatKitLlmSelection initialAgentLlmSelection;
  final Future<void> Function(AgentOsConfig) onAgentConfigSaved;
  final Future<void> Function() onAgentLogout;
  final ValueChanged<ChatKitLlmSelection> onAgentLlmSelectionChanged;
  final ValueChanged<Future<bool> Function(String input)?>
  onTerminalPtyInputHandlerChanged;

  @override
  State<SharedHomePage> createState() => _SharedHomePageState();
}

/// Hover 子菜单与右键 [showMenu] 的生命周期绑定，用 [epoch] 作废异步结果。
class _ContextMenuFlyoutController {
  static const Duration openDelay = Duration(milliseconds: 180);
  static const Duration closeDelay = Duration(milliseconds: 140);
  static const Duration suppressRowExitDelay = Duration(milliseconds: 220);

  int _epoch = 0;
  OverlayEntry? _entry;
  Timer? _openTimer;
  Timer? _closeTimer;
  Timer? _suppressRowExitTimer;

  bool isOverlayVisible = false;
  bool pointerInMenuRow = false;
  bool pointerInOverlay = false;
  bool suppressMenuRowExit = false;

  int captureEpoch() => _epoch;

  bool isEpochAlive(int epoch) => epoch == _epoch;

  void invalidatePending() {
    _epoch++;
    _openTimer?.cancel();
    _openTimer = null;
  }

  void onContextMenuClosed() {
    invalidatePending();
    _closeTimer?.cancel();
    _closeTimer = null;
    hideOverlay();
  }

  void hideOverlay() {
    _entry?.remove();
    _entry = null;
    isOverlayVisible = false;
    pointerInOverlay = false;
    pointerInMenuRow = false;
  }

  void dismiss({required bool popPrimaryMenu, VoidCallback? popPrimary}) {
    invalidatePending();
    _closeTimer?.cancel();
    _closeTimer = null;
    hideOverlay();
    if (popPrimaryMenu) {
      popPrimary?.call();
    }
  }

  void dispose() {
    onContextMenuClosed();
    _suppressRowExitTimer?.cancel();
  }

  void scheduleOpen(void Function(int epoch) onOpen) {
    invalidatePending();
    final epoch = _epoch;
    _openTimer = Timer(openDelay, () {
      _openTimer = null;
      if (!isEpochAlive(epoch) ||
          !pointerInMenuRow ||
          isOverlayVisible) {
        return;
      }
      onOpen(epoch);
    });
  }

  void cancelScheduledClose() {
    _closeTimer?.cancel();
    _closeTimer = null;
  }

  void scheduleCloseIfIdle(VoidCallback onClose) {
    cancelScheduledClose();
    _closeTimer = Timer(closeDelay, () {
      _closeTimer = null;
      if (!isOverlayVisible || pointerInMenuRow || pointerInOverlay) {
        return;
      }
      onClose();
    });
  }

  void activateMenuRowExitSuppression() {
    suppressMenuRowExit = true;
    _suppressRowExitTimer?.cancel();
    _suppressRowExitTimer = Timer(suppressRowExitDelay, () {
      suppressMenuRowExit = false;
    });
  }

  void mountOverlay(OverlayEntry entry) {
    hideOverlay();
    _entry = entry;
    isOverlayVisible = true;
    pointerInOverlay = false;
    _openTimer = null;
    cancelScheduledClose();
  }
}

class _SharedHomePageState extends State<SharedHomePage> {
  final double _menuItemHeight = 24;
  final double _listHeaderSeparatorWidth = 8;
  final double _tabStripHeight = 32;
  final double _tabItemHeight = 62;
  final double _tabWidth = 180;
  final double _tabGap = 6;
  final double _tabActionButtonWidth = 30;
  final double _listEntryIconSize = 24;
  final double _gridEntryIconSize = 44;
  final double _gridPadding = 12;
  final int _gridCrossAxisCount = 5;
  final double _gridMainAxisSpacing = 10;
  final double _gridCrossAxisSpacing = 10;
  final double _gridChildAspectRatio = 1.35;
  final List<double> _listMinColumnWidths = const <double>[180, 140, 140, 90];

  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _filterController = TextEditingController();
  final TextEditingController _renameController = TextEditingController();
  final FocusNode _keyboardFocusNode = FocusNode();
  final FocusNode _renameFocusNode = FocusNode();
  final ScrollController _listScrollController = ScrollController();
  final ScrollController _gridScrollController = ScrollController();
  final AgentSidebarController _agentSidebarController =
      AgentSidebarController();
  final List<_EmbeddedTerminalSession> _terminalSessions =
      <_EmbeddedTerminalSession>[];
  Timer? _typeAheadClearTimer;

  bool _entryContextMenuOpening = false;
  final _ContextMenuFlyoutController _contextMenuFlyout =
      _ContextMenuFlyoutController();
  bool _isLeftSidebarOpen = true;
  final Set<String> _selectedEntryPaths = <String>{};
  String? _selectionAnchorPath;
  String? _previewTargetPath;
  String? _renamingEntryPath;
  bool _inlineRenameHasFocused = false;
  Timer? _pendingInlineRenameTimer;
  String? _pendingInlineRenamePath;
  String? _lastPrimaryTapPath;
  DateTime? _lastPrimaryTapAt;
  String? _selectionScopeKey;
  final Map<String, Future<_TextPreviewData>> _textPreviewFutures =
      <String, Future<_TextPreviewData>>{};
  final Map<String, Future<_FolderPreviewInfo>> _folderPreviewFutures =
      <String, Future<_FolderPreviewInfo>>{};
  final Map<String, Future<_PathMeta?>> _pathMetaFutures =
      <String, Future<_PathMeta?>>{};
  final Map<String, Future<int?>> _selectionSizeFutures =
      <String, Future<int?>>{};
  final Map<String, Future<String>> _kindLabelFutures =
      <String, Future<String>>{};
  final Map<String, Future<String?>> _quickLookThumbnailFutures =
      <String, Future<String?>>{};
  final Map<String, Future<List<String>>> _pdfPreviewFutures =
      <String, Future<List<String>>>{};
  final Map<String, Future<Uint8List?>> _icoPreviewFutures =
      <String, Future<Uint8List?>>{};
  final Map<String, Future<_ZipPreviewInfo>> _zipPreviewFutures =
      <String, Future<_ZipPreviewInfo>>{};
  VideoPlayerController? _previewMediaController;
  Future<void>? _previewMediaInitializeFuture;
  String? _previewMediaPath;
  Timer? _folderScrollSettledTimer;
  late List<String> _favorites;
  late bool _isFolderSectionCollapsed;
  late bool _isFavoriteSectionCollapsed;
  bool _isVolumeSectionCollapsed = false;
  late String _defaultFolderPath;
  String _typeAheadBuffer = '';
  List<FsEntry>? _sortedEntriesCache;
  List<FsEntry>? _sortedEntriesSourceRef;
  FolderListSortColumn? _sortedEntriesSortColumn;
  bool? _sortedEntriesSortAscending;
  List<double> _listColumnRatios = <double>[0.42, 0.22, 0.22, 0.14];
  double _gridViewportWidth = 0;
  double _terminalPanelHeight = 280;
  Offset? _gridSelectionStartLocal;
  Rect? _gridSelectionRectLocal;
  Set<String>? _gridSelectionBase;
  bool _gridSelectionWithModifier = false;
  int _activeTerminalTabIndex = 0;
  bool _isTerminalPanelOpen = false;
  /// 为 true 时文件区快捷键/type-ahead 不拦截按键，交给底部终端。
  bool _terminalKeyboardCapture = false;
  final ValueNotifier<bool> _folderViewScrolling = ValueNotifier<bool>(false);
  double? _leftPaneWidthOverride;
  double? _rightPaneWidthOverride;

  Color _rowBackgroundColor(BlueBizColors colors, String path) {
    if (_selectedEntryPaths.contains(path)) {
      return colors.hover.withAlpha(18);
    }
    return Colors.transparent;
  }

  bool _isEntryPendingCut(String path) {
    return widget.state.isPathPendingCut(path);
  }

  Color _entryNameColor(BlueBizColors colors, String path) {
    if (!_isEntryPendingCut(path)) {
      return colors.fileNameText;
    }
    return Color.lerp(colors.fileNameText, colors.subtleText, 0.92) ??
        colors.subtleText;
  }

  bool _isMultiSelectModifierPressed() {
    return HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isControlPressed;
  }

  void _handleEntryTap(FsEntry entry, List<FsEntry> orderedEntries) {
    final currentPath = entry.path;
    final isShiftPressed = HardwareKeyboard.instance.isShiftPressed;
    final isMultiPressed = _isMultiSelectModifierPressed();
    final now = DateTime.now();
    final wasSingleSelected =
        !isShiftPressed &&
        !isMultiPressed &&
        _selectedEntryPaths.length == 1 &&
        _selectedEntryPaths.contains(currentPath);
    final tapGap = _lastPrimaryTapAt == null
        ? null
        : now.difference(_lastPrimaryTapAt!);
    final shouldStartRename =
        wasSingleSelected &&
        _renamingEntryPath == null &&
        _lastPrimaryTapPath == currentPath &&
        tapGap != null &&
        tapGap >= const Duration(milliseconds: 450);

    final previousSelection = Set<String>.from(_selectedEntryPaths);
    var nextSelection = Set<String>.from(_selectedEntryPaths);
    var nextAnchor = _selectionAnchorPath;
    if (isShiftPressed && _selectionAnchorPath != null) {
      final startIndex = orderedEntries.indexWhere(
        (item) => item.path == _selectionAnchorPath,
      );
      final endIndex = orderedEntries.indexWhere(
        (item) => item.path == currentPath,
      );
      if (startIndex != -1 && endIndex != -1) {
        final from = startIndex < endIndex ? startIndex : endIndex;
        final to = startIndex < endIndex ? endIndex : startIndex;
        nextSelection = orderedEntries
            .sublist(from, to + 1)
            .map((item) => item.path)
            .toSet();
      } else {
        nextSelection = <String>{currentPath};
      }
    } else if (isMultiPressed) {
      if (nextSelection.contains(currentPath)) {
        nextSelection.remove(currentPath);
      } else {
        nextSelection.add(currentPath);
      }
      nextAnchor = currentPath;
    } else {
      nextSelection = <String>{currentPath};
      nextAnchor = currentPath;
    }
    final nextPreview = nextSelection.length == 1 ? nextSelection.first : null;
    final selectionChanged =
        nextSelection.length != previousSelection.length ||
        !nextSelection.containsAll(previousSelection) ||
        _selectionAnchorPath != nextAnchor ||
        _previewTargetPath != nextPreview;

    if (selectionChanged) {
      setState(() {
        _selectedEntryPaths
          ..clear()
          ..addAll(nextSelection);
        _selectionAnchorPath = nextAnchor;
        _previewTargetPath = nextPreview;
      });
    }
    _lastPrimaryTapPath = currentPath;
    _lastPrimaryTapAt = now;

    if (shouldStartRename) {
      _scheduleInlineRename(entry);
      return;
    }
    _cancelPendingInlineRename();
  }

  void _scheduleInlineRename(FsEntry entry) {
    _cancelPendingInlineRename();
    _pendingInlineRenamePath = entry.path;
    _pendingInlineRenameTimer = Timer(const Duration(milliseconds: 260), () {
      _pendingInlineRenameTimer = null;
      if (!mounted || _pendingInlineRenamePath != entry.path) {
        return;
      }
      _pendingInlineRenamePath = null;
      _startInlineRename(entry);
    });
  }

  void _cancelPendingInlineRename() {
    _pendingInlineRenameTimer?.cancel();
    _pendingInlineRenameTimer = null;
    _pendingInlineRenamePath = null;
  }

  void _ensureSelectionForContext(FsEntry entry) {
    if (_selectedEntryPaths.contains(entry.path)) {
      return;
    }
    setState(() {
      _selectedEntryPaths
        ..clear()
        ..add(entry.path);
      _selectionAnchorPath = entry.path;
      _previewTargetPath = entry.path;
    });
  }

  String? _singleSelectedPath() {
    if (_selectedEntryPaths.length != 1) {
      return null;
    }
    return _selectedEntryPaths.first;
  }

  void _clearSelection() {
    if (_selectedEntryPaths.isEmpty &&
        _selectionAnchorPath == null &&
        _previewTargetPath == null) {
      return;
    }
    setState(() {
      _selectedEntryPaths.clear();
      _selectionAnchorPath = null;
      _previewTargetPath = null;
      _renamingEntryPath = null;
      _renameController.clear();
    });
  }

  List<String> _dragSelectionForEntry(FsEntry entry) {
    if (_selectedEntryPaths.contains(entry.path) &&
        _selectedEntryPaths.isNotEmpty) {
      return _selectedEntryPaths.toList();
    }
    return <String>[entry.path];
  }

  Future<void> _movePathsToDirectory({
    required List<String> sourcePaths,
    required String targetPath,
  }) async {
    if (sourcePaths.isEmpty) {
      return;
    }
    final moved = await widget.state.movePathsToDirectory(
      sourcePaths: sourcePaths,
      targetDirectoryPath: targetPath,
    );
    if (!mounted) {
      return;
    }
    if (moved > 0) {
      setState(() {
        _selectedEntryPaths.clear();
        _selectionAnchorPath = null;
      });
    }
  }

  void _addFavoriteFolder(String path) {
    if (_favorites.contains(path)) {
      return;
    }
    setState(() {
      _favorites = <String>[..._favorites, path];
      _isFavoriteSectionCollapsed = false;
    });
    widget.onFavoritesChanged(_favorites);
    widget.onFavoriteSectionCollapsedChanged(_isFavoriteSectionCollapsed);
  }

  Future<void> _removeFavoriteFolder(String path) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(widget.text.removeFavorite),
          content: Text(widget.text.removeFavoriteConfirm),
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
    if (confirmed != true) {
      return;
    }
    setState(() {
      _favorites = _favorites.where((item) => item != path).toList();
    });
    widget.onFavoritesChanged(_favorites);
  }

  void _toggleFolderSectionCollapsed() {
    setState(() {
      _isFolderSectionCollapsed = !_isFolderSectionCollapsed;
    });
    widget.onFolderSectionCollapsedChanged(_isFolderSectionCollapsed);
  }

  void _toggleFavoriteSectionCollapsed() {
    setState(() {
      _isFavoriteSectionCollapsed = !_isFavoriteSectionCollapsed;
    });
    widget.onFavoriteSectionCollapsedChanged(_isFavoriteSectionCollapsed);
  }

  void _toggleVolumeSectionCollapsed() {
    setState(() {
      _isVolumeSectionCollapsed = !_isVolumeSectionCollapsed;
    });
  }

  void _toggleLeftSidebarOpen() {
    setState(() {
      _isLeftSidebarOpen = !_isLeftSidebarOpen;
    });
  }

  void _toggleRightPanelOpen() {
    final state = widget.state;
    if (state.isRightPanelOpen) {
      state.closeRightPanel();
    } else {
      state.openPanelTab(state.activeRightTab);
    }
  }

  void _setDefaultFolder(String path) {
    if (!Directory(path).existsSync()) {
      return;
    }
    setState(() {
      _defaultFolderPath = path;
    });
    widget.onDefaultFolderPathChanged(path);
  }

  Future<void> _ejectVolume(String path) async {
    final ok = await widget.state.ejectVolume(path);
    if (!mounted) {
      return;
    }
    if (ok) {
      setState(() {});
    } else {
      _showSnack(widget.text.ejectFailed);
    }
  }

  @override
  void initState() {
    super.initState();
    _favorites = widget.initialFavorites
        .where((path) => Directory(path).existsSync())
        .toList();
    _isFolderSectionCollapsed = widget.initialFolderSectionCollapsed;
    _isFavoriteSectionCollapsed = widget.initialFavoriteSectionCollapsed;
    _defaultFolderPath = Directory(widget.initialDefaultFolderPath).existsSync()
        ? widget.initialDefaultFolderPath
        : widget.state.userHomePath;
    widget.state.addListener(_syncControllersWithState);
    _listScrollController.addListener(_handleFolderScrollActivity);
    _gridScrollController.addListener(_handleFolderScrollActivity);
    widget.onTerminalPtyInputHandlerChanged(_handlePtyInput);
    _renameFocusNode.addListener(() {
      if (_renameFocusNode.hasFocus) {
        _inlineRenameHasFocused = true;
        return;
      }
      if (_renamingEntryPath != null && _inlineRenameHasFocused) {
        unawaited(_commitInlineRename());
      }
    });
    _syncControllersWithState();
    widget.state.loadEntriesForActiveTab();
  }

  @override
  void didUpdateWidget(covariant SharedHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_syncControllersWithState);
      widget.state.addListener(_syncControllersWithState);
      _syncControllersWithState();
    }
    if (oldWidget.onTerminalPtyInputHandlerChanged !=
        widget.onTerminalPtyInputHandlerChanged) {
      oldWidget.onTerminalPtyInputHandlerChanged(null);
      widget.onTerminalPtyInputHandlerChanged(_handlePtyInput);
    }
  }

  @override
  void dispose() {
    widget.onTerminalPtyInputHandlerChanged(null);
    widget.state.removeListener(_syncControllersWithState);
    _contextMenuFlyout.dispose();
    _typeAheadClearTimer?.cancel();
    _pendingInlineRenameTimer?.cancel();
    _folderScrollSettledTimer?.cancel();
    _folderViewScrolling.dispose();
    _disposePreviewMediaController();
    _disposeTerminalSessions();
    _listScrollController.removeListener(_handleFolderScrollActivity);
    _gridScrollController.removeListener(_handleFolderScrollActivity);
    _listScrollController.dispose();
    _gridScrollController.dispose();
    _renameFocusNode.dispose();
    _keyboardFocusNode.dispose();
    _addressController.dispose();
    _filterController.dispose();
    _renameController.dispose();
    _agentSidebarController.dispose();
    super.dispose();
  }

  void _handleFolderScrollActivity() {
    _folderScrollSettledTimer?.cancel();
    if (!_folderViewScrolling.value) {
      _folderViewScrolling.value = true;
    }
    _folderScrollSettledTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) {
        return;
      }
      _folderViewScrolling.value = false;
    });
  }

  void _syncControllersWithState() {
    if (!mounted) {
      return;
    }
    final tab = widget.state.activeTab;
    if (tab.kind == ExplorerTabKind.folder) {
      final scopeKey = '${tab.id}:${tab.currentPath}';
      if (_selectionScopeKey != scopeKey) {
        _selectionScopeKey = scopeKey;
        _selectedEntryPaths.clear();
        _selectionAnchorPath = null;
        _previewTargetPath = null;
        _renamingEntryPath = null;
        _inlineRenameHasFocused = false;
        _cancelPendingInlineRename();
        _lastPrimaryTapPath = null;
        _lastPrimaryTapAt = null;
        _clearTypeAheadBuffer();
        _renameController.clear();
        _selectionSizeFutures.clear();
        _kindLabelFutures.clear();
        _pathMetaFutures.clear();
        _sortedEntriesCache = null;
        _sortedEntriesSourceRef = null;
        _sortedEntriesSortColumn = null;
        _sortedEntriesSortAscending = null;
        _disposePreviewMediaController();
      }
      if (!widget.state.isActiveLoading) {
        final livePaths = widget.state.activeEntries
            .map((entry) => entry.path)
            .toSet();
        _selectedEntryPaths.removeWhere((path) => !livePaths.contains(path));
        if (_selectionAnchorPath != null &&
            !livePaths.contains(_selectionAnchorPath)) {
          _selectionAnchorPath = _selectedEntryPaths.isEmpty
              ? null
              : _selectedEntryPaths.first;
        }
        if (_previewTargetPath != null &&
            !livePaths.contains(_previewTargetPath) &&
            _previewTargetPath != tab.currentPath) {
          _previewTargetPath = null;
        }
      }
      if (_addressController.text != tab.currentPath) {
        _addressController.text = tab.currentPath;
      }
      if (_filterController.text != tab.filter) {
        _filterController.text = tab.filter;
      }
      return;
    }
    _selectionScopeKey = null;
    _selectedEntryPaths.clear();
    _selectionAnchorPath = null;
    _previewTargetPath = null;
    _renamingEntryPath = null;
    _inlineRenameHasFocused = false;
    _cancelPendingInlineRename();
    _lastPrimaryTapPath = null;
    _lastPrimaryTapAt = null;
    _clearTypeAheadBuffer();
    _renameController.clear();
    _selectionSizeFutures.clear();
    _kindLabelFutures.clear();
    _pathMetaFutures.clear();
    _disposePreviewMediaController();
  }

  BlueBizColors _colors(BuildContext context) {
    return Theme.of(context).extension<BlueBizColors>() ?? BlueBizColors.light;
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 1)),
    );
  }

  void _update(VoidCallback updater) {
    setState(updater);
  }

  void _clearTypeAheadBuffer() {
    _typeAheadClearTimer?.cancel();
    _typeAheadClearTimer = null;
    _typeAheadBuffer = '';
  }

  void _disposePreviewMediaController() {
    final controller = _previewMediaController;
    _previewMediaController = null;
    _previewMediaInitializeFuture = null;
    _previewMediaPath = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
  }

  void _resyncKeyboardStateSafely() {
    unawaited(HardwareKeyboard.instance.syncKeyboardState().catchError((_) {}));
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colors(context);

    return Scaffold(
      body: AnimatedBuilder(
        animation: widget.state,
        builder: (context, child) {
          final state = widget.state;
          final entries = state.filteredEntries();

          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [colors.chromeTop, colors.chromeBottom, colors.surface],
                stops: const [0.0, 0.2, 0.6],
              ),
            ),
            child: Column(
              children: [
                _buildTabStrip(context, colors),
                if (!state.isFolderTab)
                  Expanded(child: _buildSettingsPage(colors))
                else ...[
                  _buildNavBar(context, colors),
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              if (_isLeftSidebarOpen)
                                SizedBox(
                                  width:
                                      _leftPaneWidthOverride ??
                                      state.leftPaneWidth,
                                  child: _buildQuickAccess(colors),
                                ),
                              if (_isLeftSidebarOpen)
                                _buildVerticalResizer(
                                  onDrag: (delta) {
                                    final next =
                                        ((_leftPaneWidthOverride ??
                                                    state.leftPaneWidth) +
                                                delta)
                                            .clamp(180.0, 380.0)
                                            .toDouble();
                                    _update(() {
                                      _leftPaneWidthOverride = next;
                                    });
                                  },
                                  onDragEnd: () {
                                    final width = _leftPaneWidthOverride;
                                    if (width == null) {
                                      return;
                                    }
                                    state.setLeftPaneWidth(width);
                                    widget.onLeftPaneWidthChanged(width);
                                    _update(() {
                                      _leftPaneWidthOverride = null;
                                    });
                                  },
                                  colors: colors,
                                ),
                              Expanded(
                                child: _buildFolderArea(colors, entries),
                              ),
                              if (state.isRightPanelOpen)
                                _buildVerticalResizer(
                                  onDrag: (delta) {
                                    final base =
                                        _rightPaneWidthOverride ??
                                        state.rightPaneWidth;
                                    final next = (base - delta)
                                        .clamp(220.0, 500.0)
                                        .toDouble();
                                    _update(() {
                                      _rightPaneWidthOverride = next;
                                    });
                                  },
                                  onDragEnd: () {
                                    final width = _rightPaneWidthOverride;
                                    if (width == null) {
                                      return;
                                    }
                                    state.setRightPaneWidth(width);
                                    widget.onRightPaneWidthChanged(width);
                                    _update(() {
                                      _rightPaneWidthOverride = null;
                                    });
                                  },
                                  colors: colors,
                                ),
                              if (state.isRightPanelOpen)
                                SizedBox(
                                  width:
                                      _rightPaneWidthOverride ??
                                      state.rightPaneWidth,
                                  child: _buildRightPanel(colors, entries),
                                ),
                            ],
                          ),
                        ),
                        if (_isTerminalPanelOpen &&
                            _terminalSessions.isNotEmpty)
                          _buildHorizontalResizer(
                            onDrag: (delta) {
                              _update(() {
                                _terminalPanelHeight =
                                    (_terminalPanelHeight - delta)
                                        .clamp(180.0, 520.0)
                                        .toDouble();
                              });
                            },
                            colors: colors,
                          ),
                        _buildTerminalPanel(colors),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
