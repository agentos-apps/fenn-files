import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/enums.dart';
import '../models/explorer_tab.dart';
import '../models/fs_entry.dart';
import '../models/pending_clipboard.dart';
import '../persistence/folder_view_state_store.dart';
import '../services/file_metadata_service.dart';
import '../services/indexing/folder_index_service.dart';
import '../services/indexing/operation_log_service.dart';

class ExplorerState extends ChangeNotifier {
  ExplorerState({
    required String initialPath,
    required this.userHomePath,
    required this.initialLeftPaneWidth,
    required this.initialRightPaneWidth,
    required bool initialShowHidden,
    FolderIndexService? folderIndexService,
    OperationLogService? operationLogService,
    FolderViewStateStore? folderViewStateStore,
  }) : _folderIndexService = folderIndexService ?? FolderIndexService(),
       _operationLogService = operationLogService ?? OperationLogService(),
       _folderViewStateStore = folderViewStateStore ?? FolderViewStateStore() {
    _tabs.add(
      ExplorerTab.folder(title: folderName(initialPath), path: initialPath),
    );
    leftPaneWidth = initialLeftPaneWidth;
    rightPaneWidth = initialRightPaneWidth;
    showHidden = initialShowHidden;
  }

  final double initialLeftPaneWidth;
  final double initialRightPaneWidth;
  final String userHomePath;
  final FolderIndexService _folderIndexService;
  final OperationLogService _operationLogService;
  final FolderViewStateStore _folderViewStateStore;

  final List<ExplorerTab> _tabs = <ExplorerTab>[];
  final List<ExplorerTab> _closedTabs = <ExplorerTab>[];
  final Map<String, List<FsEntry>> _entriesByTabId = <String, List<FsEntry>>{};
  final Map<String, String?> _errorsByTabId = <String, String?>{};
  final Map<String, bool> _loadingByTabId = <String, bool>{};
  final List<_UndoOperation> _undoStack = <_UndoOperation>[];
  List<String>? _quickAccessPathsCache;
  List<String>? _externalVolumePathsCache;
  DateTime? _externalVolumePathsCachedAt;
  String? _filteredCacheTabId;
  bool? _filteredCacheShowHidden;
  String? _filteredCacheFilter;
  List<FsEntry>? _filteredCacheSource;
  List<FsEntry>? _filteredCacheResult;

  int _activeTabIndex = 0;
  final Map<String, int> _loadGenerationByTabId = <String, int>{};
  StreamSubscription<FileSystemEvent>? _directoryWatchSubscription;
  Timer? _directoryWatchReloadTimer;
  String? _watchedTabId;
  String? _watchedPath;
  int _directoryWatchGeneration = 0;
  bool _directoryWatchPaused = false;
  bool _directoryWatchReloadPending = false;
  static const Duration _directoryWatchDebounce = Duration(milliseconds: 300);
  static const String _fennMetadataDirName = '.fenn';
  bool isRightPanelOpen = false;
  SidePanelTab activeRightTab = SidePanelTab.preview;
  String? propertyTargetPath;
  PendingClipboard? pendingClipboard;

  double leftPaneWidth = 230;
  double rightPaneWidth = 300;
  bool showHidden = false;

  List<ExplorerTab> get tabs => _tabs;
  bool get canReopenClosedTab => _closedTabs.isNotEmpty;
  int get activeTabIndex => _activeTabIndex;
  ExplorerTab get activeTab => _tabs[_activeTabIndex];

  List<FsEntry> get activeEntries =>
      _entriesByTabId[activeTab.id] ?? const <FsEntry>[];
  bool get isActiveLoading => _loadingByTabId[activeTab.id] ?? false;
  bool get hasActiveError => (_errorsByTabId[activeTab.id] ?? '').isNotEmpty;
  bool get canUndoLastOperation => _undoStack.isNotEmpty;

  bool get isFolderTab => activeTab.kind == ExplorerTabKind.folder;

  String folderName(String path) {
    if (path.isEmpty) {
      return path;
    }
    final context = _pathContextFor(path);
    var trimmed = path;
    final separator = context.separator;
    while (trimmed.endsWith(separator)) {
      trimmed = trimmed.substring(0, trimmed.length - separator.length);
    }
    if (trimmed.isEmpty) {
      return path;
    }
    final base = context.basename(trimmed);
    if (base.isNotEmpty) {
      return base;
    }
    if (context.style == p.Style.windows &&
        trimmed.length >= 2 &&
        trimmed[1] == ':') {
      return trimmed.substring(0, 2);
    }
    return trimmed;
  }

  p.Context _pathContextFor(String path) {
    if (Platform.isWindows) {
      return p.context;
    }
    if (RegExp(r'^[A-Za-z]:[/\\]').hasMatch(path) ||
        RegExp(r'^[A-Za-z]:$').hasMatch(path)) {
      return p.Context(style: p.Style.windows);
    }
    return p.context;
  }

  Future<void> loadEntriesForActiveTab() async {
    final tab = activeTab;
    if (tab.kind != ExplorerTabKind.folder) {
      return;
    }
    await loadEntries(tab.id, tab.currentPath);
  }

