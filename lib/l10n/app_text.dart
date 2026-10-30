import 'dart:io';
import 'dart:ui';

import '../models/enums.dart';

class AppText {
  AppText({required this.languageChoice, required this.systemLocale});

  final AppLanguageChoice languageChoice;
  final Locale systemLocale;

  bool get isZh {
    if (languageChoice == AppLanguageChoice.zh) {
      return true;
    }
    if (languageChoice == AppLanguageChoice.en) {
      return false;
    }
    return systemLocale.languageCode.toLowerCase().startsWith('zh');
  }

  String get appTitle => isZh ? 'Fenn 文件管理' : 'Fenn Files';
  String get settings => isZh ? '设置' : 'Settings';
  String get list => isZh ? '列表' : 'List';
  String get grid => isZh ? '网格' : 'Grid';
  String get preview => isZh ? '预览' : 'Preview';
  String get property => isZh ? '属性' : 'Property';
  String get aiChat => 'Agent';
  String get folder => isZh ? '文件夹' : 'Folder';
  String get file => isZh ? '文件' : 'File';
  String get name => isZh ? '名称' : 'Name';
  String get createdTime => isZh ? '创建时间' : 'Create Time';
  String get updatedTime => isZh ? '更新时间' : 'Update Time';
  String get size => isZh ? '大小' : 'Size';
  String get absolutePath => isZh ? '绝对路径' : 'Absolute Path';
  String get kind => isZh ? '种类' : 'Kind';
  String get clipboard => isZh ? '剪贴板' : 'Clipboard';
  String get items => isZh ? '项目' : 'Items';
  String get folderOrFile => isZh ? '文件夹/文件' : 'Folder/File';
  String fileKindWithExtension(String extension) => isZh
      ? '${extension.toUpperCase()} 文件'
      : '${extension.toUpperCase()} File';
  String clipboardActionLabel(ClipboardAction action) {
    switch (action) {
      case ClipboardAction.copy:
        return copy;
      case ClipboardAction.cut:
        return cut;
    }
  }
  String get open => isZh ? '打开' : 'Open';
  String get openWith => isZh ? '打开方式' : 'Open with';
  String get chooseOpenWith => isZh ? '选择打开方式' : 'Choose how to open';
  String get openInTerminal => isZh ? '在终端中打开' : 'Open in Terminal';
  String get openInFileManager {
    if (Platform.isMacOS) {
      return isZh ? '在访达中打开' : 'Open in Finder';
    }
    if (Platform.isWindows) {
      return isZh ? '在资源管理器中打开' : 'Open in Explorer';
    }
    return isZh ? '在文件管理器中打开' : 'Open in File Manager';
  }

  String get chooseApplication => isZh ? '选择应用' : 'Choose Application';
  String get appPathHint =>
      isZh ? '请输入应用路径（例如 /Applications/TextEdit.app）' : 'Enter app path';
  String get noCompatibleApps =>
      isZh ? '未找到可打开该文件的应用' : 'No compatible apps found';
  String get loading => isZh ? '加载中…' : 'Loading…';
  String get noTerminalApps => isZh ? '未找到可用的终端应用' : 'No terminal apps found';
  String get openFailed => isZh ? '打开失败' : 'Open failed';
  String get openWithFailed => isZh ? '打开方式失败' : 'Open with failed';
  String get openInTerminalFailed =>
      isZh ? '在终端中打开失败' : 'Open in Terminal failed';
  String get openInFileManagerFailed {
    if (Platform.isMacOS) {
      return isZh ? '在访达中打开失败' : 'Open in Finder failed';
    }
    if (Platform.isWindows) {
      return isZh ? '在资源管理器中打开失败' : 'Open in Explorer failed';
    }
    return isZh ? '在文件管理器中打开失败' : 'Open in File Manager failed';
  }

