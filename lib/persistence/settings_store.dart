import 'package:hive_flutter/hive_flutter.dart';
import 'package:chatkit_dart/chatkit_dart.dart';

import '../models/enums.dart';

class SettingsStore {
  SettingsStore._(this._box);

  static const _boxName = 'app_settings';
  static const _themeKey = 'theme_choice';
  static const _languageKey = 'language_choice';
  static const _leftWidthKey = 'left_pane_width';
  static const _rightWidthKey = 'right_pane_width';
  static const _showHiddenKey = 'show_hidden';
  static const _favoritesKey = 'favorites';
  static const _folderCollapsedKey = 'folder_collapsed';
  static const _favoriteCollapsedKey = 'favorite_collapsed';
  static const _defaultFolderPathKey = 'default_folder_path';
  static const _agentLlmModelIdKey = 'agent_llm_model_id';
  static const _agentLlmModelNameKey = 'agent_llm_model_name';

  final Box<dynamic> _box;

  static Future<SettingsStore> open() async {
    final box = await Hive.openBox<dynamic>(_boxName);
    return SettingsStore._(box);
  }

  AppThemeChoice loadTheme() {
    final raw = _box.get(_themeKey) as String?;
    return AppThemeChoice.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AppThemeChoice.system,
    );
  }

  AppLanguageChoice loadLanguage() {
    final raw = _box.get(_languageKey) as String?;
    return AppLanguageChoice.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AppLanguageChoice.system,
    );
  }

  double loadLeftPaneWidth() {
    final value = _box.get(_leftWidthKey);
    if (value is num) {
      return value.toDouble();
    }
    return 230;
  }

  double loadRightPaneWidth() {
    final value = _box.get(_rightWidthKey);
    if (value is num) {
      return value.toDouble();
    }
    return 300;
  }

  Future<void> saveTheme(AppThemeChoice value) {
    return _box.put(_themeKey, value.name);
  }

  Future<void> saveLanguage(AppLanguageChoice value) {
    return _box.put(_languageKey, value.name);
  }

  Future<void> saveLeftPaneWidth(double value) {
    return _box.put(_leftWidthKey, value);
  }

  Future<void> saveRightPaneWidth(double value) {
    return _box.put(_rightWidthKey, value);
  }

  bool loadShowHidden() {
    final value = _box.get(_showHiddenKey);
    if (value is bool) {
      return value;
    }
    return false;
  }

  Future<void> saveShowHidden(bool value) {
    return _box.put(_showHiddenKey, value);
  }

  List<String> loadFavorites() {
    final raw = _box.get(_favoritesKey);
    if (raw is List) {
      return raw.whereType<String>().toList();
    }
    return const <String>[];
  }

  Future<void> saveFavorites(List<String> value) {
    return _box.put(_favoritesKey, value);
  }

  bool loadFolderCollapsed() {
    final value = _box.get(_folderCollapsedKey);
    return value is bool ? value : false;
  }

  Future<void> saveFolderCollapsed(bool value) {
    return _box.put(_folderCollapsedKey, value);
  }

  bool loadFavoriteCollapsed() {
    final value = _box.get(_favoriteCollapsedKey);
    return value is bool ? value : false;
  }

  Future<void> saveFavoriteCollapsed(bool value) {
    return _box.put(_favoriteCollapsedKey, value);
  }

  String? loadDefaultFolderPath() {
    final value = _box.get(_defaultFolderPathKey);
    if (value is String && value.isNotEmpty) {
      return value;
    }
    return null;
  }

  Future<void> saveDefaultFolderPath(String path) {
    return _box.put(_defaultFolderPathKey, path);
  }

  ChatKitLlmSelection loadAgentLlmSelection() {
    final rawId = _box.get(_agentLlmModelIdKey) as String?;
    final id = rawId?.trim();
    if (id == null || id.isEmpty) {
      return const ChatKitLlmSelection.auto();
    }
    final rawName = _box.get(_agentLlmModelNameKey) as String?;
    final name = rawName?.trim();
    return ChatKitLlmSelection(
      modelId: id,
      modelName: (name == null || name.isEmpty) ? null : name,
    );
  }

  Future<void> saveAgentLlmSelection(ChatKitLlmSelection selection) async {
    if (selection.isAuto) {
      await _box.delete(_agentLlmModelIdKey);
      await _box.delete(_agentLlmModelNameKey);
      return;
    }
    await _box.put(_agentLlmModelIdKey, selection.modelId);
    if (selection.modelName == null || selection.modelName!.trim().isEmpty) {
      await _box.delete(_agentLlmModelNameKey);
      return;
    }
    await _box.put(_agentLlmModelNameKey, selection.modelName!.trim());
  }
}