  Future<void> loadEntries(
    String tabId,
    String path, {
    bool quiet = false,
  }) async {
    final generation = (_loadGenerationByTabId[tabId] ?? 0) + 1;
    _loadGenerationByTabId[tabId] = generation;
    if (!quiet) {
      _loadingByTabId[tabId] = true;
      _errorsByTabId[tabId] = null;
      notifyListeners();
    }

    try {
      await _restoreFolderViewState(tabId: tabId, path: path);
      if (!_isCurrentLoad(tabId, generation)) {
        return;
      }
      final directory = Directory(path);
      final exists = await directory.exists();
      if (!_isCurrentLoad(tabId, generation)) {
        return;
      }
      if (!exists) {
        _entriesByTabId[tabId] = const <FsEntry>[];
        _errorsByTabId[tabId] = 'not_found';
        _loadingByTabId[tabId] = false;
        notifyListeners();
        return;
      }

      final entities = directory.listSync(followLinks: false);
      final entries = <FsEntry>[];
      for (final entity in entities) {
        try {
          final stat = entity.statSync();
          entries.add(
            FsEntry(
              path: entity.path,
              name: folderName(entity.path),
              isDirectory: stat.type == FileSystemEntityType.directory,
              createdAt: stat.changed,
              updatedAt: stat.modified,
              size: stat.size,
            ),
          );
        } catch (_) {
          // Ignore inaccessible entities.
        }
      }

      _sortEntries(entries);
      if (!_isCurrentLoad(tabId, generation)) {
        return;
      }
      if (quiet && _sameListing(_entriesByTabId[tabId], entries)) {
        _syncDirectoryWatch();
        return;
      }

      _entriesByTabId[tabId] = entries;
      _errorsByTabId[tabId] = null;
      _loadingByTabId[tabId] = false;
      _invalidateFilteredCache();
      notifyListeners();
      unawaited(
        _backfillNativeDates(
          tabId: tabId,
          folderPath: path,
          generation: generation,
          entries: entries,
        ),
      );
      _syncDirectoryWatch();
    } catch (_) {
      if (!_isCurrentLoad(tabId, generation)) {
        return;
      }
      _entriesByTabId[tabId] = const <FsEntry>[];
      _errorsByTabId[tabId] = 'error';
      _loadingByTabId[tabId] = false;
      notifyListeners();
      _syncDirectoryWatch();
    }
  }

  bool _sameListing(List<FsEntry>? current, List<FsEntry> next) {
    if (current == null || current.length != next.length) {
      return false;
    }
    for (var index = 0; index < current.length; index += 1) {
      final left = current[index];
      final right = next[index];
      if (left.path != right.path ||
          left.name != right.name ||
          left.isDirectory != right.isDirectory ||
          left.size != right.size ||
          left.updatedAt != right.updatedAt) {
        return false;
      }
    }
    return true;
  }

  void setDirectoryWatchPaused(bool paused) {
    if (_directoryWatchPaused == paused) {
      return;
    }
    _directoryWatchPaused = paused;
    if (!paused && _directoryWatchReloadPending) {
      _directoryWatchReloadPending = false;
      _scheduleDirectoryWatchReload();
    }
  }

  void _syncDirectoryWatch() {
    final tab = activeTab;
    if (tab.kind != ExplorerTabKind.folder || tab.currentPath.isEmpty) {
      _stopDirectoryWatch();
      return;
    }
    if (_watchedTabId == tab.id &&
        _watchedPath == tab.currentPath &&
        _directoryWatchSubscription != null) {
      return;
    }
    _startDirectoryWatch(tab.id, tab.currentPath);
  }

  void _startDirectoryWatch(String tabId, String path) {
    _stopDirectoryWatch();
    _watchedTabId = tabId;
    _watchedPath = path;
    final generation = _directoryWatchGeneration;
    try {
      final subscription = Directory(path).watch(recursive: false).listen(
        (event) {
          if (generation != _directoryWatchGeneration) {
            return;
          }
          if (_shouldIgnoreWatchEvent(path, event)) {
            return;
          }
          _scheduleDirectoryWatchReload();
        },
        onError: (Object _, StackTrace _) {
          if (generation != _directoryWatchGeneration) {
            return;
          }
          _stopDirectoryWatch();
        },
      );
      if (generation != _directoryWatchGeneration) {
        unawaited(subscription.cancel());
        return;
      }
      _directoryWatchSubscription = subscription;
    } catch (_) {
      if (generation == _directoryWatchGeneration) {
        _watchedTabId = null;
        _watchedPath = null;
      }
    }
  }

