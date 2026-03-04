import 'dart:async';
import 'dart:io';

import 'package:chatkit_dart/chatkit_dart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'agent/fenn_files_tool.dart';
import 'l10n/app_text.dart';
import 'models/enums.dart';
import 'persistence/fenn_db/fenn_database.dart';
import 'persistence/settings_store.dart';
import 'state/explorer_state.dart';
import 'ui/macos/home_page.dart';
import 'ui/shared/theme/blue_biz_colors.dart';
import 'ui/windows/home_page.dart';

class FennFilesApp extends StatefulWidget {
  const FennFilesApp({super.key, required this.settingsStore});

  final SettingsStore settingsStore;

  @override
  State<FennFilesApp> createState() => _FennFilesAppState();
}

class _FennFilesAppState extends State<FennFilesApp> {
  late AppThemeChoice _themeChoice;
  late AppLanguageChoice _languageChoice;
  late ExplorerState _explorerState;
  late List<String> _favorites;
  late bool _folderSectionCollapsed;
  late bool _favoriteSectionCollapsed;
  late String _defaultFolderPath;
  late AgentOsConfig _agentConfig;
  late ChatKitRuntime _agentRuntime;
  late FennFilesTool _fennFilesTool;

  @override
  void initState() {
    super.initState();
    _themeChoice = widget.settingsStore.loadTheme();
    _languageChoice = widget.settingsStore.loadLanguage();
    _favorites = widget.settingsStore.loadFavorites();
    _folderSectionCollapsed = widget.settingsStore.loadFolderCollapsed();
    _favoriteSectionCollapsed = widget.settingsStore.loadFavoriteCollapsed();
    final preferred = widget.settingsStore.loadDefaultFolderPath();
    _defaultFolderPath = _resolveStartupPath(preferred);
    _explorerState = ExplorerState(
      initialPath: _defaultFolderPath,
      userHomePath: _userHomePath(),
      initialLeftPaneWidth: widget.settingsStore.loadLeftPaneWidth(),
      initialRightPaneWidth: widget.settingsStore.loadRightPaneWidth(),
      initialShowHidden: widget.settingsStore.loadShowHidden(),
    );
    _agentConfig = const AgentOsConfig(
      baseUrl: AgentOsConfig.defaultBaseUrl,
      bundleId: 'com.litevar.fennFiles',
    );
    _fennFilesTool = FennFilesTool();
    _agentRuntime = ChatKitRuntime(
      config: _agentConfig,
      tool: _fennFilesTool,
      capability: _buildAgentCapability(),
    );
    unawaited(_agentRuntime.start());
  }

