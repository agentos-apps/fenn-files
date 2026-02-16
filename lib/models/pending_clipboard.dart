import 'enums.dart';

class PendingClipboard {
  const PendingClipboard({required this.paths, required this.action});

  final List<String> paths;
  final ClipboardAction action;
}
