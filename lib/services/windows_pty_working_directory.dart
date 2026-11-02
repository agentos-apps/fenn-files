import 'dart:io';

/// flutter_pty on Windows treats UTF-8 paths as Latin-1 when calling
/// CreateProcessW. Resolve ASCII-safe cwd or a startup script for Unicode paths.
class WindowsPtyLaunchPlan {
  const WindowsPtyLaunchPlan({
    required this.workingDirectory,
    this.startupScript,
  });

  final String workingDirectory;
  final String? startupScript;
}

bool pathIsAsciiOnly(String path) {
  return path.runes.every((codeUnit) => codeUnit <= 0x7F);
}

Future<WindowsPtyLaunchPlan> planWindowsPtyLaunch(String directoryPath) async {
  if (!Platform.isWindows) {
    return WindowsPtyLaunchPlan(workingDirectory: directoryPath);
  }

  final normalized = Directory(directoryPath).absolute.path;
  if (!Directory(normalized).existsSync()) {
    return WindowsPtyLaunchPlan(workingDirectory: normalized);
  }

  if (pathIsAsciiOnly(normalized)) {
    return WindowsPtyLaunchPlan(workingDirectory: normalized);
  }

  final shortPath = await _tryWindowsShortPath(normalized);
  if (shortPath != null &&
      pathIsAsciiOnly(shortPath) &&
      Directory(shortPath).existsSync()) {
    return WindowsPtyLaunchPlan(workingDirectory: shortPath);
  }

  final fallbackCwd =
      Platform.environment['USERPROFILE'] ?? Platform.environment['SystemRoot'] ?? r'C:\';
  final escaped = normalized.replaceAll('"', '""');
  return WindowsPtyLaunchPlan(
    workingDirectory: fallbackCwd,
    startupScript: 'chcp 65001 >nul\r\ncd /d "$escaped"\r\n',
  );
}

Future<String?> _tryWindowsShortPath(String path) async {
  try {
    final result = await Process.run(
      'powershell.exe',
      <String>[
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        r'param([string]$p) (New-Object -ComObject Scripting.FileSystemObject).GetFolder($p).ShortPath',
        '-p',
        path,
      ],
    );
    if (result.exitCode != 0) {
      return null;
    }
    final shortPath = '${result.stdout}'.trim();
    if (shortPath.isEmpty) {
      return null;
    }
    return shortPath;
  } catch (_) {
    return null;
  }
}
