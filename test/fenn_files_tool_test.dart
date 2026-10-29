import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:fenn_files/agent/fenn_files_tool.dart';
import 'package:fenn_files/services/file_open_service.dart';

void main() {
  late Directory tempDir;
  late String originalCwd;
  late FennFilesTool tool;

  test('pwd lazily initializes cwd before init', () async {
    final original = Directory.current.path;
    final temp = await Directory.systemTemp.createTemp('fenn-files-tool-lazy-');
    try {
      Directory.current = temp.path;
      final lazyTool = FennFilesTool();
      final result = await lazyTool.call('pwd', null);
      expect((result['cwd'] as String), endsWith('/${_nameOf(temp.path)}'));
    } finally {
      Directory.current = original;
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    }
  });

  test('pwd uses provided initial cwd', () async {
    final temp = await Directory.systemTemp.createTemp(
      'fenn-files-tool-initial-',
    );
    try {
      final initialTool = FennFilesTool(initialCwd: temp.path);
      final result = await initialTool.call('pwd', null);
      expect((result['cwd'] as String), endsWith('/${_nameOf(temp.path)}'));
    } finally {
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    }
  });

  test('write operations notify file change callback', () async {
    var refreshCount = 0;
    final temp = await Directory.systemTemp.createTemp(
      'fenn-files-tool-notify-',
    );
    final notifyingTool = FennFilesTool(
      initialCwd: temp.path,
      onFilesChanged: () async {
        refreshCount += 1;
      },
    );
    try {
      await notifyingTool.call('mkdir', <String, dynamic>{
        'path': 'notify-dir',
      });
      expect(refreshCount, 1);
    } finally {
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    }
  });

  test('open_file uses injected opener callback', () async {
    String? openedPath;
    final temp = await Directory.systemTemp.createTemp('fenn-files-tool-open-');
    final file = File('${temp.path}/note.txt');
    await file.writeAsString('note');
    final openTool = FennFilesTool(
      initialCwd: temp.path,
      onOpenPath: (path) async {
        openedPath = path;
        return true;
      },
    );

    try {
      final result = await openTool.call('open_file', <String, dynamic>{
        'path': 'note.txt',
      });
      expect(result['opened'], true);
      expect(openedPath, file.path);
    } finally {
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    }
  });

  test('tool open path routes directories to app opener', () async {
    String? openedDirectoryPath;
    var fileOpenCalled = false;
    final temp = await Directory.systemTemp.createTemp(
      'fenn-files-tool-open-dir-',
    );
    final folder = Directory('${temp.path}/folder')..createSync();

    try {
      final opened = await FileOpenService.openPathForTool(
        path: folder.path,
        openDirectoryInApp: (path) async {
          openedDirectoryPath = path;
          return true;
        },
        openFilePath: (path) async {
          fileOpenCalled = true;
          return true;
        },
      );

      expect(opened, true);
      expect(openedDirectoryPath, folder.path);
      expect(fileOpenCalled, false);
    } finally {
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    }
  });

  test('tool open path routes files to file opener', () async {
    String? openedFilePath;
    var directoryOpenCalled = false;
    final temp = await Directory.systemTemp.createTemp(
      'fenn-files-tool-open-file-route-',
    );
    final file = File('${temp.path}/note.txt');
    await file.writeAsString('note');

    try {
      final opened = await FileOpenService.openPathForTool(
        path: file.path,
        openDirectoryInApp: (path) async {
          directoryOpenCalled = true;
          return true;
        },
        openFilePath: (path) async {
          openedFilePath = path;
          return true;
        },
      );

      expect(opened, true);
      expect(openedFilePath, file.path);
      expect(directoryOpenCalled, false);
    } finally {
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    }
  });

  test('open_with uses injected app opener callback', () async {
    String? openedPath;
    String? openedAppPath;
    final temp = await Directory.systemTemp.createTemp(
      'fenn-files-tool-open-with-',
    );
    final file = File('${temp.path}/note.txt');
    await file.writeAsString('note');
    final openTool = FennFilesTool(
      initialCwd: temp.path,
      onOpenWithPath: ({required path, required appPath}) async {
        openedPath = path;
        openedAppPath = appPath;
        return true;
      },
    );

    try {
      final result = await openTool.call('open_with', <String, dynamic>{
        'path': 'note.txt',
        'app_path': '/Applications/TextEdit.app',
      });
      expect(result['opened'], true);
      expect(openedPath, file.path);
      expect(openedAppPath, '/Applications/TextEdit.app');
    } finally {
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    }
  });

  test(
    'list_open_with_apps returns available apps with default marker',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'fenn-files-tool-list-open-with-',
      );
      final file = File('${temp.path}/note.txt');
      await file.writeAsString('note');
      final toolWithApps = FennFilesTool(
        initialCwd: temp.path,
        onListOpenWithApps: (path) async {
          expect(path, file.path);
          return <OpenWithApp>[
            const OpenWithApp(
              name: 'TextEdit',
              path: '/Applications/TextEdit.app',
              version: '1.0',
              isDefault: true,
            ),
            const OpenWithApp(
              name: 'VS Code',
              path: '/Applications/Visual Studio Code.app',
            ),
          ];
        },
      );

      try {
        final result = await toolWithApps.call(
          'list_open_with_apps',
          <String, dynamic>{'path': 'note.txt'},
        );
        final apps = (result['apps'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        expect(apps, hasLength(2));
        expect(apps.first['name'], 'TextEdit');
        expect(apps.first['is_default'], true);
        expect(apps.last['name'], 'VS Code');
      } finally {
        if (temp.existsSync()) {
          await temp.delete(recursive: true);
        }
      }
    },
  );

  test('open_in_terminal uses injected terminal opener callback', () async {
    String? openedDirectoryPath;
    String? openedAppPath;
    final temp = await Directory.systemTemp.createTemp(
      'fenn-files-tool-open-terminal-',
    );
    final openTool = FennFilesTool(
      initialCwd: temp.path,
      onOpenDirectoryInTerminal:
          ({required directoryPath, required appPath}) async {
            openedDirectoryPath = directoryPath;
            openedAppPath = appPath;
            return true;
          },
    );

    try {
      final result = await openTool.call('open_in_terminal', <String, dynamic>{
        'directory_path': '.',
        'app_path': '/Applications/iTerm.app',
      });
      expect(result['opened'], true);
      expect(_normalizePath(openedDirectoryPath!), _normalizePath(temp.path));
      expect(openedAppPath, '/Applications/iTerm.app');
    } finally {
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    }
  });

  setUp(() async {
    originalCwd = Directory.current.path;
    tempDir = await Directory.systemTemp.createTemp('fenn-files-tool-test-');
    Directory.current = tempDir.path;
    tool = FennFilesTool();
    await tool.init();

    await Directory('${tempDir.path}/docs').create();
    await Directory('${tempDir.path}/docs/nested').create();
    await Directory('${tempDir.path}/.hidden_dir').create();
    await File('${tempDir.path}/alpha.txt').writeAsString('alpha');
    await File('${tempDir.path}/large.bin').writeAsString('0123456789abcdef');
    await File('${tempDir.path}/docs/readme.md').writeAsString('readme');
    await File('${tempDir.path}/docs/nested/deep.txt').writeAsString('deep');
    await File(
      '${tempDir.path}/docs/nested/big.log',
    ).writeAsString('abcdefghijklmnopqrstuvwxyz');
    await File('${tempDir.path}/.secret').writeAsString('secret');
  });

  tearDown(() async {
    Directory.current = originalCwd;
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('pwd and cd update tool working directory', () async {
    final folderName = _nameOf(tempDir.path);
    final pwd = await tool.call('pwd', null);
    expect((pwd['cwd'] as String), endsWith('/$folderName'));

    final result = await tool.call('cd', <String, dynamic>{'path': 'docs'});
    expect((result['cwd'] as String), endsWith('/$folderName/docs'));
    final nextPwd = await tool.call('pwd', null);
    expect((nextPwd['cwd'] as String), endsWith('/$folderName/docs'));
  });

  test('cd invokes onNavigateToDirectory when provided', () async {
    final navigatedPaths = <String>[];
    final navigatingTool = FennFilesTool(
      initialCwd: tempDir.path,
      onNavigateToDirectory: (path) async {
        navigatedPaths.add(path);
        return true;
      },
    );
    await navigatingTool.init();

    await navigatingTool.call('cd', <String, dynamic>{'path': 'docs'});

    expect(navigatedPaths, hasLength(1));
    expect(navigatedPaths.single, endsWith('/${_nameOf(tempDir.path)}/docs'));
    await navigatingTool.dispose();
  });

  test('setWorkingDirectory syncs cwd from explorer state', () async {
    tool.setWorkingDirectory('${tempDir.path}/docs');
    final pwd = await tool.call('pwd', null);
    expect((pwd['cwd'] as String), endsWith('/${_nameOf(tempDir.path)}/docs'));
  });

  test('cp copies file into target directory', () async {
    final result = await tool.call('cp', <String, dynamic>{
      'source_path': 'alpha.txt',
      'destination_path': 'docs',
    });

    expect(result['success'], true);
    expect(File('${tempDir.path}/docs/alpha.txt').existsSync(), isTrue);
    expect(File('${tempDir.path}/docs/alpha.txt').readAsStringSync(), 'alpha');
    expect(File('${tempDir.path}/alpha.txt').existsSync(), isTrue);
  });

  test('mv renames file to explicit target path', () async {
    final result = await tool.call('mv', <String, dynamic>{
      'source_path': 'alpha.txt',
      'destination_path': 'docs/renamed.txt',
    });

    expect(result['success'], true);
    expect(File('${tempDir.path}/alpha.txt').existsSync(), isFalse);
    expect(File('${tempDir.path}/docs/renamed.txt').existsSync(), isTrue);
  });

  test('rm moves file to trash semantics', () async {
    final result = await tool.call('rm', <String, dynamic>{
      'path': 'alpha.txt',
    });

    expect(result['success'], true);
    expect(File('${tempDir.path}/alpha.txt').existsSync(), isFalse);
    expect(result['trashed_path'], isNotEmpty);
  });

  test('create_file creates an empty file and parent directories', () async {
    final result = await tool.call('create_file', <String, dynamic>{
      'path': 'projects/notes/todo.txt',
    });

    final file = File('${tempDir.path}/projects/notes/todo.txt');
    expect(result['created'], true);
    expect(file.existsSync(), isTrue);
    expect(file.readAsStringSync(), isEmpty);
  });

  test('create_file rejects an existing path', () async {
    final result = await tool.call('create_file', <String, dynamic>{
      'path': 'alpha.txt',
    });

    expect(result['error'], isNotNull);
    expect(File('${tempDir.path}/alpha.txt').readAsStringSync(), 'alpha');
  });

  test('mkdir creates nested directories', () async {
    final result = await tool.call('mkdir', <String, dynamic>{
      'path': 'projects/demo',
      'recursive': true,
    });

    expect(result['created'], true);
    expect(Directory('${tempDir.path}/projects/demo').existsSync(), isTrue);
  });

  test('read_file returns text content', () async {
    final result = await tool.call('read_file', <String, dynamic>{
      'path': 'docs/readme.md',
    });

    expect(result['content'], 'readme');
    expect(result['truncated'], false);
  });

  test('find recursively matches by substring', () async {
    final result = await tool.call('find', <String, dynamic>{
      'path': '.',
      'name_contains': 'deep',
    });

    final entries = (result['entries'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(
      entries.any((entry) => entry['relative_path'] == 'docs/nested/deep.txt'),
      isTrue,
    );
    expect(entries.every((entry) => !entry.containsKey('path')), isTrue);
  });

  test('glob matches recursive markdown files', () async {
    final result = await tool.call('glob', <String, dynamic>{
      'path': '.',
      'pattern': '**/*.md',
    });

    final entries = (result['entries'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(
      entries.any((entry) => entry['relative_path'] == 'docs/readme.md'),
      isTrue,
    );
  });

  test('cp_many copies multiple files into target directory', () async {
    final result = await tool.call('cp_many', <String, dynamic>{
      'source_paths': <String>['alpha.txt', 'docs/readme.md'],
      'destination_path': 'projects',
    });

    expect(result['success'], true);
    expect(File('${tempDir.path}/projects/alpha.txt').existsSync(), isTrue);
    expect(File('${tempDir.path}/projects/readme.md').existsSync(), isTrue);
  });

  test('mv_many moves multiple files into target directory', () async {
    await Directory('${tempDir.path}/projects').create();
    final result = await tool.call('mv_many', <String, dynamic>{
      'source_paths': <String>['alpha.txt', 'docs/readme.md'],
      'destination_path': 'projects',
    });

    expect(result['success'], true);
    expect(File('${tempDir.path}/alpha.txt').existsSync(), isFalse);
    expect(File('${tempDir.path}/docs/readme.md').existsSync(), isFalse);
    expect(File('${tempDir.path}/projects/alpha.txt').existsSync(), isTrue);
    expect(File('${tempDir.path}/projects/readme.md').existsSync(), isTrue);
  });

  test('rm_many removes multiple files from original locations', () async {
    final result = await tool.call('rm_many', <String, dynamic>{
      'paths': <String>['alpha.txt', 'docs/readme.md'],
    });

    expect(result['success'], true);
    expect(File('${tempDir.path}/alpha.txt').existsSync(), isFalse);
    expect(File('${tempDir.path}/docs/readme.md').existsSync(), isFalse);
  });

  test('ls respects hidden filter and target path', () async {
    final hiddenOff = await tool.call('ls', null);
    final hiddenOffNames = (hiddenOff['entries'] as List<dynamic>)
        .map((entry) => (entry as Map<String, dynamic>)['relative_path'])
        .toList();

    expect(hiddenOffNames, containsAll(<String>['docs', 'alpha.txt']));
    expect(hiddenOffNames, isNot(contains('.secret')));
    expect(
      (hiddenOff['entries'] as List<dynamic>).every(
        (entry) => !(entry as Map<String, dynamic>).containsKey('depth'),
      ),
      isTrue,
    );

    final hiddenOn = await tool.call('ls', <String, dynamic>{
      'show_hidden': true,
    });
    final hiddenOnNames = (hiddenOn['entries'] as List<dynamic>)
        .map((entry) => (entry as Map<String, dynamic>)['relative_path'])
        .toList();
    expect(hiddenOnNames, contains('.secret'));
    expect(hiddenOnNames, contains('.hidden_dir'));
  });

  test('ls supports all metadata and top_k sorted by size', () async {
    final result = await tool.call('ls', <String, dynamic>{
      'all': true,
      'sort_by': 'size',
      'sort_order': 'desc',
      'top_k': 2,
    });

    final entries = (result['entries'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(entries, hasLength(2));
    expect(entries.first['relative_path'], 'large.bin');
    expect(entries.first['bytes'], 16);
    expect(entries.first['mtime'], isNotNull);
    expect(entries.first.containsKey('ext'), isFalse);
    expect(entries.every((entry) => !entry.containsKey('depth')), isTrue);
    expect(result['sort_by'], 'size');
    expect(result['sort_order'], 'desc');
    expect(result['top_k'], 2);
  });

  test('ls supports recursive size ranking', () async {
    final result = await tool.call('ls', <String, dynamic>{
      'all': true,
      'recursive': true,
      'sort_by': 'size',
      'sort_order': 'desc',
      'top_k': 1,
    });

    final entries = (result['entries'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(entries, hasLength(1));
    expect(entries.first['relative_path'], 'docs/nested/big.log');
    expect(entries.first.containsKey('path'), isFalse);
    expect(entries.first['bytes'], 26);
    expect(entries.first.containsKey('is_dir'), isFalse);
  });

  test(
    'recursive size sort scans beyond default max_entries before ranking',
    () async {
      final bulkDir = Directory('${tempDir.path}/bulk');
      await bulkDir.create();
      for (var i = 0; i < 220; i += 1) {
        await File('${bulkDir.path}/file_$i.txt').writeAsString('x');
      }
      await Directory('${tempDir.path}/late/nested').create(recursive: true);
      await File(
        '${tempDir.path}/late/nested/huge.bin',
      ).writeAsString(List<String>.filled(5000, 'a').join());

      final result = await tool.call('ls', <String, dynamic>{
        'path': '.',
        'recursive': true,
        'sort_by': 'size',
        'sort_order': 'desc',
        'top_k': 1,
      });

      final entries = (result['entries'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(entries, hasLength(1));
      expect(entries.first['relative_path'], 'late/nested/huge.bin');
      expect(entries.first['bytes'], 5000);
    },
  );

  test('ls can include absolute path when requested', () async {
    final result = await tool.call('ls', <String, dynamic>{
      'all': true,
      'top_k': 1,
      'absolute_path': true,
    });

    final entries = (result['entries'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(entries, hasLength(1));
    expect(entries.first['path'], isNotNull);
  });

  test('absolute path query omits relative_path and returns path', () async {
    final result = await tool.call('ls', <String, dynamic>{
      'path': tempDir.path,
      'top_k': 1,
    });

    final entries = (result['entries'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(entries, hasLength(1));
    expect(entries.first.containsKey('relative_path'), isFalse);
    expect(entries.first['path'], isNotNull);
  });

  test('tree returns nested entries as compact paths', () async {
    final result = await tool.call('tree', <String, dynamic>{
      'path': 'docs',
      'max_depth': 2,
    });

    final entries = (result['entries'] as List<dynamic>).cast<String>();
    expect(entries, contains('readme.md'));
    expect(entries, contains('nested/deep.txt'));
    expect(entries, contains('nested/'));
  });

  test('file_stat returns metadata for file', () async {
    final result = await tool.call('file_stat', <String, dynamic>{
      'path': 'alpha.txt',
    });

    expect((result['path'] as String).endsWith('/alpha.txt'), isTrue);
    expect(result.containsKey('is_dir'), isFalse);
    expect(result['bytes'], 5);
    expect(DateTime.parse(result['mtime'] as String).isUtc, isTrue);
  });
}

String _nameOf(String path) {
  final normalized = path.replaceAll('\\', '/');
  final index = normalized.lastIndexOf('/');
  return index >= 0 ? normalized.substring(index + 1) : normalized;
}

String _normalizePath(String path) {
  final normalized = path.replaceAll('\\', '/');
  return normalized.endsWith('/') && normalized.length > 1
      ? normalized.substring(0, normalized.length - 1)
      : normalized;
}
