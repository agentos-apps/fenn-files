class FsEntry {
  const FsEntry({
    required this.path,
    required this.name,
    required this.isDirectory,
    required this.createdAt,
    required this.updatedAt,
    required this.size,
  });

  final String path;
  final String name;
  final bool isDirectory;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int size;
}
