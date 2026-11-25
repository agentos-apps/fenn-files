import 'dart:io';

import 'package:path/path.dart' as p;

/// Locates the bundled `opentool` CLI for the embedded terminal.
///
/// Debug launches keep the binary beside the source tree. The desktop package
/// copies Fenn out of AgentOS and starts it with `open`, so the CLI has to be
/// found inside AgentOS Desktop.app as well.
class OpentoolCliLocator {
  const OpentoolCliLocator({
    this.executablePath,
    this.currentDirectory,
    this.environment,
    this.homeDirectory,
    this.platformInfo,
    this.hostAppBundles = const [],
    this.discoverHostAppBundles = true,
  });

  static const String hostBundleId =
      'com.litevar.agentos.desktop.agentosDesktop';
  static const String hostAppName = 'AgentOS Desktop.app';

  final String? executablePath;
  final String? currentDirectory;
  final Map<String, String>? environment;
  final String? homeDirectory;
  final String? platformInfo;
  final List<String> hostAppBundles;
  final bool discoverHostAppBundles;

  Future<String?> find() async {
    final resolvedPlatform = platformInfo ?? detectPlatform();
    if (resolvedPlatform == null) {
      return null;
    }

    final binaryName = Platform.isWindows ? 'opentool.exe' : 'opentool';
    final env = environment ?? Platform.environment;
    final bundles = <String>[
      ...hostAppBundles,
      if (discoverHostAppBundles) ...await _discoverHostAppBundles(env),
    ];
    final candidates = candidatePaths(
      executablePath: executablePath ?? Platform.resolvedExecutable,
      currentDirectory: currentDirectory ?? Directory.current.path,
      environment: env,
      homeDirectory:
          homeDirectory ?? env['HOME'] ?? env['USERPROFILE'] ?? '',
      platformInfo: resolvedPlatform,
      binaryName: binaryName,
      hostAppBundles: bundles,
      windowsPath: Platform.isWindows,
    );

    for (final candidate in candidates) {
      final file = File(candidate);
      if (!await file.exists()) {
        continue;
      }
      if (!Platform.isWindows) {
        try {
          await Process.run('chmod', ['+x', file.path]);
        } catch (_) {}
      }
      return file.path;
    }
    return null;
  }

