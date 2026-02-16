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
  String get settings => 'Settings';
  String get list => isZh ? '列表' : 'List';
  String get grid => isZh ? '网格' : 'Grid';
  String get preview => 'Preview';
  String get property => 'Property';
  String get aiChat => 'AIAgent Chat';
  String get folder => isZh ? '文件夹' : 'Folder';
  String get file => isZh ? '文件' : 'File';
  String get name => isZh ? '名称' : 'Name';
  String get createdTime => isZh ? '创建时间' : 'Create Time';
  String get updatedTime => isZh ? '更新时间' : 'Update Time';
  String get size => isZh ? '大小' : 'Size';
  String get open => isZh ? '打开' : 'Open';
  String get openWith => 'Open with';
  String get chooseApplication => isZh ? '选择应用' : 'Choose Application';
  String get appPathHint =>
      isZh ? '请输入应用路径（例如 /Applications/TextEdit.app）' : 'Enter app path';
  String get noCompatibleApps =>
      isZh ? '未找到可打开该文件的应用' : 'No compatible apps found';
  String get openFailed => isZh ? '打开失败' : 'Open failed';
  String get openWithFailed => isZh ? '打开方式失败' : 'Open with failed';
  String get openInNewTab => isZh ? '新 Tab 打开' : 'Open in New Tab';
  String get newTab => 'New Tab';
  String get reopenClosedTab => isZh ? '重新打开已关闭 Tab' : 'Reopen Closed Tab';
  String get newTabToRight => isZh ? '在右侧新建 Tab' : 'New Tab to the Right';
  String get rename => isZh ? '重命名' : 'Rename';
  String get copy => isZh ? '复制' : 'Copy';
  String get cut => isZh ? '剪切' : 'Cut';
  String get delete => isZh ? '删除' : 'Delete';
  String get close => isZh ? '关闭' : 'Close';
  String get closeOtherTabs => isZh ? '关闭其他 Tab' : 'Close Other Tabs';
  String get closeTabsToTheRight =>
      isZh ? '关闭右侧 Tab' : 'Close Tabs to the Right';
  String get newFolder => isZh ? '新文件夹' : 'New Folder';
  String get menu => isZh ? '菜单' : 'Menu';
  String get language => isZh ? '语言' : 'Language';
  String get theme => isZh ? '主题' : 'Theme';
  String get followSystem => isZh ? '跟随系统' : 'System';
  String get chinese => '中文';
  String get english => 'English';
  String get lightMode => isZh ? '浅色模式' : 'Light';
  String get darkMode => isZh ? '深色模式' : 'Dark';
  String get placeholderPreview =>
      isZh ? 'Preview 面板待实现' : 'Preview panel placeholder';
  String get placeholderAi =>
      isZh ? 'AIAgent Chat 面板待实现' : 'AIAgent Chat panel placeholder';
  String get emptyFolder => isZh ? '当前文件夹为空' : 'Folder is empty';
  String get invalidPath => isZh ? '地址无效或不可访问' : 'Path is invalid';
  String get createFolderHint => isZh ? '请输入文件夹名称' : 'Enter folder name';
  String get renameHint => isZh ? '请输入新名称' : 'Enter new name';
  String get cancel => isZh ? '取消' : 'Cancel';
  String get confirm => isZh ? '确认' : 'Confirm';
  String get openedNewTab => isZh ? '已在新 Tab 打开' : 'Opened in new tab';
  String get operationDone => isZh ? '操作完成' : 'Done';
  String get filter => isZh ? '过滤' : 'Filter';
  String get showHidden => isZh ? '显示隐藏项' : 'Show hidden items';
  String get moreTabs => 'More Tabs';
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
}
