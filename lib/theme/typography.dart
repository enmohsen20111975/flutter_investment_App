// ============================================================================
// مساعد الاستثمار Flutter - Typography Theme
// ============================================================================
//
// Typography styles are now theme-aware: text colors come from the active
// `AppPalette` (dark/light) so copy/paste text stays readable in both modes.
// Call sites pass the current BuildContext: AppTypography.titleSmall(context).
// ============================================================================

import 'package:flutter/material.dart';
import 'colors.dart';
import 'app_palette.dart';

class AppTypography {
  AppTypography._();

  // Font family — Cairo (عربي مالي رسمي)
  // لو Cairo مش متاح على الجهاز، بيرجع لـ default flutter font تلقائياً
  // (ما يكسرش التطبيق — بس بيستخدم Cairo لو موجود)
  static const String? _fontFamily = null;  // null = default flutter font
  // Note: uses system font; add google_fonts if bundled Cairo font is desired.

  // Font feature: tabularFigures — أرقام جدولية مصفوفة (لا اهتزاز في الأسعار)
  static const List<FontFeature> _tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  // Font Sizes
  static const double xs = 10;
  static const double sm = 12;
  static const double base = 14;
  static const double md = 16;
  static const double lg = 18;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 30;
  static const double xxxxl = 36;
  static const double xxxxxl = 48;

  static TextStyle _base(BuildContext context,
      {required double size, required FontWeight weight, required Color color}) {
    return TextStyle(
      fontFamily: _fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontFeatures: _tabularFigures,
    );
  }

  // Pre-built Text Styles — palette-aware (색이 تتFlip بين الفاتح والداكن)
  static TextStyle headline1(BuildContext context) => _base(context,
      size: xxxxl, weight: FontWeight.w800, color: context.palette.text);

  static TextStyle headline2(BuildContext context) => _base(context,
      size: xxxl, weight: FontWeight.w700, color: context.palette.text);

  static TextStyle headline3(BuildContext context) => _base(context,
      size: xxl, weight: FontWeight.w700, color: context.palette.text);

  static TextStyle headline4(BuildContext context) => _base(context,
      size: xl, weight: FontWeight.w600, color: context.palette.text);

  static TextStyle titleLarge(BuildContext context) => _base(context,
      size: lg, weight: FontWeight.w600, color: context.palette.text);

  static TextStyle titleMedium(BuildContext context) => _base(context,
      size: md, weight: FontWeight.w600, color: context.palette.text);

  static TextStyle titleSmall(BuildContext context) => _base(context,
      size: base, weight: FontWeight.w600, color: context.palette.text);

  static TextStyle bodyLarge(BuildContext context) => _base(context,
      size: md, weight: FontWeight.w400, color: context.palette.text);

  static TextStyle bodyMedium(BuildContext context) => _base(context,
      size: base, weight: FontWeight.w400, color: context.palette.textSecondary);

  static TextStyle bodySmall(BuildContext context) => _base(context,
      size: sm, weight: FontWeight.w400, color: context.palette.textMuted);

  static TextStyle labelLarge(BuildContext context) => _base(context,
      size: base, weight: FontWeight.w500, color: context.palette.textSecondary);

  static TextStyle labelSmall(BuildContext context) => _base(context,
      size: xs, weight: FontWeight.w500, color: context.palette.textMuted);

  // ─── Numeric styles (للأسعار/النسب) — tabularFigures إجباري ────────────────────
  static TextStyle priceLarge(BuildContext context) => _base(context,
      size: xxl, weight: FontWeight.w800, color: context.palette.text);

  static TextStyle priceMedium(BuildContext context) => _base(context,
      size: md, weight: FontWeight.w700, color: context.palette.text);

  static TextStyle priceSmall(BuildContext context) => _base(context,
      size: base, weight: FontWeight.w600, color: context.palette.text);

  static TextStyle percentChange(BuildContext context) => _base(context,
      size: sm, weight: FontWeight.w600, color: context.palette.text);
}

// App Theme Data (kept for reference; not wired into MaterialApp — main.dart
// owns the active ThemeData). Dark-optimized defaults.
class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        primaryColor: AppColors.primary,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: const ColorScheme.light(
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          surface: AppColors.surface,
          error: AppColors.danger,
          onPrimary: AppColors.white,
          onSecondary: AppColors.white,
          onSurface: AppColors.text,
          onError: AppColors.white,
        ),
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontSize: 48, fontWeight: FontWeight.w800, color: AppColors.text),
          displayMedium: TextStyle(fontSize: 36, fontWeight: FontWeight.w700, color: AppColors.text),
          displaySmall: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: AppColors.text),
          headlineMedium: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.text),
          titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.text),
          titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text),
          titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text),
          bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: AppColors.text),
          bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textSecondary),
          bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textMuted),
          labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textSecondary),
          labelSmall: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: AppColors.textMuted),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.text,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.text,
          ),
        ),
        cardTheme: CardThemeData(
          color: AppColors.surface,
          elevation: 2,
          shadowColor: AppColors.text.withValues(alpha: 0.08),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.surfaceMuted,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          hintStyle: const TextStyle(color: AppColors.textMuted),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: AppColors.surface,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textMuted,
          type: BottomNavigationBarType.fixed,
          elevation: 8,
          selectedLabelStyle: TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          unselectedLabelStyle: TextStyle(fontSize: 10),
        ),
      );

  static ThemeData get darkTheme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        primaryColor: AppColors.primary,
        scaffoldBackgroundColor: AppColors.backgroundDark,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          surface: AppColors.surfaceDark,
          error: AppColors.danger,
          onPrimary: AppColors.white,
          onSecondary: AppColors.white,
          onSurface: AppColors.textDark,
          onError: AppColors.white,
        ),
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontSize: 48, fontWeight: FontWeight.w800, color: AppColors.textDark),
          displayMedium: TextStyle(fontSize: 36, fontWeight: FontWeight.w700, color: AppColors.textDark),
          displaySmall: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: AppColors.textDark),
          headlineMedium: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.textDark),
          titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textDark),
          titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textDark),
          titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textDark),
          bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: AppColors.textDark),
          bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textSecondaryDark),
          bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textMutedDark),
          labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textSecondaryDark),
          labelSmall: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: AppColors.textMutedDark),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.surfaceDark,
          foregroundColor: AppColors.textDark,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
        cardTheme: CardThemeData(
          color: AppColors.surfaceDark,
          elevation: 2,
          shadowColor: Colors.black.withValues(alpha: 0.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.surfaceMutedDark,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          hintStyle: const TextStyle(color: AppColors.textMutedDark),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: AppColors.surfaceDark,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textMutedDark,
          type: BottomNavigationBarType.fixed,
          elevation: 8,
          selectedLabelStyle: TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          unselectedLabelStyle: TextStyle(fontSize: 10),
        ),
      );
}
