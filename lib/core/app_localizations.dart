import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLocalizations {
  static const String _prefKey = 'app_language';
  static const String _legacyKey = 'language';
  static Locale _currentLocale = const Locale('ar', 'EG');

  static Locale get currentLocale => _currentLocale;
  static bool get isArabic => _currentLocale.languageCode == 'ar';
  static bool get isEnglish => _currentLocale.languageCode == 'en';

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    String? code = prefs.getString(_prefKey);
    if (code == null) {
      code = prefs.getString(_legacyKey);
    }
    code = code ?? 'ar';
    _currentLocale = Locale(code, code == 'ar' ? 'EG' : 'US');
    await prefs.setString(_prefKey, _currentLocale.languageCode);
  }

  static Future<void> setLocale(Locale locale) async {
    _currentLocale = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, locale.languageCode);
  }

  static Future<void> toggleLocale() async {
    if (isArabic) {
      await setLocale(const Locale('en', 'US'));
    } else {
      await setLocale(const Locale('ar', 'EG'));
    }
  }

  static String tr(String ar, String en) {
    return isArabic ? ar : en;
  }

  static String t(BuildContext context, String key) {
    final code = Localizations.localeOf(context).languageCode;
    return _strings[code]?[key] ?? _strings['ar']?[key] ?? key;
  }

  static String trCtx(BuildContext context, String ar, String en) {
    return Localizations.localeOf(context).languageCode == 'ar' ? ar : en;
  }

  static const Map<String, Map<String, String>> _strings = {
    'ar': {
      'app_title': 'مساعد الاستثمار',
      'tab_today': 'اليوم',
      'tab_radar': 'الرادار',
      'tab_markets': 'الأسواق',
      'tab_portfolio': 'محفظتي',
      'save': 'حفظ',
      'cancel': 'إلغاء',
      'retry': 'إعادة المحاولة',
      'loading': 'جاري التحميل...',
      'search': 'بحث',
      'share': 'مشاركة',
      'no_data': 'لا توجد بيانات',
      'settings': 'الإعدادات',
      'language': 'اللغة',
      'arabic': 'العربية',
      'english': 'English',
    },
    'en': {
      'app_title': 'Investment Assistant',
      'tab_today': 'Today',
      'tab_radar': 'Radar',
      'tab_markets': 'Markets',
      'tab_portfolio': 'Portfolio',
      'save': 'Save',
      'cancel': 'Cancel',
      'retry': 'Retry',
      'loading': 'Loading...',
      'search': 'Search',
      'share': 'Share',
      'no_data': 'No data',
      'settings': 'Settings',
      'language': 'Language',
      'arabic': 'Arabic',
      'english': 'English',
    },
  };
}
