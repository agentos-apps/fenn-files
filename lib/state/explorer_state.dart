import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/enums.dart';
import '../models/explorer_tab.dart';
import '../models/fs_entry.dart';
import '../models/pending_clipboard.dart';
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
  }) : _folderIndexService = folderIndexService ?? FolderIndexService(),
       _operationLogService = operationLogService ?? OperationLogService() {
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

  final List<ExplorerTab> _tabs = <ExplorerTab>[];
  final List<ExplorerTab> _closedTabs = <ExplorerTab>[];
  final Map<String, List<FsEntry>> _entriesByTabId = <String, List<FsEntry>>{};
  final Map<String, String?> _errorsByTabId = <String, String?>{};
  final Map<String, bool> _loadingByTabId = <String, bool>{};
  List<String>? _quickAccessPathsCache;
  List<String>? _externalVolumePathsCache;
  DateTime? _externalVolumePathsCachedAt;
  String? _filteredCacheTabId;
  bool? _filteredCacheShowHidden;
  String? _filteredCacheFilter;
  List<FsEntry>? _filteredCacheSource;
  List<FsEntry>? _filteredCacheResult;

  int _activeTabIndex = 0;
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

  bool get isFolderTab => activeTab.kind == ExplorerTabKind.folder;

  String folderName(String path) {
    final normalized = path.replaceAll('\\\\', '/');
    final parts = normalized
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return path;
    }
    return parts.last;
  }

  Future<void> loadEntriesForActiveTab() async {
    final tab = activeTab;
    if (tab.kind != ExplorerTabKind.folder) {
      return;
    }
    await loadEntries(tab.id, tab.currentPath);
  }

  Future<void> loadEntries(String tabId, String path) async {
    _loadingByTabId[tabId] = true;
    _errorsByTabId[tabId] = null;
    notifyListeners();

    try {
      final directory = Directory(path);
      final exists = await directory.exists();
      if (!exists) {
        _entriesByTabId[tabId] = const <FsEntry>[];
        _errorsByTabId[tabId] = 'not_found';
        _loadingByTabId[tabId] = false;
        notifyListeners();
        return;
      }

      final entities = directory.listSync(followLinks: false);
      final nativeDatesByPath = await FileMetadataService.datesForPaths(
        entities.map((entity) => entity.path).toList(growable: false),
      );
      final entries = <FsEntry>[];
      for (final entity in entities) {
        try {
          final stat = entity.statSync();
          final nativeDates = nativeDatesByPath[entity.path];
          entries.add(
            FsEntry(
              path: entity.path,
              name: folderName(entity.path),
              isDirectory: stat.type == FileSystemEntityType.directory,
              createdAt:
                  nativeDates?.createdAt ??
                  nativeDates?.dateAddedAt ??
                  stat.changed,
              updatedAt: stat.modified,
              size: stat.size,
            ),
          );
        } catch (_) {
          // Ignore inaccessible entities.
        }
      }

      entries.sort((a, b) {
        if (a.isDirectory != b.isDirectory) {
          return a.isDirectory ? -1 : 1;
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

      _entriesByTabId[tabId] = entries;
      _errorsByTabId[tabId] = null;
      _loadingByTabId[tabId] = false;
      notifyListeners();
      unawaited(
        _folderIndexService.indexFolder(folderPath: path, entries: entries),
      );
    } catch (_) {
      _entriesByTabId[tabId] = const <FsEntry>[];
      _errorsByTabId[tabId] = 'error';
      _loadingByTabId[tabId] = false;
      notifyListeners();
    }
  }

  void selectTab(int index) {
    if (index < 0 || index >= _tabs.length) {
      return;
    }
    _activeTabIndex = index;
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

  Future<bool> openFolderInCurrentTab(String path) async {
    final tab = activeTab;
    if (tab.kind != ExplorerTabKind.folder) {
      return false;
    }
    if (!Directory(path).existsSync()) {
      return false;
    }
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
    tab.forward();
    tab.title = folderName(tab.currentPath);
    notifyListeners();
    await loadEntries(tab.id, tab.currentPath);
  }

  void setViewMode(FolderViewMode mode) {
    if (!isFolderTab) {
      return;
    }
    activeTab.viewMode = mode;
    notifyListeners();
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

  Future<void> renameEntry(FsEntry entry, String nextName) async {
    final oldEntity =
        FileSystemEntity.typeSync(entry.path) == FileSystemEntityType.directory
        ? Directory(entry.path)
        : File(entry.path);
    final parent = File(entry.path).parent.path;
    final newPath = '$parent/$nextName';
    try {
      await oldEntity.rename(newPath);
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
      await loadEntriesForActiveTab();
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
        if (Directory(root).existsSync()) {
          results.add(root);
        }
      }
      return results.toList(growable: false);
    }

    return const <String>[];
  }

  Future<bool> ejectVolume(String path) async {
    if (!Directory(path).existsSync()) {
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

    await loadEntriesForActiveTab();
    return movedCount;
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
    if (notify) {
      notifyListeners();
    }
  }
}