  String _userHomePath() {
    if (Platform.isWindows) {
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null && userProfile.isNotEmpty) {
        return userProfile;
      }
      final drive = Platform.environment['HOMEDRIVE'] ?? '';
      final path = Platform.environment['HOMEPATH'] ?? '';
      final fallback = '$drive$path';
      if (fallback.isNotEmpty) {
        return fallback;
      }
    }
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      if (Platform.isMacOS &&
          home.contains('/Library/Containers/') &&
          home.contains('/Data')) {
        final user =
            Platform.environment['LOGNAME'] ??
            Platform.environment['USER'] ??
            Platform.environment['USERNAME'];
        if (user != null && user.isNotEmpty) {
          final realHome = '/Users/$user';
          if (Directory(realHome).existsSync()) {
            return realHome;
          }
        }
      }
      return home;
    }
    return Directory.current.path;
  }

  String _resolveStartupPath(String? preferredPath) {
    if (preferredPath != null &&
        preferredPath.isNotEmpty &&
        Directory(preferredPath).existsSync()) {
      return preferredPath;
    }
    return _userHomePath();
  }

  ThemeData _buildTheme({required Brightness brightness}) {
    final colors = brightness == Brightness.dark
        ? BlueBizColors.dark
        : BlueBizColors.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: colors.accent,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: Platform.isWindows
          ? 'Microsoft YaHei'
          : (Platform.isMacOS ? 'PingFang SC' : null),
      scaffoldBackgroundColor: colors.surface,
      popupMenuTheme: PopupMenuThemeData(
        color: colors.panel,
        elevation: 14,
        shadowColor: colors.accent.withAlpha(45),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: TextStyle(
          color: colors.normalText,
          fontSize: 12,
          fontWeight: FontWeight.w400,
          height: 1.1,
        ),
      ),
      dividerTheme: DividerThemeData(color: colors.divider),
      extensions: <ThemeExtension<dynamic>>[colors],
    );
  }

  void _onThemeChanged(AppThemeChoice choice) {
    setState(() {
      _themeChoice = choice;
    });
    widget.settingsStore.saveTheme(choice);
  }

  void _onLanguageChanged(AppLanguageChoice choice) {
    setState(() {
      _languageChoice = choice;
    });
    widget.settingsStore.saveLanguage(choice);
  }

  void _onLeftPaneWidthChanged(double value) {
    widget.settingsStore.saveLeftPaneWidth(value);
  }

  void _onRightPaneWidthChanged(double value) {
    widget.settingsStore.saveRightPaneWidth(value);
  }

  void _onShowHiddenChanged(bool value) {
    widget.settingsStore.saveShowHidden(value);
  }

  void _onFavoritesChanged(List<String> value) {
    _favorites = value;
    widget.settingsStore.saveFavorites(value);
  }

  void _onFolderSectionCollapsedChanged(bool value) {
    _folderSectionCollapsed = value;
    widget.settingsStore.saveFolderCollapsed(value);
  }

  void _onFavoriteSectionCollapsedChanged(bool value) {
    _favoriteSectionCollapsed = value;
    widget.settingsStore.saveFavoriteCollapsed(value);
  }

  void _onDefaultFolderPathChanged(String path) {
    _defaultFolderPath = path;
    widget.settingsStore.saveDefaultFolderPath(path);
  }

  Capability _buildAgentCapability() {
    return Capability(
      systemPrompt:
          'You are the fenn-files assistant for local file management.\n'
          'Use fenn-files tool functions when possible instead of guessing.\n'
          'Currently available core function: search_files_indexed.\n'
          'When searching files, call search_files_indexed with folder_path and relevant filters.\n'
          'Prefer precise filters (name_contains, ext, is_directory, size, mtime) and paginate with limit/offset.\n'
          'If the tool returns no results, state that clearly and suggest broader filters.\n'
          'Do not claim file content or operations you did not verify via tool results.\n'
          'Only operate within the user-selected workspace paths and respect hidden system data like .fenn.',
    );
  }

  Future<void> _onAgentConfigSaved(AgentOsConfig config) async {
    setState(() {
      _agentConfig = config;
    });
    _agentRuntime.updateConfig(config);
  }

  Future<void> _onAgentLogout() async {
    setState(() {
      _agentConfig = AgentOsConfig.empty;
    });
    _agentRuntime.updateConfig(_agentConfig);
  }

  @override
  void dispose() {
    unawaited(FennDatabaseManager.instance.dispose());
    unawaited(_agentRuntime.dispose());
    unawaited(_fennFilesTool.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: switch (_languageChoice) {
        AppLanguageChoice.system => null,
        AppLanguageChoice.zh => const Locale('zh'),
        AppLanguageChoice.en => const Locale('en'),
      },
      supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      themeMode: switch (_themeChoice) {
        AppThemeChoice.system => ThemeMode.system,
        AppThemeChoice.light => ThemeMode.light,
        AppThemeChoice.dark => ThemeMode.dark,
      },
      theme: _buildTheme(brightness: Brightness.light),
      darkTheme: _buildTheme(brightness: Brightness.dark),
      home: Builder(
        builder: (context) {
          final text = AppText(
            languageChoice: _languageChoice,
            systemLocale: Localizations.localeOf(context),
          );

          if (Platform.isWindows) {
            return WindowsHomePage(
              state: _explorerState,
              text: text,
              themeChoice: _themeChoice,
              languageChoice: _languageChoice,
              onThemeChanged: _onThemeChanged,
              onLanguageChanged: _onLanguageChanged,
              onLeftPaneWidthChanged: _onLeftPaneWidthChanged,
              onRightPaneWidthChanged: _onRightPaneWidthChanged,
              onShowHiddenChanged: _onShowHiddenChanged,
              initialFavorites: _favorites,
              initialFolderSectionCollapsed: _folderSectionCollapsed,
              initialFavoriteSectionCollapsed: _favoriteSectionCollapsed,
              onFavoritesChanged: _onFavoritesChanged,
              onFolderSectionCollapsedChanged: _onFolderSectionCollapsedChanged,
              onFavoriteSectionCollapsedChanged:
                  _onFavoriteSectionCollapsedChanged,
              initialDefaultFolderPath: _defaultFolderPath,
              onDefaultFolderPathChanged: _onDefaultFolderPathChanged,
              agentConfig: _agentConfig,
              agentRuntime: _agentRuntime,
              onAgentConfigSaved: _onAgentConfigSaved,
              onAgentLogout: _onAgentLogout,
            );
          }

          return MacosHomePage(
            state: _explorerState,
            text: text,
            themeChoice: _themeChoice,
            languageChoice: _languageChoice,
            onThemeChanged: _onThemeChanged,
            onLanguageChanged: _onLanguageChanged,
            onLeftPaneWidthChanged: _onLeftPaneWidthChanged,
            onRightPaneWidthChanged: _onRightPaneWidthChanged,
            onShowHiddenChanged: _onShowHiddenChanged,
            initialFavorites: _favorites,
            initialFolderSectionCollapsed: _folderSectionCollapsed,
            initialFavoriteSectionCollapsed: _favoriteSectionCollapsed,
            onFavoritesChanged: _onFavoritesChanged,
            onFolderSectionCollapsedChanged: _onFolderSectionCollapsedChanged,
            onFavoriteSectionCollapsedChanged:
                _onFavoriteSectionCollapsedChanged,
            initialDefaultFolderPath: _defaultFolderPath,
            onDefaultFolderPathChanged: _onDefaultFolderPathChanged,
            agentConfig: _agentConfig,
            agentRuntime: _agentRuntime,
            onAgentConfigSaved: _onAgentConfigSaved,
            onAgentLogout: _onAgentLogout,
          );
        },
      ),
    );
  }
}