  static String? detectPlatform() {
    final String os;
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

  static List<String> candidatePaths({
    required String executablePath,
    required String currentDirectory,
    required Map<String, String> environment,
    required String homeDirectory,
    required String platformInfo,
    required String binaryName,
    required List<String> hostAppBundles,
    required bool windowsPath,
  }) {
    final separator = windowsPath ? ';' : ':';
    final executableDir = p.dirname(executablePath);
    final ordered = <String>[];

    final pathValue = environment['PATH'];
    if (pathValue != null) {
      for (final directory in pathValue.split(separator)) {
        if (directory.isEmpty) {
          continue;
        }
        ordered.add(p.join(directory, binaryName));
      }
    }

    ordered.add(
      p.join(executableDir, 'bin', 'opentool-cli', platformInfo, binaryName),
    );
    ordered.add(
      p.join(
        executableDir,
        'data',
        'bin',
        'opentool-cli',
        platformInfo,
        binaryName,
      ),
    );
    ordered.add(
      p.join(
        executableDir,
        '..',
        'Resources',
        'bin',
        'opentool-cli',
        platformInfo,
        binaryName,
      ),
    );

    // Host .app root is 9 steps above Contents/MacOS; 10 covers that layout.
    var ancestor = executableDir;
    for (var depth = 0; depth < 10; depth++) {
      _addCliLayouts(ordered, ancestor, platformInfo, binaryName);
      final parent = p.dirname(ancestor);
      if (parent == ancestor) {
        break;
      }
      ancestor = parent;
    }

    for (final bundle in hostAppBundles) {
      if (bundle.isEmpty) {
        continue;
      }
      _addCliLayouts(ordered, bundle, platformInfo, binaryName);
      ordered.add(
        p.join(
          bundle,
          'Contents',
          'Resources',
          'bin',
          'opentool-cli',
          platformInfo,
          binaryName,
        ),
      );
    }

    if (!windowsPath) {
      ordered.add(
        p.join(
          '/Applications',
          hostAppName,
          'Contents',
          'Resources',
          'bin',
          'opentool-cli',
          platformInfo,
          binaryName,
        ),
      );
      if (homeDirectory.isNotEmpty) {
        ordered.add(
          p.join(
            homeDirectory,
            'Applications',
            hostAppName,
            'Contents',
            'Resources',
            'bin',
            'opentool-cli',
            platformInfo,
            binaryName,
          ),
        );
      }
    }

    for (final relative in [
      p.join('assets', 'bin', 'opentool-cli', platformInfo, binaryName),
      p.join('..', 'assets', 'bin', 'opentool-cli', platformInfo, binaryName),
      p.join(
        '..',
        'agentos-desktop',
        'assets',
        'bin',
        'opentool-cli',
        platformInfo,
        binaryName,
      ),
    ]) {
      ordered.add(p.normalize(p.join(currentDirectory, relative)));
    }

    final seen = <String>{};
    final unique = <String>[];
    for (final candidate in ordered) {
      final normalized = p.normalize(candidate);
      if (seen.add(normalized)) {
        unique.add(normalized);
      }
    }
    return unique;
  }

  static void _addCliLayouts(
    List<String> ordered,
    String root,
    String platformInfo,
    String binaryName,
  ) {
    ordered.add(p.join(root, 'opentool-cli', platformInfo, binaryName));
    ordered.add(p.join(root, 'bin', 'opentool-cli', platformInfo, binaryName));
    ordered.add(
      p.join(root, 'data', 'bin', 'opentool-cli', platformInfo, binaryName),
    );
    ordered.add(
      p.join(
        root,
        'Resources',
        'bin',
        'opentool-cli',
        platformInfo,
        binaryName,
      ),
    );
    ordered.add(
      p.join(
        root,
        'Contents',
        'Resources',
        'bin',
        'opentool-cli',
        platformInfo,
        binaryName,
      ),
    );
  }

  static Future<List<String>> _discoverHostAppBundles(
    Map<String, String> environment,
  ) async {
    final bundles = <String>[];
    if (Platform.isMacOS) {
      bundles.addAll(await _runningMacAppBundles());
      try {
        final result = await Process.run('mdfind', [
          'kMDItemCFBundleIdentifier == "$hostBundleId"',
        ]);
        if (result.exitCode == 0) {
          bundles.addAll(
            (result.stdout as String)
                .split('\n')
                .map((line) => line.trim())
                .where((line) => line.endsWith('.app')),
          );
        }
      } catch (_) {}
    }

    final home = environment['HOME'] ?? environment['USERPROFILE'] ?? '';
    if (Platform.isMacOS) {
      bundles.add(p.join('/Applications', hostAppName));
      if (home.isNotEmpty) {
        bundles.add(p.join(home, 'Applications', hostAppName));
      }
    }

    bundles.sort((a, b) {
      final aHost = p.basename(a) == hostAppName;
      final bHost = p.basename(b) == hostAppName;
      if (aHost == bHost) {
        return 0;
      }
      return aHost ? -1 : 1;
    });
    return bundles;
  }

  static Future<List<String>> _runningMacAppBundles() async {
    try {
      final result = await Process.run('ps', ['-axo', 'command=']);
      if (result.exitCode != 0) {
        return const [];
      }
      final pattern = RegExp(r'(/.*\.app)/Contents/MacOS/');
      final bundles = <String>[];
      for (final line in (result.stdout as String).split('\n')) {
        final match = pattern.firstMatch(line);
        if (match == null) {
          continue;
        }
        bundles.add(match.group(1)!);
      }
      return bundles;
    } catch (_) {
      return const [];
    }
  }
}
