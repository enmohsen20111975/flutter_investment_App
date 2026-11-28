// ============================================================================
// مساعد الاستثمار Flutter - Dual Theme Palette (Dark + Light)
// ThemeExtension consumed via MaterialApp theme/darkTheme extensions,
// and exposed to widgets through the AppThemeContext BuildContext extension.
// Brand/semantic colors (Emerald, Carmine, Gold, …) stay in AppColors;
// this extension only carries colors that flip between themes.
// ============================================================================

import 'package:flutter/material.dart';

/// Dual light/dark surface & text palette.
///
/// Read the active instance from any [BuildContext] via `context.palette`.
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color text;
  final Color textSecondary;
  final Color textMuted;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
  });

  /// Deep Obsidian institutional dark theme.
  static const AppPalette dark = AppPalette(
    background: Color(0xFF080B11),
    surface: Color(0xFF0F172A),
    surfaceMuted: Color(0xFF1E293B),
    border: Color(0xFF1E293B),
    text: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF64748B),
  );

  /// Clean fintech light theme.
  static const AppPalette light = AppPalette(
    background: Color(0xFFF4F6F9),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEEF2F6),
    border: Color(0xFFE2E8F0),
    text: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF64748B),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? border,
    Color? text,
    Color? textSecondary,
    Color? textMuted,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      text: text ?? this.text,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
    );
  }
}

/// Convenience read of the active palette + brightness from any [BuildContext].
extension AppThemeContext on BuildContext {
  AppPalette get palette {
    final extension = Theme.of(this).extension<AppPalette>();
    return extension ?? AppPalette.light;
  }

  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}
