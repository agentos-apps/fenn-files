# Fenn Files

基于 Flutter 的桌面文件管理器。

[English README](./README.md)

## 当前已实现的用户可见功能

### 文件浏览
- 多标签页文件夹浏览（新建/关闭/切换标签）
- 标签过多时的溢出菜单
- Tab 栏空白区域右键菜单：`New Tab`、`Reopen Closed Tab`
- Tab 右键菜单：`New Tab to the Right`、`Add to Favorite`、`Close`、`Close Other Tabs`、`Close Tabs to the Right`
- 后退 / 前进 / 上级目录 / 刷新
- 地址栏路径跳转
- 列表视图与网格视图切换
- 当前目录名称过滤
- 显示/隐藏隐藏文件

### 文件操作
- 使用系统默认应用打开文件
- 使用指定应用打开文件
  - macOS：可从系统兼容应用中选择
  - Windows/Linux：手动输入应用路径
- 文件夹在新标签页打开
- 新建文件夹
- 重命名文件/文件夹
- 删除到回收站/废纸篓（按平台处理）
- 通过拖拽将文件/文件夹移动到目标目录

### 左侧边栏与快捷入口
- Home 和常用目录快速访问
- 收藏夹（添加/移除）
- 外接卷列表
- 弹出外接卷（macOS/Linux）
- 设置默认启动目录

### 右侧面板与设置
- 右侧面板包含 `Preview` / `Property` / `AIAgent Chat` 三个标签
- 属性面板展示路径、类型、时间、大小及剪贴板标记状态
- 应用内设置页可切换语言和主题
- 语言：跟随系统 / 中文 / English
- 主题：跟随系统 / 浅色 / 深色

### 本地持久化
使用 Hive 本地保存：
- 主题和语言
- 左右面板宽度
- 隐藏文件显示状态
- 收藏夹与分组折叠状态
- 默认启动目录

## 说明
- `Preview` 和 `AIAgent Chat` 目前仍是占位内容。
- macOS 上原生图标与“打开方式”集成最完整。

## 技术栈
- Flutter (Dart)
- Hive（`hive`, `hive_flutter`）用于本地设置存储

## 本地运行

```bash
flutter pub get
flutter run -d macos
```

在 Windows/Linux 上可改为：

```bash
flutter run -d windows
flutter run -d linux
```

## 构建发布版本

构建 macOS 的 release 应用：

```bash
flutter build macos --release
```

生成的应用包位于：

```text
build/macos/Build/Products/Release/
```

## 打包 DMG

在完成 macOS release 构建后，可执行以下命令生成 DMG 安装包：

```bash
bash tool/build_dmg.sh
```

脚本会将 release 应用打包为带版本号的 DMG，文件名类似：

```text
build/FennFiles-installer-<version>.dmg
```

说明：
- 该打包步骤仅适用于 macOS。
- 运行脚本前需要先执行 `flutter build macos --release`。
- 版本号从 `pubspec.yaml` 中读取。
