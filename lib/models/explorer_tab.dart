import 'enums.dart';

class ExplorerTab {
  ExplorerTab.folder({required this.title, required String path})
    : id = 'folder-${DateTime.now().microsecondsSinceEpoch}',
      kind = ExplorerTabKind.folder,
      history = <String>[path],
      historyIndex = 0,
      filter = '',
      viewMode = FolderViewMode.list,
      listSortColumn = FolderListSortColumn.name,
      listSortAscending = true;

  ExplorerTab.settings({required this.title})
    : id = 'settings',
      kind = ExplorerTabKind.settings,
      history = const <String>[],
      historyIndex = 0,
      filter = '',
      viewMode = FolderViewMode.list,
      listSortColumn = FolderListSortColumn.name,
      listSortAscending = true;

  final String id;
  final ExplorerTabKind kind;
  String title;
  final List<String> history;
  int historyIndex;
  String filter;
  FolderViewMode viewMode;
  FolderListSortColumn listSortColumn;
  bool listSortAscending;

  String get currentPath {
    if (history.isEmpty) {
      return '';
    }
    return history[historyIndex];
  }

  bool get canGoBack => historyIndex > 0;
  bool get canGoForward => historyIndex < history.length - 1;

  void navigateTo(String path) {
    if (history.isEmpty || currentPath == path) {
      return;
    }
    if (historyIndex < history.length - 1) {
      history.removeRange(historyIndex + 1, history.length);
    }
    history.add(path);
    historyIndex = history.length - 1;
  }

  void back() {
    if (canGoBack) {
      historyIndex -= 1;
    }
  }

  void forward() {
    if (canGoForward) {
      historyIndex += 1;
    }
  }
}
