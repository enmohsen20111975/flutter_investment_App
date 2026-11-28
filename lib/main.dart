// ============================================================================
// مساعد الاستثمار Flutter - Main Entry Point
// ============================================================================
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import 'theme/colors.dart';
import 'theme/app_palette.dart';
import 'app.dart';
import 'core/app_localizations.dart';
import 'api/client.dart';
import 'api/local_database.dart';
import 'screens/auth_screen.dart';
import 'screens/portfolio_screen.dart';
import 'screens/watchlist_screen.dart';
import 'screens/recommendations_screen.dart';
import 'screens/subscription_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/webview_screen.dart';
import 'screens/stock_history_screen.dart';
import 'screens/currency_screen.dart';
import 'screens/crypto_screen.dart';
import 'screens/zakat_screen.dart';
import 'screens/ai_analysis_screen.dart';
import 'screens/metals_screen.dart';
import 'screens/learning_backtest_screen.dart';
import 'screens/force_update_screen.dart';
import 'services/notification_service.dart';
import 'services/subscription_service.dart';
import 'services/version_service.dart';
import 'services/polling_service.dart';
import 'services/portfolio_alert_service.dart';

final darkModeProvider = StateProvider<bool>((ref) => true);
final localeProvider = StateProvider<Locale>((ref) => const Locale('ar', 'EG'));
// F8:EF:3F:95:7B:3D:11:51:B0:D8:DA:F0:FA:B0:14:0E:30:8F:E4:A4   //

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize shared preferences
  final SharedPreferences prefs = await SharedPreferences.getInstance();

  // Load custom server URL if exists
  final String? serverUrl = prefs.getString('server_url');
  if (serverUrl != null && serverUrl.isNotEmpty) {
    GLMApiClient.instance.setBaseUrl(serverUrl);
  }

  // Restore auth token for GLMApiClient
  final String? authToken = prefs.getString('auth_token');
  final bool hasToken = authToken != null && authToken.isNotEmpty;
  if (hasToken) {
    GLMApiClient.instance.setAuthToken(authToken);
  }

  // SESSION-VALIDATION-FIX (2026-11-28): /api/auth/me is no longer awaited
  // here. Doing so blocked runApp() for up to the Dio timeouts (25s connect /
  // 45s receive) on slow or unavailable networks, delaying the first frame.
  // Session verification moved to _AppRootState after the first frame; the
  // user is not considered authenticated until it succeeds.

  // Load theme preference (default to dark mode when no saved choice)
  final bool isDarkMode = prefs.getBool('dark_mode') ?? true;

  await AppLocalizations.init();
  // Initialize notification service non-blocking (skip if it takes too long)
  unawaited(NotificationService().init());
  unawaited(SubscriptionService.instance.init());
  // Evict stale SQLite api_cache entries (non-blocking, background)
  unawaited(LocalDatabase.instance.evictExpiredApiCache());

  runApp(
    ProviderScope(
      overrides: [
        darkModeProvider.overrideWith((ref) => isDarkMode),
        localeProvider.overrideWith((ref) => AppLocalizations.currentLocale),
      ],
      child: _AppRoot(
        hasToken: hasToken,
        isDarkMode: isDarkMode,
      ),
    ),
  );
}

/// Root widget that performs the forced-update check before letting the user
/// reach the main app. If the installed version is below the required minimum,
/// a blocking [ForceUpdateScreen] is shown and the rest of the app is
/// inaccessible until the user updates from Google Play.
class _AppRoot extends StatefulWidget {
  final bool hasToken;
  final bool isDarkMode;

