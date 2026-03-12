import 'package:flutter/widgets.dart';
import 'package:chatkit_dart/chatkit_dart.dart';

import '../../l10n/app_text.dart';
import '../../models/enums.dart';
import '../../state/explorer_state.dart';
import '../shared/home_page.dart';

class WindowsHomePage extends StatelessWidget {
  const WindowsHomePage({
    super.key,
    required this.state,
    required this.text,
    required this.themeChoice,
    required this.languageChoice,
    required this.onThemeChanged,
    required this.onLanguageChanged,
    required this.onLeftPaneWidthChanged,
    required this.onRightPaneWidthChanged,
    required this.onShowHiddenChanged,
    required this.initialFavorites,
    required this.initialFolderSectionCollapsed,
    required this.initialFavoriteSectionCollapsed,
    required this.onFavoritesChanged,
    required this.onFolderSectionCollapsedChanged,
    required this.onFavoriteSectionCollapsedChanged,
    required this.initialDefaultFolderPath,
    required this.onDefaultFolderPathChanged,
    required this.agentConfig,
    required this.agentRuntime,
    required this.initialAgentLlmSelection,
    required this.onAgentConfigSaved,
    required this.onAgentLogout,
    required this.onAgentLlmSelectionChanged,
    required this.onTerminalPtyInputHandlerChanged,
  });

  final ExplorerState state;
  final AppText text;
  final AppThemeChoice themeChoice;
  final AppLanguageChoice languageChoice;
  final ValueChanged<AppThemeChoice> onThemeChanged;
  final ValueChanged<AppLanguageChoice> onLanguageChanged;
  final ValueChanged<double> onLeftPaneWidthChanged;
  final ValueChanged<double> onRightPaneWidthChanged;
  final ValueChanged<bool> onShowHiddenChanged;
  final List<String> initialFavorites;
  final bool initialFolderSectionCollapsed;
  final bool initialFavoriteSectionCollapsed;
  final ValueChanged<List<String>> onFavoritesChanged;
  final ValueChanged<bool> onFolderSectionCollapsedChanged;
  final ValueChanged<bool> onFavoriteSectionCollapsedChanged;
  final String initialDefaultFolderPath;
  final ValueChanged<String> onDefaultFolderPathChanged;
  final AgentOsConfig agentConfig;
  final ChatKitRuntime agentRuntime;
  final ChatKitLlmSelection initialAgentLlmSelection;
  final Future<void> Function(AgentOsConfig) onAgentConfigSaved;
  final Future<void> Function() onAgentLogout;
  final ValueChanged<ChatKitLlmSelection> onAgentLlmSelectionChanged;
  final ValueChanged<Future<bool> Function(String input)?>
  onTerminalPtyInputHandlerChanged;

  @override
  Widget build(BuildContext context) {
    final deleteMenuLabel = text.isZh ? '移到回收站' : 'Move to Recycle Bin';
    return SharedHomePage(
      state: state,
      text: text,
      deleteMenuLabel: deleteMenuLabel,
      themeChoice: themeChoice,
      languageChoice: languageChoice,
      onThemeChanged: onThemeChanged,
      onLanguageChanged: onLanguageChanged,
      onLeftPaneWidthChanged: onLeftPaneWidthChanged,
      onRightPaneWidthChanged: onRightPaneWidthChanged,
      onShowHiddenChanged: onShowHiddenChanged,
      initialFavorites: initialFavorites,
      initialFolderSectionCollapsed: initialFolderSectionCollapsed,
      initialFavoriteSectionCollapsed: initialFavoriteSectionCollapsed,
      onFavoritesChanged: onFavoritesChanged,
      onFolderSectionCollapsedChanged: onFolderSectionCollapsedChanged,
      onFavoriteSectionCollapsedChanged: onFavoriteSectionCollapsedChanged,
      initialDefaultFolderPath: initialDefaultFolderPath,
      onDefaultFolderPathChanged: onDefaultFolderPathChanged,
      agentConfig: agentConfig,
      agentRuntime: agentRuntime,
      initialAgentLlmSelection: initialAgentLlmSelection,
      onAgentConfigSaved: onAgentConfigSaved,
      onAgentLogout: onAgentLogout,
      onAgentLlmSelectionChanged: onAgentLlmSelectionChanged,
      onTerminalPtyInputHandlerChanged: onTerminalPtyInputHandlerChanged,
    );
  }
}
