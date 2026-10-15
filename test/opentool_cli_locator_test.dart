import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:fenn_files/services/opentool_cli_locator.dart';

void main() {
  const platformInfo = 'darwin-arm64';

  test('finds opentool inside the installed AgentOS Desktop bundle', () async {
    final root = await Directory.systemTemp.createTemp('fenn-opentool-host-');
    try {
      final cli = File(
        p.join(
          root.path,
          'AgentOS Desktop.app',
          'Contents',
          'Resources',
          'bin',
          'opentool-cli',
          platformInfo,
          'opentool',
        ),
      );
      await cli.parent.create(recursive: true);
      await cli.writeAsString('#!/bin/sh\n');

      final fennExecutable = p.join(
        root.path,
        'Application Support',
        'com.litevar.agentos',
        'app',
        'fenn-files',
        platformInfo,
        'Fenn.app',
        'Contents',
        'MacOS',
        'Fenn',
      );
      await File(fennExecutable).parent.create(recursive: true);
      await File(fennExecutable).writeAsString('');

      final found = await OpentoolCliLocator(
        executablePath: fennExecutable,
        currentDirectory: root.path,
        environment: const {'PATH': '', 'HOME': '/Users/nobody'},
        homeDirectory: '/Users/nobody',
        platformInfo: platformInfo,
        hostAppBundles: [p.join(root.path, 'AgentOS Desktop.app')],
        discoverHostAppBundles: false,
      ).find();

      expect(found, cli.path);
    } finally {
      await root.delete(recursive: true);
    }
  });

  test('finds opentool beside Fenn while it still lives in the host bundle', () async {
    final root = await Directory.systemTemp.createTemp('fenn-opentool-sibling-');
    try {
      final cli = File(
        p.join(
          root.path,
          'Contents',
          'Resources',
          'bin',
          'opentool-cli',
          platformInfo,
          'opentool',
        ),
      );
      await cli.parent.create(recursive: true);
      await cli.writeAsString('#!/bin/sh\n');

      final fennExecutable = p.join(
        root.path,
        'Contents',
        'Resources',
        'bin',
        'bundled_apps',
        'fenn-files',
        platformInfo,
        'Fenn.app',
        'Contents',
        'MacOS',
        'Fenn',
      );
      await File(fennExecutable).parent.create(recursive: true);
      await File(fennExecutable).writeAsString('');

      final found = await OpentoolCliLocator(
        executablePath: fennExecutable,
        currentDirectory: '/tmp',
        environment: const {'PATH': '', 'HOME': '/Users/nobody'},
        homeDirectory: '/Users/nobody',
        platformInfo: platformInfo,
        discoverHostAppBundles: false,
      ).find();

      expect(found, cli.path);
    } finally {
      await root.delete(recursive: true);
    }
  });

  test('keeps the debug source-tree candidate', () {
    final candidates = OpentoolCliLocator.candidatePaths(
      executablePath: '/tmp/Fenn.app/Contents/MacOS/Fenn',
      currentDirectory: '/work/AgentOS/fenn-files',
      environment: const {'PATH': ''},
      homeDirectory: '/Users/nobody',
      platformInfo: platformInfo,
      binaryName: 'opentool',
      hostAppBundles: const [],
      windowsPath: false,
    );

    expect(
      candidates,
      contains(
        p.normalize(
          '/work/AgentOS/agentos-desktop/assets/bin/opentool-cli/darwin-arm64/opentool',
        ),
      ),
    );
    expect(
      candidates,
      contains(
        '/Applications/AgentOS Desktop.app/Contents/Resources/bin/opentool-cli/darwin-arm64/opentool',
      ),
    );
  });
}