  const _AppRoot({
    required this.hasToken,
    required this.isDarkMode,
  });

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> with WidgetsBindingObserver {
  bool _checking = true;
  bool _forceUpdate = false;
  dynamic _versionResult;

  // Auth state: only true after a successful background session check.
  bool _authChecking = false;
  bool _isAuthenticated = false;
  bool _servicesStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Only block on auth when a stored token exists; route to /auth otherwise.
    _authChecking = widget.hasToken;
    _checkForcedUpdate();
    if (_authChecking) {
      unawaited(_validateSessionInBackground());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkForcedUpdate();
      pollingService.resume();
      if (_isAuthenticated) {
        PortfolioAlertService().start();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      pollingService.pause();
    }
  }

  /// Verifies the stored token after the first frame. The user is never
  /// treated as authenticated until the server confirms the session.
  Future<void> _validateSessionInBackground() async {
    try {
      final response = await GLMApiClient.instance.dio
          .get('/api/auth/me')
          .timeout(const Duration(seconds: 6));
      final data = response.data;
      final verified = response.statusCode == 200 &&
          data is Map &&
          data['success'] == true;
      if (!mounted) return;
      if (verified) {
        setState(() {
          _isAuthenticated = true;
          _authChecking = false;
        });
        _maybeStartAuthenticatedServices();
      } else {
        await _clearSession('invalid session response');
      }
    } on TimeoutException {
      debugPrint(
          '[AppRoot] Session check timed out — unverified, routing to /auth');
      _markSessionUnverified();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _clearSession('401 from /api/auth/me');
      } else {
        debugPrint('[AppRoot] Session check network error: $e');
        _markSessionUnverified();
      }
    } catch (e) {
      debugPrint('[AppRoot] Session check error: $e');
      _markSessionUnverified();
    }
  }

  /// Clears an invalid/expired token and routes to /auth.
  Future<void> _clearSession(String reason) async {
    debugPrint('[AppRoot] Clearing stored session: $reason');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
    } catch (_) {}
    GLMApiClient.instance.setAuthToken(null);
    if (!mounted) return;
    setState(() {
      _isAuthenticated = false;
      _authChecking = false;
    });
  }

  /// Offline/timeout fallback: do not treat the session as authenticated.
  /// The stored token is kept so the user can retry once connectivity returns,
  /// but protected app content stays behind /auth for this launch.
  void _markSessionUnverified() {
    if (!mounted) return;
    setState(() {
      _isAuthenticated = false;
      _authChecking = false;
    });
  }

  void _maybeStartAuthenticatedServices() {
    if (_servicesStarted || !_isAuthenticated || _checking || _forceUpdate) {
      return;
    }
    _servicesStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Delay background alert monitoring slightly so the home dashboard
      // renders smoothly, and only after the session is verified.
      Future.delayed(const Duration(seconds: 4), () {
        if (!mounted) return;
        unawaited(NotificationService().startPortfolioMonitoring());
        PortfolioAlertService().start();
      });
    });
  }

  Future<void> _checkForcedUpdate() async {
    try {
      final result = await VersionService.instance.checkVersion().timeout(
            const Duration(seconds: 4),
          );
      if (mounted) {
        setState(() {
          _versionResult = result;
          _forceUpdate = result.updateRequired;
          _checking = false;
        });
      }
    } on TimeoutException {
      debugPrint('[AppRoot] Version check timed out — checking cached status');
      try {
        final prefs = await SharedPreferences.getInstance();
        final cachedRequired = prefs.getBool('force_update_required') ?? false;
        if (mounted) {
          setState(() {
            _checking = false;
            _forceUpdate = cachedRequired;
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() => _checking = false);
        }
      }
    } catch (e) {
      debugPrint('[AppRoot] Version check error: $e');
      if (mounted) {
        setState(() {
          _checking = false;
        });
      }
    }
    _maybeStartAuthenticatedServices();
  }

  @override
  Widget build(BuildContext context) {
    // Show a splash/loading while checking the version or the session.
    if (_checking || _authChecking) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: AppColors.background,
          fontFamily: 'Cairo',
        ),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                          colors: [AppColors.primaryDark, AppColors.primary]),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.trending_up_rounded,
                        color: AppColors.white, size: 48),
                  ),
                  const SizedBox(height: 24),
                  const Text('مساعد الاستثمار',
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.text)),
                  const SizedBox(height: 24),
                  const CircularProgressIndicator(
                      color: AppColors.primary, strokeWidth: 2.5),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Block the app if a forced update is required.
    if (_forceUpdate && _versionResult != null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: AppColors.background,
          fontFamily: 'Cairo',
        ),
        home: ForceUpdateScreen(
          result: _versionResult,
          onRetry: () {
            setState(() => _checking = true);
            _checkForcedUpdate();
          },
        ),
      );
    }

    // All good — run the normal app. Only a verified session may reach /home;
    // unverified, expired, or offline sessions land on /auth.
    return GLMInvestmentApp(
      initialRoute: _isAuthenticated ? '/home' : '/auth',
    );
  }
}

