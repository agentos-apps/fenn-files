# Fenn Files

A desktop file manager built with Flutter.

[简体中文说明](./README-zh_CN.md)

## Current User-Facing Features

### File browsing
- Multi-tab folder browsing (open/close/switch tabs)
- Tab overflow menu when there are too many tabs
- Tab strip blank-area context menu: `New Tab`, `Reopen Closed Tab`
- Tab context menu: `New Tab to the Right`, `Add to Favorite`, `Close`, `Close Other Tabs`, `Close Tabs to the Right`
- Back / Forward / Up / Refresh navigation
- Address bar path navigation
- List view and grid view switch
- Name filter (search within current folder)
- Optional hidden file display toggle

### File operations
- Open files with system default app
- Open file with specific app
  - macOS: app picker from system-compatible apps
  - Windows/Linux: manual app path input
- Open folder in new tab
- Create folder
- Rename file/folder
- Delete to Trash/Recycle Bin (platform-specific)
- Drag and drop to move files/folders into target folders

### Sidebar and quick access
- Quick access to home/common folders
- Favorites (add/remove)
- External volume list
- Eject removable volumes (macOS/Linux)
- Set default startup folder

### Right panel and settings
- Right panel with `Preview` / `Property` / `AIAgent Chat` tabs
- Property panel shows path/type/time/size and clipboard marker state
- In-app settings tab for language and theme
- Language options: system / Chinese / English
- Theme options: system / light / dark

### Persistence
Saved locally via Hive:
- Theme and language preference
- Left/right pane widths
- Hidden file visibility
- Favorites and section collapsed states
- Default startup folder

## Notes
- `Preview` and `AIAgent Chat` are currently placeholders.
- Native file icons and richer “Open With” integration are best on macOS.

## Tech Stack
- Flutter (Dart)
- Hive (`hive`, `hive_flutter`) for local settings storage

## Run Locally

```bash
flutter pub get
flutter run -d macos
```

For Windows/Linux, use the corresponding target device:

```bash
flutter run -d windows
flutter run -d linux
```