  void _stopDirectoryWatch() {
    _directoryWatchReloadTimer?.cancel();
    _directoryWatchReloadTimer = null;
    _directoryWatchReloadPending = false;
    _directoryWatchGeneration += 1;
    final subscription = _directoryWatchSubscription;
    _directoryWatchSubscription = null;
    _watchedTabId = null;
    _watchedPath = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  void _scheduleDirectoryWatchReload() {
    if (_directoryWatchPaused) {
      _directoryWatchReloadPending = true;
      return;
    }
    _directoryWatchReloadTimer?.cancel();
    _directoryWatchReloadTimer = Timer(_directoryWatchDebounce, () {
      _directoryWatchReloadTimer = null;
      final tabId = _watchedTabId;
      final path = _watchedPath;
      if (tabId == null || path == null) {
        return;
      }
      if (!isFolderTab ||
          activeTab.id != tabId ||
          activeTab.currentPath != path) {
        return;
      }
      unawaited(loadEntries(tabId, path, quiet: true));
    });
  }

  bool _shouldIgnoreWatchEvent(String folderPath, FileSystemEvent event) {
    if (!_isFennMetadataPath(folderPath, event.path)) {
      return false;
    }
    if (event is! FileSystemMoveEvent) {
      return true;
    }
    final destination = event.destination;
    if (destination == null) {
      return true;
    }
    return _isFennMetadataPath(folderPath, destination);
  }

  bool _isFennMetadataPath(String folderPath, String eventPath) {
    final folder = _normalizeWatchPath(folderPath);
    final event = _normalizeWatchPath(eventPath);
    final metadata = '$folder${Platform.pathSeparator}$_fennMetadataDirName';
    return event == metadata ||
        event.startsWith('$metadata${Platform.pathSeparator}');
  }

  String _normalizeWatchPath(String path) {
    final separator = Platform.pathSeparator;
    var normalized = path.replaceAll('\\', separator).replaceAll('/', separator);
    if (normalized.length > 1 && normalized.endsWith(separator)) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  bool _isCurrentLoad(String tabId, int generation) {
    return _loadGenerationByTabId[tabId] == generation &&
        _tabs.any((tab) => tab.id == tabId);
  }

  Future<void> _backfillNativeDates({
    required String tabId,
    required String folderPath,
    required int generation,
    required List<FsEntry> entries,
  }) async {
    var indexedEntries = entries;
    try {
      final nativeDatesByPath = await FileMetadataService.datesForPaths(
        entries.map((entry) => entry.path).toList(growable: false),
      );
      if (!_isCurrentLoad(tabId, generation) ||
          !identical(_entriesByTabId[tabId], entries)) {
        return;
      }

      var changed = false;
      final nextEntries = <FsEntry>[];
      for (final entry in entries) {
        final nativeDates = nativeDatesByPath[entry.path];
        final createdAt = nativeDates?.createdAt ?? nativeDates?.dateAddedAt;
        if (createdAt == null || createdAt == entry.createdAt) {
          nextEntries.add(entry);
          continue;
        }
        changed = true;
        nextEntries.add(
          FsEntry(
            path: entry.path,
            name: entry.name,
            isDirectory: entry.isDirectory,
            createdAt: createdAt,
            updatedAt: entry.updatedAt,
            size: entry.size,
          ),
        );
      }
      if (changed &&
          _isCurrentLoad(tabId, generation) &&
          identical(_entriesByTabId[tabId], entries)) {
        _entriesByTabId[tabId] = nextEntries;
        _invalidateFilteredCache();
        notifyListeners();
        indexedEntries = nextEntries;
      }
    } catch (_) {
      // Keep the stat-based timestamps already on screen.
    }

    if (!_isCurrentLoad(tabId, generation)) {
      return;
    }
    await _folderIndexService.indexFolder(
      folderPath: folderPath,
      entries: indexedEntries,
    );
  }

  void selectTab(int index) {
    if (index < 0 || index >= _tabs.length) {
      return;
    }
    _activeTabIndex = index;
    _syncDirectoryWatch();
    notifyListeners();
  }

  void closeTab(int index) {
    _closeTabAt(index, trackForReopen: true);
  }

  void closeOtherTabs(int keepIndex) {
    if (_tabs.length <= 1 || keepIndex < 0 || keepIndex >= _tabs.length) {
      return;
    }
    for (var index = _tabs.length - 1; index >= 0; index -= 1) {
      if (index == keepIndex) {
        continue;
      }
      _closeTabAt(index, trackForReopen: true, notify: false);
    }
    _activeTabIndex = 0;
    notifyListeners();
  }

  void closeTabsToRight(int index) {
    if (index < 0 || index >= _tabs.length - 1) {
      return;
    }
    for (
      var closeIndex = _tabs.length - 1;
      closeIndex > index;
      closeIndex -= 1
    ) {
      _closeTabAt(closeIndex, trackForReopen: true, notify: false);
    }
    if (_activeTabIndex > index) {
      _activeTabIndex = index;
    }
    notifyListeners();
  }

  bool folderExists(String path) {
    return Directory(path).existsSync();
  }

  void _clearFilterForPathChange(ExplorerTab tab, String nextPath) {
    if (tab.kind != ExplorerTabKind.folder) {
      return;
    }
    if (tab.currentPath == nextPath || tab.filter.isEmpty) {
      return;
    }
    tab.filter = '';
    _invalidateFilteredCache();
  }

  Future<bool> openFolderInCurrentTab(String path) async {
    final tab = activeTab;
    if (tab.kind != ExplorerTabKind.folder) {
      return false;
    }
    if (!Directory(path).existsSync()) {
      return false;
    }
    _clearFilterForPathChange(tab, path);
    tab.navigateTo(path);
    tab.title = folderName(path);
    notifyListeners();
    await loadEntries(tab.id, path);
    return true;
  }

  Future<bool> openFolderInNewTab(String path) async {
    if (!Directory(path).existsSync()) {
      return false;
    }
    final tab = ExplorerTab.folder(title: folderName(path), path: path);
    _tabs.add(tab);
    _activeTabIndex = _tabs.length - 1;
    notifyListeners();
    await loadEntries(tab.id, path);
    return true;
  }

  Future<bool> openFolderInTabRightOf(int index, String path) async {
    if (!Directory(path).existsSync()) {
      return false;
    }
    final insertIndex = (index + 1).clamp(0, _tabs.length).toInt();
    final tab = ExplorerTab.folder(title: folderName(path), path: path);
    _tabs.insert(insertIndex, tab);
    _activeTabIndex = insertIndex;
    notifyListeners();
    await loadEntries(tab.id, path);
    return true;
  }

  Future<bool> reopenClosedTab() async {
    while (_closedTabs.isNotEmpty) {
      final tab = _closedTabs.removeLast();
      if (tab.kind == ExplorerTabKind.settings &&
          _tabs.any((item) => item.kind == ExplorerTabKind.settings)) {
        continue;
      }
      final insertIndex = (_activeTabIndex + 1).clamp(0, _tabs.length).toInt();
      _tabs.insert(insertIndex, tab);
      _activeTabIndex = insertIndex;
      notifyListeners();
      if (tab.kind == ExplorerTabKind.folder) {
        await loadEntries(tab.id, tab.currentPath);
      }
      return true;
    }
    return false;
  }

  void openSettingsTab(String title) {
    final existingIndex = _tabs.indexWhere(
      (tab) => tab.kind == ExplorerTabKind.settings,
    );
    if (existingIndex != -1) {
      selectTab(existingIndex);
      return;
    }
    _tabs.add(ExplorerTab.settings(title: title));
    _activeTabIndex = _tabs.length - 1;
    _syncDirectoryWatch();
    notifyListeners();
  }

  Future<void> goUpDirectory() async {
    final tab = activeTab;
    if (tab.kind != ExplorerTabKind.folder) {
      return;
    }
    await openFolderInCurrentTab(Directory(tab.currentPath).parent.path);
  }

  Future<void> goBack() async {
    final tab = activeTab;
    if (tab.kind != ExplorerTabKind.folder || !tab.canGoBack) {
      return;
    }
    final nextPath = tab.history[tab.historyIndex - 1];
    _clearFilterForPathChange(tab, nextPath);
    tab.back();
    tab.title = folderName(tab.currentPath);
    notifyListeners();
    await loadEntries(tab.id, tab.currentPath);
  }

  Future<void> goForward() async {
    final tab = activeTab;
    if (tab.kind != ExplorerTabKind.folder || !tab.canGoForward) {
      return;
    }
    final nextPath = tab.history[tab.historyIndex + 1];
    _clearFilterForPathChange(tab, nextPath);
    tab.forward();
    tab.title = folderName(tab.currentPath);
    notifyListeners();
    await loadEntries(tab.id, tab.currentPath);
  }

  void setViewMode(FolderViewMode mode) {
    if (!isFolderTab) {
      return;
    }
    if (activeTab.viewMode == mode) {
      return;
    }
    activeTab.viewMode = mode;
    notifyListeners();
    unawaited(_persistFolderViewState(activeTab));
  }

  void setListSort({
    required FolderListSortColumn column,
    required bool ascending,
  }) {
    if (!isFolderTab) {
      return;
    }
    if (activeTab.listSortColumn == column &&
        activeTab.listSortAscending == ascending) {
      return;
    }
    activeTab.listSortColumn = column;
    activeTab.listSortAscending = ascending;
    notifyListeners();
    unawaited(_persistFolderViewState(activeTab));
  }

  void setFilter(String value) {
    if (!isFolderTab) {
      return;
    }
    activeTab.filter = value;
    notifyListeners();
  }

  List<FsEntry> filteredEntries() {
    if (!isFolderTab) {
      return const <FsEntry>[];
    }
    final source = activeEntries;
    final filter = activeTab.filter.trim().toLowerCase();
    if (_filteredCacheTabId == activeTab.id &&
        _filteredCacheShowHidden == showHidden &&
        _filteredCacheFilter == filter &&
        identical(_filteredCacheSource, source)) {
      return _filteredCacheResult ?? const <FsEntry>[];
    }
    final visibleEntries = showHidden
        ? source
        : source
              .where(
                (entry) =>
                    !entry.name.startsWith('.') &&
                    !entry.name.startsWith('~\$'),
              )
              .toList(growable: false);
    final result = filter.isEmpty
        ? visibleEntries
        : visibleEntries
              .where((entry) => entry.name.toLowerCase().contains(filter))
              .toList(growable: false);
    _filteredCacheTabId = activeTab.id;
    _filteredCacheShowHidden = showHidden;
    _filteredCacheFilter = filter;
    _filteredCacheSource = source;
    _filteredCacheResult = result;
    return result;
  }

  void _invalidateFilteredCache() {
    _filteredCacheTabId = null;
    _filteredCacheShowHidden = null;
    _filteredCacheFilter = null;
    _filteredCacheSource = null;
    _filteredCacheResult = null;
  }

  void _sortEntries(List<FsEntry> entries) {
    entries.sort((a, b) {
      if (a.isDirectory != b.isDirectory) {
        return a.isDirectory ? -1 : 1;
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  Future<void> renameEntry(FsEntry entry, String nextName) async {
    final oldEntity =
        FileSystemEntity.typeSync(entry.path) == FileSystemEntityType.directory
        ? Directory(entry.path)
        : File(entry.path);
    final parent = File(entry.path).parent.path;
    final newPath = '$parent/$nextName';
    try {
      await oldEntity.rename(newPath);
      final renamedStat = FileStat.statSync(newPath);
      _pushUndo(
        _UndoOperation.move(
          entries: <_UndoPathPair>[
            _UndoPathPair(fromPath: entry.path, toPath: newPath),
          ],
        ),
      );
      unawaited(
        _operationLogService.log(
          folderPath: parent,
          actor: 'user',
          action: 'move',
          targetPath: newPath,
          fromPath: entry.path,
          toPath: newPath,
          success: true,
        ),
      );
      final tabId = activeTab.id;
      final currentEntries = _entriesByTabId[tabId];
      if (currentEntries != null) {
        final nextEntries = List<FsEntry>.from(currentEntries);
        final index = nextEntries.indexWhere((item) => item.path == entry.path);
        if (index != -1) {
          nextEntries[index] = FsEntry(
            path: newPath,
            name: nextName,
            isDirectory: entry.isDirectory,
            createdAt: entry.createdAt,
            updatedAt: renamedStat.modified,
            size: renamedStat.size,
          );
          _sortEntries(nextEntries);
          _entriesByTabId[tabId] = nextEntries;
          _invalidateFilteredCache();
          notifyListeners();
        }
      }
    } catch (_) {
      unawaited(
        _operationLogService.log(
          folderPath: parent,
          actor: 'user',
          action: 'move',
          targetPath: entry.path,
          fromPath: entry.path,
          toPath: newPath,
          success: false,
          errorCode: 'rename_failed',
        ),
      );
      rethrow;
    }
  }

  Future<void> deleteEntry(FsEntry entry) async {
    await _movePathToTrash(entry.path);
    await loadEntriesForActiveTab();
  }

  Future<void> deletePaths(List<String> paths) async {
    for (final path in paths.toSet()) {
      try {
        await _movePathToTrash(path);
      } catch (_) {
        // Ignore individual failures, continue moving others.
      }
    }
    await loadEntriesForActiveTab();
  }

  Future<void> permanentlyDeleteEntry(FsEntry entry) async {
    await _deletePathPermanently(entry.path);
    await loadEntriesForActiveTab();
  }

  Future<void> permanentlyDeletePaths(List<String> paths) async {
    for (final path in paths.toSet()) {
      try {
        await _deletePathPermanently(path);
      } catch (_) {
        // Ignore individual failures, continue deleting others.
      }
    }
    await loadEntriesForActiveTab();
  }

  Future<void> createFolderInCurrentPath(String name) async {
    if (!isFolderTab) {
      return;
    }
    final targetPath = '${activeTab.currentPath}/$name';
    try {
      await Directory(targetPath).create(recursive: true);
      _pushUndo(_UndoOperation.deleteCreated(paths: <String>[targetPath]));
      unawaited(
        _operationLogService.log(
          folderPath: activeTab.currentPath,
          actor: 'user',
          action: 'mkdir',
          targetPath: targetPath,
          success: true,
        ),
      );
      await loadEntriesForActiveTab();
    } catch (_) {
      unawaited(
        _operationLogService.log(
          folderPath: activeTab.currentPath,
          actor: 'user',
          action: 'mkdir',
          targetPath: targetPath,
          success: false,
          errorCode: 'mkdir_failed',
        ),
      );
      rethrow;
    }
  }

  void setClipboard(List<String> paths, ClipboardAction action) {
    pendingClipboard = PendingClipboard(paths: paths, action: action);
    notifyListeners();
  }

  bool get hasPasteableClipboard {
    final clipboard = pendingClipboard;
    if (clipboard == null || !isFolderTab) {
      return false;
    }
    return clipboard.paths.any(
      (path) =>
          FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound,
    );
  }

  bool isPathPendingCut(String path) {
    final clipboard = pendingClipboard;
    if (clipboard == null || clipboard.action != ClipboardAction.cut) {
      return false;
    }
    return clipboard.paths.contains(path);
  }

  Future<int> undoLastOperation() async {
    if (_undoStack.isEmpty) {
      return 0;
    }

    final operation = _undoStack.removeLast();
    var affectedCount = 0;

    switch (operation.kind) {
      case _UndoOperationKind.deleteCreated:
        for (final path in operation.paths) {
          final type = FileSystemEntity.typeSync(path);
          if (type == FileSystemEntityType.notFound) {
            continue;
          }
          if (type == FileSystemEntityType.directory) {
            await Directory(path).delete(recursive: true);
          } else {
            await File(path).delete();
          }
          affectedCount += 1;
        }
        break;
      case _UndoOperationKind.move:
        for (final pair in operation.pathPairs) {
          final type = FileSystemEntity.typeSync(pair.toPath);
          if (type == FileSystemEntityType.notFound) {
            continue;
          }
          if (FileSystemEntity.typeSync(pair.fromPath) !=
              FileSystemEntityType.notFound) {
            continue;
          }
          if (type == FileSystemEntityType.directory) {
            await Directory(pair.toPath).rename(pair.fromPath);
          } else {
            await File(pair.toPath).rename(pair.fromPath);
          }
          affectedCount += 1;
        }
        break;
    }

    if (affectedCount > 0) {
      await loadEntriesForActiveTab();
      notifyListeners();
    }
    return affectedCount;
  }

  Future<int> pasteClipboardToCurrentDirectory() async {
    if (!isFolderTab) {
      return 0;
    }
    final clipboard = pendingClipboard;
    if (clipboard == null) {
      return 0;
    }

    final targetDirectoryPath = activeTab.currentPath;
    var affectedCount = 0;
    if (clipboard.action == ClipboardAction.cut) {
      affectedCount = await movePathsToDirectory(
        sourcePaths: clipboard.paths,
        targetDirectoryPath: targetDirectoryPath,
      );
      if (affectedCount > 0) {
        pendingClipboard = null;
        notifyListeners();
      }
      return affectedCount;
    }

    affectedCount = await copyPathsToDirectory(
      sourcePaths: clipboard.paths,
      targetDirectoryPath: targetDirectoryPath,
    );
    if (affectedCount > 0) {
      notifyListeners();
    }
    return affectedCount;
  }

  void openProperty(String? path) {
    isRightPanelOpen = true;
    activeRightTab = SidePanelTab.property;
    if (path != null) {
      propertyTargetPath = path;
    }
    notifyListeners();
  }

  void openPanelTab(SidePanelTab tab) {
    isRightPanelOpen = true;
    activeRightTab = tab;
    notifyListeners();
  }

  void closeRightPanel() {
    isRightPanelOpen = false;
    notifyListeners();
  }

  void setLeftPaneWidth(double width) {
    leftPaneWidth = width;
    notifyListeners();
  }

  void setRightPaneWidth(double width) {
    rightPaneWidth = width;
    notifyListeners();
  }

  void toggleShowHidden() {
    showHidden = !showHidden;
    notifyListeners();
  }

  List<String> quickAccessPaths() {
    final cached = _quickAccessPathsCache;
    if (cached != null) {
      return cached;
    }
    final candidates = <String>[
      userHomePath,
      '$userHomePath/Desktop',
      '$userHomePath/Documents',
      '$userHomePath/Downloads',
      '$userHomePath/Music',
      '$userHomePath/Pictures',
      '$userHomePath/Movies',
    ];
    final resolved = candidates
        .where((path) => Directory(path).existsSync())
        .toList(growable: false);
    _quickAccessPathsCache = resolved;
    return resolved;
  }

  List<String> externalVolumePaths() {
    final cached = _externalVolumePathsCache;
    final cachedAt = _externalVolumePathsCachedAt;
    if (cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < const Duration(seconds: 2)) {
      return cached;
    }

    final resolved = _resolveExternalVolumePaths();
    _externalVolumePathsCache = resolved;
    _externalVolumePathsCachedAt = DateTime.now();
    return resolved;
  }

  List<String> _resolveExternalVolumePaths() {
    if (Platform.isMacOS) {
      final volumesRoot = Directory('/Volumes');
      if (!volumesRoot.existsSync()) {
        return const <String>[];
      }
      final results = <String>[];
      for (final entity in volumesRoot.listSync(followLinks: false)) {
        if (entity is! Directory) {
          continue;
        }
        final path = entity.path;
        final name = folderName(path);
        if (name.isEmpty || name.startsWith('.')) {
          continue;
        }
        try {
          if (entity.resolveSymbolicLinksSync() == '/') {
            continue;
          }
        } catch (_) {
          // Ignore unresolved links and keep listing robust.
        }
        results.add(path);
      }
      results.sort((a, b) => folderName(a).compareTo(folderName(b)));
      return results.toList(growable: false);
    }

    if (Platform.isLinux) {
      final user =
          Platform.environment['USER'] ?? Platform.environment['LOGNAME'] ?? '';
      final roots = <String>[
        if (user.isNotEmpty) '/media/$user',
        if (user.isNotEmpty) '/run/media/$user',
      ];
      final results = <String>[];
      for (final root in roots) {
        final dir = Directory(root);
        if (!dir.existsSync()) {
          continue;
        }
        for (final entity in dir.listSync(followLinks: false)) {
          if (entity is Directory) {
            results.add(entity.path);
          }
        }
      }
      results.sort((a, b) => folderName(a).compareTo(folderName(b)));
      return results.toList(growable: false);
    }

    if (Platform.isWindows) {
      final systemDrive = (Platform.environment['SystemDrive'] ?? 'C:')
          .toUpperCase();
      final results = <String>[];
      for (var i = 68; i <= 90; i++) {
        final letter = String.fromCharCode(i);
        final drive = '$letter:';
        if (drive == systemDrive) {
          continue;
        }
        final root = '$drive\\';
        if (_directoryExistsSync(root)) {
          results.add(root);
        }
      }
      return results.toList(growable: false);
    }

    return const <String>[];
  }

  bool _directoryExistsSync(String path) {
    try {
      return Directory(path).existsSync();
    } on FileSystemException {
      // Unready drive letters (empty CD-ROM, disconnected share) throw on Windows.
      return false;
    }
  }

  Future<bool> ejectVolume(String path) async {
    if (!_directoryExistsSync(path)) {
      return false;
    }
    try {
      if (Platform.isMacOS) {
        final ejectResult = await Process.run('diskutil', <String>[
          'eject',
          path,
        ]);
        if (ejectResult.exitCode == 0) {
          notifyListeners();
          return true;
        }
        final unmountResult = await Process.run('diskutil', <String>[
          'unmount',
          path,
        ]);
        if (unmountResult.exitCode == 0) {
          notifyListeners();
          return true;
        }
        return false;
      }

      if (Platform.isLinux) {
        final result = await Process.run('gio', <String>['mount', '-u', path]);
        if (result.exitCode == 0) {
          notifyListeners();
          return true;
        }
        return false;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<int> movePathsToDirectory({
    required List<String> sourcePaths,
    required String targetDirectoryPath,
  }) async {
    final targetDirectory = Directory(targetDirectoryPath);
    if (!targetDirectory.existsSync()) {
      return 0;
    }

    var movedCount = 0;
    final movedPairs = <_UndoPathPair>[];
    for (final sourcePath in sourcePaths.toSet()) {
      final type = FileSystemEntity.typeSync(sourcePath);
      if (type == FileSystemEntityType.notFound) {
        continue;
      }
      if (sourcePath == targetDirectoryPath) {
        continue;
      }

      final isDir = type == FileSystemEntityType.directory;
      if (isDir && targetDirectoryPath.startsWith('$sourcePath/')) {
        continue;
      }

      final name = folderName(sourcePath);
      final destinationPath = _resolveAvailableDestinationPath(
        directoryPath: targetDirectoryPath,
        name: name,
        isDirectory: isDir,
      );

      try {
        if (isDir) {
          await Directory(sourcePath).rename(destinationPath);
        } else {
          await File(sourcePath).rename(destinationPath);
        }
        movedPairs.add(
          _UndoPathPair(fromPath: sourcePath, toPath: destinationPath),
        );
        unawaited(
          _operationLogService.log(
            folderPath: targetDirectoryPath,
            actor: 'user',
            action: 'move',
            targetPath: destinationPath,
            fromPath: sourcePath,
            toPath: destinationPath,
            success: true,
          ),
        );
        movedCount += 1;
      } catch (_) {
        unawaited(
          _operationLogService.log(
            folderPath: targetDirectoryPath,
            actor: 'user',
            action: 'move',
            targetPath: sourcePath,
            fromPath: sourcePath,
            toPath: destinationPath,
            success: false,
            errorCode: 'move_failed',
          ),
        );
        // Ignore single file failures and continue moving others.
      }
    }

    if (movedPairs.isNotEmpty) {
      _pushUndo(_UndoOperation.move(entries: movedPairs));
    }
    await loadEntriesForActiveTab();
    return movedCount;
  }

  Future<int> copyPathsToDirectory({
    required List<String> sourcePaths,
    required String targetDirectoryPath,
  }) async {
    final targetDirectory = Directory(targetDirectoryPath);
    if (!targetDirectory.existsSync()) {
      return 0;
    }

    var copiedCount = 0;
    final copiedPaths = <String>[];
    for (final sourcePath in sourcePaths.toSet()) {
      final type = FileSystemEntity.typeSync(sourcePath);
      if (type == FileSystemEntityType.notFound) {
        continue;
      }
      if (sourcePath == targetDirectoryPath) {
        continue;
      }

      final isDir = type == FileSystemEntityType.directory;
      if (isDir && targetDirectoryPath.startsWith('$sourcePath/')) {
        continue;
      }

      final name = folderName(sourcePath);
      final destinationPath = _resolveAvailableDestinationPath(
        directoryPath: targetDirectoryPath,
        name: name,
        isDirectory: isDir,
      );

      try {
        if (isDir) {
          await _copyDirectory(
            sourcePath: sourcePath,
            destinationPath: destinationPath,
          );
        } else {
          await File(sourcePath).copy(destinationPath);
        }
        copiedPaths.add(destinationPath);
        unawaited(
          _operationLogService.log(
            folderPath: targetDirectoryPath,
            actor: 'user',
            action: 'copy',
            targetPath: destinationPath,
            fromPath: sourcePath,
            toPath: destinationPath,
            success: true,
          ),
        );
        copiedCount += 1;
      } catch (_) {
        unawaited(
          _operationLogService.log(
            folderPath: targetDirectoryPath,
            actor: 'user',
            action: 'copy',
            targetPath: sourcePath,
            fromPath: sourcePath,
            toPath: destinationPath,
            success: false,
            errorCode: 'copy_failed',
          ),
        );
      }
    }

    if (copiedPaths.isNotEmpty) {
      _pushUndo(_UndoOperation.deleteCreated(paths: copiedPaths));
    }
    await loadEntriesForActiveTab();
    return copiedCount;
  }

  String _resolveAvailableDestinationPath({
    required String directoryPath,
    required String name,
    required bool isDirectory,
  }) {
    var candidate = '$directoryPath/$name';
    if (FileSystemEntity.typeSync(candidate) == FileSystemEntityType.notFound) {
      return candidate;
    }

    final dotIndex = name.lastIndexOf('.');
    final hasExtension =
        !isDirectory && dotIndex > 0 && dotIndex < name.length - 1;
    final base = hasExtension ? name.substring(0, dotIndex) : name;
    final ext = hasExtension ? name.substring(dotIndex) : '';

    var counter = 1;
    while (true) {
      final nextName = '$base ($counter)$ext';
      candidate = '$directoryPath/$nextName';
      if (FileSystemEntity.typeSync(candidate) ==
          FileSystemEntityType.notFound) {
        return candidate;
      }
      counter += 1;
    }
  }

  Future<void> _copyDirectory({
    required String sourcePath,
    required String destinationPath,
  }) async {
    final sourceDir = Directory(sourcePath);
    final destinationDir = Directory(destinationPath);
    await destinationDir.create(recursive: true);

    await for (final entity in sourceDir.list(recursive: false)) {
      final name = folderName(entity.path);
      final childDestinationPath = '$destinationPath/$name';
      if (entity is Directory) {
        await _copyDirectory(
          sourcePath: entity.path,
          destinationPath: childDestinationPath,
        );
      } else if (entity is File) {
        await entity.copy(childDestinationPath);
      } else if (entity is Link) {
        final target = await entity.target();
        await Link(childDestinationPath).create(target);
      }
    }
  }

  Future<void> _movePathToTrash(String sourcePath) async {
    final type = FileSystemEntity.typeSync(sourcePath);
    if (type == FileSystemEntityType.notFound) {
      return;
    }

    final parentPath = File(sourcePath).parent.path;

    try {
      final movedBySystemApi = await _movePathToTrashBySystemApi(
        sourcePath: sourcePath,
        type: type,
      );
      if (movedBySystemApi) {
        unawaited(
          _operationLogService.log(
            folderPath: parentPath,
            actor: 'user',
            action: 'delete',
            targetPath: sourcePath,
            fromPath: sourcePath,
            success: true,
          ),
        );
        return;
      }

      final trashPath = _trashDirectoryPath();
      final trashDir = Directory(trashPath);
      if (!trashDir.existsSync()) {
        trashDir.createSync(recursive: true);
      }

      final fileName = folderName(sourcePath);
      final targetPath = _resolveAvailableDestinationPath(
        directoryPath: trashPath,
        name: fileName,
        isDirectory: type == FileSystemEntityType.directory,
      );

      if (type == FileSystemEntityType.directory) {
        await Directory(sourcePath).rename(targetPath);
      } else {
        await File(sourcePath).rename(targetPath);
      }
      _pushUndo(
        _UndoOperation.move(
          entries: <_UndoPathPair>[
            _UndoPathPair(fromPath: sourcePath, toPath: targetPath),
          ],
        ),
      );
      unawaited(
        _operationLogService.log(
          folderPath: parentPath,
          actor: 'user',
          action: 'delete',
          targetPath: sourcePath,
          fromPath: sourcePath,
          toPath: targetPath,
          success: true,
        ),
      );
    } catch (_) {
      unawaited(
        _operationLogService.log(
          folderPath: parentPath,
          actor: 'user',
          action: 'delete',
          targetPath: sourcePath,
          fromPath: sourcePath,
          success: false,
          errorCode: 'delete_failed',
        ),
      );
      rethrow;
    }
  }

  Future<void> _deletePathPermanently(String sourcePath) async {
    final type = FileSystemEntity.typeSync(sourcePath);
    if (type == FileSystemEntityType.notFound) {
      return;
    }

    final parentPath = File(sourcePath).parent.path;
    try {
      if (type == FileSystemEntityType.directory) {
        await Directory(sourcePath).delete(recursive: true);
      } else {
        await File(sourcePath).delete();
      }
      unawaited(
        _operationLogService.log(
          folderPath: parentPath,
          actor: 'user',
          action: 'delete_permanent',
          targetPath: sourcePath,
          fromPath: sourcePath,
          success: true,
        ),
      );
    } catch (_) {
      unawaited(
        _operationLogService.log(
          folderPath: parentPath,
          actor: 'user',
          action: 'delete_permanent',
          targetPath: sourcePath,
          fromPath: sourcePath,
          success: false,
          errorCode: 'delete_permanent_failed',
        ),
      );
      rethrow;
    }
  }

  Future<bool> _movePathToTrashBySystemApi({
    required String sourcePath,
    required FileSystemEntityType type,
  }) async {
    try {
      if (Platform.isMacOS) {
        final escaped = sourcePath
            .replaceAll('\\', '\\\\')
            .replaceAll('"', '\\"');
        final result = await Process.run('osascript', <String>[
          '-e',
          'tell application "Finder" to delete POSIX file "$escaped"',
        ]);
        return result.exitCode == 0;
      }

      if (Platform.isLinux) {
        final result = await Process.run('gio', <String>['trash', sourcePath]);
        return result.exitCode == 0;
      }

      if (Platform.isWindows) {
        final escaped = sourcePath.replaceAll("'", "''");
        final script = type == FileSystemEntityType.directory
            ? r'''
Add-Type -AssemblyName Microsoft.VisualBasic
[Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory(
  'PATH',
  [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
  [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
)
'''
            : r'''
Add-Type -AssemblyName Microsoft.VisualBasic
[Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile(
  'PATH',
  [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
  [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
)
''';
        final result = await Process.run('powershell', <String>[
          '-NoProfile',
          '-Command',
          script.replaceFirst('PATH', escaped),
        ]);
        return result.exitCode == 0;
      }
    } catch (_) {
      // Fall back to directory-based trash move.
    }

    return false;
  }

  String _trashDirectoryPath() {
    final home = Platform.environment['HOME'] ?? userHomePath;
    if (Platform.isMacOS) {
      return '$home/.Trash';
    }
    if (Platform.isLinux) {
      return '$home/.local/share/Trash/files';
    }
    return '$home/.Trash';
  }

  void _pushUndo(_UndoOperation operation) {
    _undoStack.add(operation);
    if (_undoStack.length > 50) {
      _undoStack.removeAt(0);
    }
    notifyListeners();
  }

  void _closeTabAt(
    int index, {
    required bool trackForReopen,
    bool notify = true,
  }) {
    if (_tabs.length == 1 || index < 0 || index >= _tabs.length) {
      return;
    }
    final target = _tabs[index];
    _tabs.removeAt(index);
    _entriesByTabId.remove(target.id);
    _errorsByTabId.remove(target.id);
    _loadingByTabId.remove(target.id);
    if (trackForReopen) {
      _closedTabs.add(target);
    }
    if (_activeTabIndex >= _tabs.length) {
      _activeTabIndex = _tabs.length - 1;
    } else if (_activeTabIndex > index) {
      _activeTabIndex -= 1;
    } else if (_activeTabIndex == index) {
      _activeTabIndex = index.clamp(0, _tabs.length - 1).toInt();
    }
    _syncDirectoryWatch();
    if (notify) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _stopDirectoryWatch();
    super.dispose();
  }

  Future<void> _restoreFolderViewState({
    required String tabId,
    required String path,
  }) async {
    final tabIndex = _tabs.indexWhere((tab) => tab.id == tabId);
    if (tabIndex == -1) {
      return;
    }
    final tab = _tabs[tabIndex];
    if (tab.kind != ExplorerTabKind.folder) {
      return;
    }
    final snapshot = await _folderViewStateStore.read(path);
    if (snapshot == null) {
      tab.viewMode = FolderViewMode.list;
      tab.listSortColumn = FolderListSortColumn.name;
      tab.listSortAscending = true;
      return;
    }
    tab.viewMode = snapshot.viewMode;
    tab.listSortColumn = snapshot.listSortColumn;
    tab.listSortAscending = snapshot.listSortAscending;
  }

  Future<void> _persistFolderViewState(ExplorerTab tab) async {
    if (tab.kind != ExplorerTabKind.folder || tab.currentPath.isEmpty) {
      return;
    }
    await _folderViewStateStore.write(
      folderPath: tab.currentPath,
      snapshot: FolderViewStateSnapshot(
        viewMode: tab.viewMode,
        listSortColumn: tab.listSortColumn,
        listSortAscending: tab.listSortAscending,
      ),
    );
  }
}

enum _UndoOperationKind { deleteCreated, move }

class _UndoOperation {
  const _UndoOperation._({
    required this.kind,
    this.paths = const <String>[],
    this.pathPairs = const <_UndoPathPair>[],
  });

  const _UndoOperation.deleteCreated({required List<String> paths})
    : this._(kind: _UndoOperationKind.deleteCreated, paths: paths);

  const _UndoOperation.move({required List<_UndoPathPair> entries})
    : this._(kind: _UndoOperationKind.move, pathPairs: entries);

  final _UndoOperationKind kind;
  final List<String> paths;
  final List<_UndoPathPair> pathPairs;
}

class _UndoPathPair {
  const _UndoPathPair({required this.fromPath, required this.toPath});

  final String fromPath;
  final String toPath;
}