  String get terminal => isZh ? '终端' : 'Terminal';
  String get terminalNewTab => isZh ? '新建终端' : 'New terminal';
  String get terminalCollapse => isZh ? '收起终端' : 'Collapse terminal';
  String get terminalCloseAll => isZh ? '全部关闭' : 'Close all';
  String get terminalCloseTab => isZh ? '关闭终端' : 'Close terminal';
  String get terminalCloseTabConfirmTitle => isZh ? '关闭终端' : 'Close terminal';
  String get terminalCloseTabConfirmMessage =>
      isZh ? '确定关闭这个终端标签页吗？' : 'Close this terminal tab?';
  String get copyAction => isZh ? '复制' : 'Copy';
  String get pasteAction => isZh ? '粘贴' : 'Paste';
  String get sendToAgentAction => isZh ? '发送给Agent' : 'Send to Agent';
  String get terminalCloseAllConfirmTitle =>
      isZh ? '收起终端' : 'Collapse terminal';
  String get terminalCloseAllConfirmMessage => isZh
      ? '收起会关闭所有终端标签页，确定继续吗？'
      : 'Collapsing will close all terminal tabs. Continue?';
  String get terminalExitedTemplate =>
      isZh ? '进程已退出，代码：{code}' : 'Process exited with code: {code}';
  String get terminalLaunchFailedTemplate =>
      isZh ? '终端启动失败：{message}' : 'Failed to start terminal: {message}';
  String get openInNewTab => isZh ? '在新标签页打开' : 'Open in New Tab';
  String get newTab => isZh ? '新建标签页' : 'New Tab';
  String get reopenClosedTab => isZh ? '重新打开已关闭标签页' : 'Reopen Closed Tab';
  String get newTabToRight => isZh ? '在右侧新建标签页' : 'New Tab to the Right';
  String get rename => isZh ? '重命名' : 'Rename';
  String get copy => isZh ? '复制' : 'Copy';
  String get cut => isZh ? '剪切' : 'Cut';
  String get paste => isZh ? '粘贴' : 'Paste';
  String get undo => isZh ? '撤销' : 'Undo';
  String get delete => isZh ? '删除' : 'Delete';
  String get moveToTrashAction => isZh ? '移到回收站' : 'Move to Trash';
  String get permanentDeleteAction => isZh ? '彻底删除' : 'Delete Permanently';
  String get moveToTrashTitle => isZh ? '确认移到回收站' : 'Confirm Move to Trash';
  String get permanentDeleteTitle =>
      isZh ? '确认彻底删除' : 'Confirm Permanent Delete';
  String get moveToTrashWarningTitle =>
      isZh ? '警告：将移到回收站' : 'Warning: Move to Trash';
  String get permanentDeleteWarningTitle =>
      isZh ? '警告：不可恢复删除' : 'Warning: Irreversible Delete';
  String deleteConfirmMessage({
    required int targetCount,
    required String sampleName,
  }) => isZh
      ? '你将处理 $targetCount 个项目（例如：$sampleName）。请确认继续。'
      : 'You are about to process $targetCount item(s) (e.g. $sampleName). Confirm to continue.';
  String moveToTrashWarningMessage({required int targetCount}) => isZh
      ? '将把 $targetCount 个项目移到回收站。是否继续？'
      : 'Move $targetCount item(s) to Trash/Recycle Bin. Continue?';
  String permanentDeleteWarningMessage({required int targetCount}) => isZh
      ? '将永久删除 $targetCount 个项目，且无法恢复。是否继续？'
      : 'Permanently delete $targetCount item(s). This cannot be undone. Continue?';
  String get deleteFailed => isZh ? '删除失败' : 'Delete failed';
  String get undoFailed => isZh ? '撤销失败' : 'Undo failed';
  String get nothingToUndo => isZh ? '没有可撤销的操作' : 'Nothing to undo';
  String get deletePermanentFailed =>
      isZh ? '彻底删除失败' : 'Permanent delete failed';
  String get close => isZh ? '关闭' : 'Close';
  String get closeOtherTabs => isZh ? '关闭其他标签页' : 'Close Other Tabs';
  String get closeTabsToTheRight =>
      isZh ? '关闭右侧标签页' : 'Close Tabs to the Right';
  String get newFolder => isZh ? '新文件夹' : 'New Folder';
  String get menu => isZh ? '菜单' : 'Menu';
  String get system => isZh ? '系统' : 'System';
  String get language => isZh ? '语言' : 'Language';
  String get theme => isZh ? '主题' : 'Theme';
  String get followSystem => isZh ? '跟随系统' : 'System';
  String get chinese => '中文';
  String get english => 'English';
  String get lightMode => isZh ? '浅色模式' : 'Light';
  String get darkMode => isZh ? '深色模式' : 'Dark';
  String get placeholderPreview =>
      isZh ? 'Preview 面板待实现' : 'Preview panel placeholder';
  String get placeholderAi => isZh ? 'Agent 面板待实现' : 'Agent panel placeholder';
  String get emptyFolder => isZh ? '当前文件夹为空' : 'Folder is empty';
  String get invalidPath => isZh ? '地址无效或不可访问' : 'Path is invalid';
  String get createFolderHint => isZh ? '请输入文件夹名称' : 'Enter folder name';
  String get renameHint => isZh ? '请输入新名称' : 'Enter new name';
  String get cancel => isZh ? '取消' : 'Cancel';
  String get confirm => isZh ? '确认' : 'Confirm';
  String get openedNewTab => isZh ? '已在新标签页打开' : 'Opened in new tab';
  String get operationDone => isZh ? '操作完成' : 'Done';
  String get filter => isZh ? '过滤' : 'Filter';
  String get showHidden => isZh ? '显示隐藏项' : 'Show hidden items';
  String get moreTabs => isZh ? '更多标签页' : 'More Tabs';
  String get favorite => isZh ? '收藏' : 'Favorite';
  String get volume => isZh ? '卷' : 'Volume';
  String get addFavorite => isZh ? '收藏' : 'Add to Favorite';
  String get removeFavorite => isZh ? '取消收藏' : 'Remove Favorite';
  String get removeFavoriteConfirm =>
      isZh ? '确定要取消收藏该文件夹吗？' : 'Remove this folder from favorites?';
  String get setAsDefaultFolder => isZh ? '设置为默认' : 'Set as Default';
  String get defaultFolderSetDone =>
      isZh ? '已设置为默认文件夹' : 'Default folder updated';
  String get eject => isZh ? '弹出' : 'Eject';
  String get ejectFailed => isZh ? '弹出失败' : 'Failed to eject';
  String get languageChoiceHint =>
      isZh ? '选择界面显示语言' : 'Choose interface language';
  String get themeChoiceHint =>
      isZh ? '选择浅色或深色模式' : 'Choose light or dark mode';

