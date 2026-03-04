import 'package:flutter/material.dart';

class BlueBizColors extends ThemeExtension<BlueBizColors> {
  const BlueBizColors({
    required this.chromeTop,
    required this.chromeBottom,
    required this.surface,
    required this.sidebar,
    required this.divider,
    required this.subtleText,
    required this.normalText,
    required this.highlightText,
    required this.fileNameText,
    required this.accent,
    required this.hover,
    required this.activeTab,
    required this.inactiveTab,
    required this.panel,
  });

  final Color chromeTop;
  final Color chromeBottom;
  final Color surface;
  final Color sidebar;
  final Color divider;
  final Color subtleText;
  final Color normalText;
  final Color highlightText;
  final Color fileNameText;
  final Color accent;
  final Color hover;
  final Color activeTab;
  final Color inactiveTab;
  final Color panel;

  static const light = BlueBizColors(
    chromeTop: Color(0xFFF5F6F8),
    chromeBottom: Color(0xFFF2F4F8),
    surface: Color(0xFFFFFFFF),
    sidebar: Color(0xFFF0F1F5),
    divider: Color(0xFFE0E3EB),
    subtleText: Color(0xFF7A8091),
    normalText: Color(0xFF2E3445),
    highlightText: Color(0xFF1F2433),
    fileNameText: Color(0xFF111827),
    accent: Color(0xFF2E5FD6),
    hover: Color(0x1A2E5FD6),
    activeTab: Color(0xFFFFFFFF),
    inactiveTab: Color(0xFFE6E9F1),
    panel: Color(0xFFF3F5FB),
  );

  static const dark = BlueBizColors(
    chromeTop: Color(0xFF101A2A),
    chromeBottom: Color(0xFF0C1524),
    surface: Color(0xFF111D2F),
    sidebar: Color(0xFF0D1727),
    divider: Color(0xFF24344D),
    subtleText: Color(0xFF9FB0CE),
    normalText: Color(0xFFD2DEFB),
    highlightText: Color(0xFFE7EEFF),
    fileNameText: Color(0xFFF3F6FF),
    accent: Color(0xFF5B91FF),
    hover: Color(0x335B91FF),
    activeTab: Color(0xFF1A2A42),
    inactiveTab: Color(0xFF16243A),
    panel: Color(0xFF122138),
  );

  @override
  BlueBizColors copyWith({
    Color? chromeTop,
    Color? chromeBottom,
    Color? surface,
    Color? sidebar,
    Color? divider,
    Color? subtleText,
    Color? normalText,
    Color? highlightText,
    Color? fileNameText,
    Color? accent,
    Color? hover,
    Color? activeTab,
    Color? inactiveTab,
    Color? panel,
  }) {
    return BlueBizColors(
      chromeTop: chromeTop ?? this.chromeTop,
      chromeBottom: chromeBottom ?? this.chromeBottom,
      surface: surface ?? this.surface,
      sidebar: sidebar ?? this.sidebar,
      divider: divider ?? this.divider,
      subtleText: subtleText ?? this.subtleText,
      normalText: normalText ?? this.normalText,
      highlightText: highlightText ?? this.highlightText,
      fileNameText: fileNameText ?? this.fileNameText,
      accent: accent ?? this.accent,
      hover: hover ?? this.hover,
      activeTab: activeTab ?? this.activeTab,
      inactiveTab: inactiveTab ?? this.inactiveTab,
      panel: panel ?? this.panel,
    );
  }

  @override
  BlueBizColors lerp(covariant ThemeExtension<BlueBizColors>? other, double t) {
    if (other is! BlueBizColors) {
      return this;
    }
    return BlueBizColors(
      chromeTop: Color.lerp(chromeTop, other.chromeTop, t)!,
      chromeBottom: Color.lerp(chromeBottom, other.chromeBottom, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      subtleText: Color.lerp(subtleText, other.subtleText, t)!,
      normalText: Color.lerp(normalText, other.normalText, t)!,
      highlightText: Color.lerp(highlightText, other.highlightText, t)!,
      fileNameText: Color.lerp(fileNameText, other.fileNameText, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      hover: Color.lerp(hover, other.hover, t)!,
      activeTab: Color.lerp(activeTab, other.activeTab, t)!,
      inactiveTab: Color.lerp(inactiveTab, other.inactiveTab, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
    );
  }
}