class GLMInvestmentApp extends ConsumerWidget {
  final String initialRoute;

  const GLMInvestmentApp({
    super.key,
    required this.initialRoute,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final isDark = ref.watch(darkModeProvider);
    return MaterialApp(
      title: 'مساعد الاستثمار ✨',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        primaryColor: AppColors.primary,
        scaffoldBackgroundColor: AppPalette.light.background,
        extensions: const [AppPalette.light],
        colorScheme: ColorScheme.light(
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          surface: Colors.white,
          error: AppColors.danger,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          elevation: 0,
          titleTextStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFamily: 'Cairo',
              color: Color(0xFF1A1A2E)),
        ),
        cardTheme: const CardThemeData(
          color: Colors.white,
          elevation: 1,
          margin: EdgeInsets.zero,
        ),
        popupMenuTheme: PopupMenuThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 8,
          shadowColor: Colors.black.withValues(alpha: 0.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppColors.border, width: 1),
          ),
          textStyle: const TextStyle(
            color: Color(0xFF1A1A2E),
            fontFamily: 'Cairo',
            fontSize: 14,
          ),
        ),
        fontFamily: 'Cairo',
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        primaryColor: AppColors.primary,
        scaffoldBackgroundColor: AppColors.background,
        extensions: const [AppPalette.dark],
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primary,
          onPrimary: Colors.white,
          secondary: AppColors.secondary,
          onSecondary: Colors.white,
          surface: AppColors.surface,
          onSurface: AppColors.text,
          error: AppColors.danger,
          onError: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.text,
          elevation: 0,
          iconTheme: IconThemeData(color: AppColors.text),
          titleTextStyle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFamily: 'Cairo',
              color: AppColors.text),
        ),
        cardTheme: const CardThemeData(
          color: AppColors.surface,
          elevation: 0,
          margin: EdgeInsets.zero,
        ),
        popupMenuTheme: PopupMenuThemeData(
          color: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 8,
          shadowColor: Colors.black.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppColors.border, width: 1),
          ),
          textStyle: const TextStyle(
            color: AppColors.text,
            fontFamily: 'Cairo',
            fontSize: 14,
          ),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: AppColors.text, fontFamily: 'Cairo'),
          bodyMedium: TextStyle(color: AppColors.text, fontFamily: 'Cairo'),
          bodySmall:
              TextStyle(color: AppColors.textSecondary, fontFamily: 'Cairo'),
          titleLarge: TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo'),
          titleMedium: TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.w600,
              fontFamily: 'Cairo'),
          titleSmall: TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.w600,
              fontFamily: 'Cairo'),
        ),
        fontFamily: 'Cairo',
      ),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      locale: locale,
      supportedLocales: const [Locale('ar', 'EG'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      initialRoute: initialRoute,
      routes: {
        '/home': (_) => const MainNavigator(),
        '/auth': (_) => const AuthScreen(),
        '/portfolio': (_) => const PortfolioScreen(),
        '/watchlist': (_) => const WatchlistScreen(),
        '/recommendations': (_) => const RecommendationsScreen(),
        '/subscription': (_) => const SubscriptionScreen(),
        '/settings': (_) => const SettingsScreen(),
        '/webview': (_) => const WebViewScreen(),
        '/stock-history': (_) => const StockHistoryScreen(ticker: 'EGX'),
        '/currency': (_) => const CurrencyScreen(),
        '/crypto': (_) => const CryptoScreen(),
        '/zakat': (_) => const ZakatScreen(),
        '/ai-analysis': (_) => const AiAnalysisScreen(),
        '/metals': (_) => const MetalsScreen(),
        '/learning-backtest': (_) => const LearningBacktestScreen(),
      },
    );
  }
}
