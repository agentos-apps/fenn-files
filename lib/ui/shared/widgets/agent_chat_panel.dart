import 'package:chatkit_dart/chatkit_dart.dart';
import 'package:flutter/material.dart';

import '../../../l10n/app_text.dart';
import '../theme/blue_biz_colors.dart';

class AgentChatPanel extends StatelessWidget {
  const AgentChatPanel({
    super.key,
    required this.text,
    required this.config,
    required this.runtime,
    required this.initialLlmSelection,
    required this.controller,
    required this.onConfigSaved,
    required this.onLogout,
    required this.onLlmModelSelectionChanged,
  });

  final AppText text;
  final AgentOsConfig config;
  final ChatKitRuntime runtime;
  final ChatKitLlmSelection initialLlmSelection;
  final AgentSidebarController controller;
  final Future<void> Function(AgentOsConfig) onConfigSaved;
  final Future<void> Function() onLogout;
  final ValueChanged<ChatKitLlmSelection> onLlmModelSelectionChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<BlueBizColors>() ?? BlueBizColors.light;
    final isDark = theme.brightness == Brightness.dark;
    final aiBubbleBorder = colors.divider.withAlpha(isDark ? 210 : 180);
    final reasoningTint = colors.accent.withAlpha(isDark ? 36 : 20);
    final toolTint = colors.accent.withAlpha(isDark ? 24 : 14);
    return AgentSidebar(
      width: double.infinity,
      config: config,
      runtime: runtime,
      controller: controller,
      onConfigSaved: onConfigSaved,
      onLogout: onLogout,
      initialLlmSelection: initialLlmSelection,
      onLlmModelSelectionChanged: onLlmModelSelectionChanged,
      approvalFunctionNames: const <String>{
        'mkdir',
        'create_file',
        'open_file',
        'open_with',
        'open_in_terminal',
        'cp',
        'mv',
        'rm',
        'cp_many',
        'mv_many',
        'rm_many',
      },
      theme: AgentSidebarThemeData(
        colors: AgentSidebarColors(
          sidebar: colors.sidebar,
          divider: colors.divider,
          innerDivider: colors.divider.withAlpha(isDark ? 220 : 180),
          contentBackground: colors.surface,
          aiCardBackground: colors.panel,
          aiCardBorder: colors.divider,
          inputBackground: isDark ? colors.panel : colors.surface,
          inputBorder: colors.divider,
          heading: colors.highlightText,
          secondaryGrey: colors.normalText,
          mutedGrey: colors.subtleText,
          iconGrey: colors.subtleText,
          accentBlue: colors.accent,
          aiBubbleBackground: colors.panel,
          userBubbleBackground: colors.accent,
          reasoningBackground: Color.alphaBlend(reasoningTint, colors.panel),
          toolBackground: Color.alphaBlend(toolTint, colors.surface),
          aiBubbleBorder: aiBubbleBorder,
          userBubbleBorder: colors.accent.withAlpha(isDark ? 230 : 210),
          reasoningBorder: colors.divider.withAlpha(isDark ? 200 : 170),
          toolBorder: colors.divider.withAlpha(isDark ? 185 : 160),
          onUserBubbleTextColor: Colors.white,
        ),
        textTheme: theme.textTheme,
        fontFamily: theme.textTheme.bodyMedium?.fontFamily,
        brightness: theme.brightness,
      ),
      strings: AgentSidebarStrings(
        title: text.agentSidebarTitle,
        clearTooltip: text.agentClearTooltip,
        moreTooltip: text.agentMoreTooltip,
        logout: text.agentLogout,
        untitledFile: text.agentUntitledFile,
        agentHintFallback: text.agentHintFallback,
        agentHints: text.agentHints,
        agentAccept: text.agentAccept,
        agentAlwaysAccept: text.agentAlwaysAccept,
        agentReject: text.agentReject,
        agentApprovalGeneric: text.agentApprovalGeneric,
        agentOsTitle: text.agentOsTitle,
        agentOsBaseUrl: text.agentOsBaseUrl,
        agentOsBundleId: text.agentOsBundleId,
        agentOsAgentId: text.agentOsAgentId,
        agentOsTest: text.agentOsTest,
        agentOsConfirm: text.agentOsConfirm,
        agentOsConnectPrompt: text.agentOsConnectPrompt,
        agentOsChecking: text.agentOsChecking,
        newSessionLabel: text.agentNewSessionLabel,
        processingLabel: text.agentProcessingLabel,
        stopTaskLabel: text.agentStopTaskLabel,
        stoppingLabel: text.agentStoppingLabel,
        stoppedLabel: text.agentStoppedLabel,
        closeQuoteTooltip: text.agentCloseQuoteTooltip,
        agentApprovalFunctionTemplate: text.agentApprovalFunctionTemplate,
        agentApprovalFunctionWithPurposeTemplate:
            text.agentApprovalFunctionWithPurposeTemplate,
        agentApprovalGenericWithPurposeTemplate:
            text.agentApprovalGenericWithPurposeTemplate,
        agentOsConnectedTemplate: text.agentOsConnectedTemplate,
        agentOsConnectionFailedTemplate: text.agentOsConnectionFailedTemplate,
        stopFailedTemplate: text.agentStopFailedTemplate,
      ),
    );
  }
}