  String get agentSidebarTitle => isZh ? 'Fenn 助手' : 'Fenn Agent';
  String get agentActionMenu => isZh ? 'Agent操作' : 'Agent Actions';
  String get agentAddAction => isZh ? '添加' : 'Add';
  String get agentReferenceAction => isZh ? '引用' : 'Reference';
  String get agentReferenceAdded =>
      isZh ? '已添加到 Agent 输入框' : 'Added to Agent input';
  String get agentImageAdded =>
      isZh ? '已添加到 Agent 图片附件' : 'Added to Agent image attachments';
  String get agentClearTooltip => isZh ? '清空会话' : 'Clear chat';
  String get agentMoreTooltip => isZh ? '更多操作' : 'More actions';
  String get agentLogout => isZh ? '退出登录' : 'Logout';
  String get agentUntitledFile => isZh ? '未命名文件' : 'Untitled file';
  String get agentHintFallback => isZh
      ? '你可以让我帮你搜索文件、整理目录或执行工具操作。'
      : 'I can help search files and run workspace tools.';
  List<String> get agentHints => isZh
      ? const <String>[
          '帮我找最近 7 天修改过的 PDF',
          '在当前目录搜索名字包含 report 的文件',
          '列出最大的 20 个文件',
          '按类型统计这个文件夹内容',
        ]
      : const <String>[
          'Find PDFs modified in the last 7 days',
          'Search this folder for names containing report',
          'List the 20 largest files',
          'Summarize this folder by file type',
        ];
  String get agentAccept => isZh ? '允许' : 'Allow';
  String get agentAlwaysAccept => isZh ? '始终允许' : 'Always allow';
  String get agentReject => isZh ? '拒绝' : 'Reject';
  String get agentApprovalGeneric =>
      isZh ? '需要你确认此操作' : 'This action needs your approval';
  String get agentOsTitle => isZh ? 'AgentOS 配置' : 'AgentOS';
  String get agentOsBaseUrl => isZh ? '服务地址' : 'Base URL';
  String get agentOsBundleId => 'Bundle ID';
  String get agentOsAgentId => 'Agent ID';
  String get agentOsTest => isZh ? '测试连接' : 'Test connection';
  String get agentOsConfirm => isZh ? '确认' : 'Confirm';
  String get agentOsConnectPrompt =>
      isZh ? '请先配置并确认 AgentOS 连接。' : 'Configure and confirm AgentOS first.';
  String get agentOsChecking => isZh ? '正在检查连接状态...' : 'Checking connection...';
  String get agentNewSessionLabel => isZh ? '新会话' : 'New session';
  String get agentProcessingLabel => isZh ? '处理中' : 'Processing';
  String get agentStopTaskLabel => isZh ? '停止任务' : 'Stop task';
  String get agentStoppingLabel => isZh ? '正在停止' : 'Stopping';
  String get agentStoppedLabel => isZh ? '已停止' : 'Stopped';
  String get agentCloseQuoteTooltip => isZh ? '关闭引用' : 'Close quote';
  String get agentApprovalFunctionTemplate =>
      isZh ? '需要批准函数 {functionName}' : 'Approve function {functionName}';
  String get agentApprovalFunctionWithPurposeTemplate => isZh
      ? '需要批准函数 {functionName}（用途：{purpose}）'
      : 'Approve function {functionName} ({purpose})';
  String get agentApprovalGenericWithPurposeTemplate =>
      isZh ? '需要批准：{purpose}' : 'Needs approval: {purpose}';
  String get agentOsConnectedTemplate =>
      isZh ? '已连接：{detail}' : 'Connected: {detail}';
  String get agentOsConnectionFailedTemplate =>
      isZh ? '连接失败：{message}' : 'Connection failed: {message}';
  String get agentStopFailedTemplate =>
      isZh ? '停止失败：{error}' : 'Failed to stop: {error}';
}
