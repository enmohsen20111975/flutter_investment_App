// ============================================================================
// مساعد الاستثمار Flutter - App Root with Navigation
// Bottom Tab Navigator + AppBar + Drawer + Command Bar
// ============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';
import 'theme/colors.dart';
import 'theme/app_palette.dart';
// THEME-OVERHAUL-2: DashboardScreen اتشال من الـ tabs (اتدمج في الأسواق)
// لو محتاجينه لاحقاً في الـ Drawer، نرجع الـ import
import 'screens/stocks_screen.dart';
import 'screens/today_screen.dart';
import 'screens/stock_history_screen.dart';
import 'screens/currency_screen.dart';
import 'screens/crypto_screen.dart';
import 'screens/zakat_screen.dart';
import 'screens/ai_analysis_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/portfolio_screen.dart';
import 'screens/watchlist_screen.dart';
import 'screens/recommendations_screen.dart';
import 'screens/subscription_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/webview_screen.dart';
import 'screens/metals_screen.dart';
import 'screens/learning_backtest_screen.dart';
import 'core/share.dart';
import 'core/official_links.dart';
import 'widgets/market_badge.dart';
import 'screens/notifications_screen.dart';
import 'screens/alerts_center_screen.dart';
import 'screens/news_screen.dart';
import 'screens/screener_screen.dart';
import 'screens/trading_chart_screen.dart';
import 'screens/simulation_screen.dart';
import 'screens/prediction_performance_screen.dart';
import 'screens/trading_journal_screen.dart';
import 'screens/smart_confluence_screen.dart';
import 'screens/live_monitor_screen.dart';
import 'screens/radar_hub_screen.dart';
import 'screens/tools_hub_screen.dart';
// THEME-OVERHAUL-2: investors_screen + stock_search_dialog imports اتـ شالتهم
// (كانوا بـ يستخدموا في _showQuickHubModal اللي شيلناها)
// FOCUS-5-TASKS (2026-10-01): MyBriefingScreen — الـ mirror الـ mobile للـ web widget.
// شاشة شخصية للعميل: محفظته + تنبيهاته + أخبار أسهمه (مرتّبة بالأولوية).
import 'screens/my_briefing_screen.dart';
import 'api/client.dart';
import 'models/types.dart';
import 'services/notification_service.dart';

class MainNavigator extends StatefulWidget {
  const MainNavigator({super.key});

  @override
  State<MainNavigator> createState() => _MainNavigatorState();
}

class _MainNavigatorState extends State<MainNavigator> {
  int _currentIndex = 0;
  int _marketVersion = 0;
  bool _loadingMarkets = false;
  // THEME-OVERHAUL-2: _dashboardKey اتشال (DashboardScreen مش في الـ tabs دلوقتي)
  final GlobalKey<State> _stocksKey = GlobalKey<State>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  User? _user;
  bool _isLoggedIn = false;
  String _selectedMarket = 'EGX';
  int _notificationCount = 0;
  Timer? _notificationPollTimer;
  DateTime? _lastBackPressedAt;
  List<_MarketOption> _marketOptions = const [
    _MarketOption('EGX', 'مصر'),
    _MarketOption('TADAWUL', 'السعودية'),
    _MarketOption('KSE', 'الكويت'),
    _MarketOption('QSE', 'قطر'),
    _MarketOption('DFM', 'دبي'),
    _MarketOption('ADX', 'أبوظبي'),
    _MarketOption('BSE', 'البحرين'),
  ];

  final Set<int> _loadedTabs = {0};

  void _setTabIndex(int index) {
    if (_currentIndex == index && _loadedTabs.contains(index)) return;
    setState(() {
      _currentIndex = index;
      _loadedTabs.add(index);
    });
  }

  Widget _buildTabScreen(int index) {
    if (!_loadedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    // Reorg Spec: 4 Primary Tabs:
    //   Tab 0 → اليوم (TodayScreen)
    //   Tab 1 → الرادار (RadarHubScreen — المضارب الحي + رادار السيولة + دورة الفرصة)
    //   Tab 2 → الأسواق (StocksScreen — الأسهم + قائمة المراقبة + تفاصيل السهم)
    //   Tab 3 → محفظتي (PortfolioScreen)
    switch (index) {
      case 0:
        return TodayScreen(
          marketVersion: _marketVersion,
          onSwitchTab: _setTabIndex,
        );
      case 1:
        return RadarHubScreen(
          marketVersion: _marketVersion,
        );
      case 2:
        return StocksScreen(
          key: _stocksKey,
          marketVersion: _marketVersion,
        );
      case 3:
        return const PortfolioScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  Stream<int> get _notificationCountStream async* {
    yield _notificationCount;
    await Future<void>.delayed(const Duration(seconds: 30));
    while (true) {
      yield _notificationCount;
      await Future<void>.delayed(const Duration(seconds: 30));
    }
  }

  @override
  void initState() {
    super.initState();
    _loadSelectedMarket();
    _loadMarketOptions();
    _startNotificationPolling();
    // Restore auth token into singleton so interceptors send it on every request
    _restoreAuthToken();
    // Defer auth check to post-frame callback to avoid blocking UI
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuth();
    });
  }

  @override
  void dispose() {
    _notificationPollTimer?.cancel();
    super.dispose();
  }

  void _startNotificationPolling() {
    _notificationPollTimer?.cancel();
    _notificationPollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _fetchNotificationCount();
    });
    _fetchNotificationCount();
  }

  Future<void> _fetchNotificationCount() async {
    try {
      final response = await api.getMobileNotifications();
      List<dynamic> list = [];
      list = response;
          
      final prefs = await SharedPreferences.getInstance();
      final List<String> notifiedIds = prefs.getStringList('notified_notification_ids') ?? <String>[];
      final List<String> newNotifiedIds = List<String>.from(notifiedIds);

      int unread = 0;
      for (final item in list) {
        final Map<dynamic, dynamic> map =
            item is Map ? item : <dynamic, dynamic>{};
        final String id = map['id']?.toString() ?? '';
        final isRead = map['is_read'] == true || map['read'] == true;
        
        if (!isRead) {
          unread++;
          if (id.isNotEmpty && !notifiedIds.contains(id)) {
            final String title = map['title']?.toString() ?? 'تنبيه جديد ✨';
            final String message = map['message']?.toString() ?? '';
            final String type = map['type']?.toString() ?? 'price_alert';
            final int notificationId = int.tryParse(id) ?? id.hashCode;
            
            unawaited(NotificationService().showLocalNotification(
              id: notificationId,
              title: title,
              body: message,
              payload: 'notification_$id',
              channelId: type == 'system' ? 'daily_analysis' : 'recommendations',
            ));
            
            newNotifiedIds.add(id);
          }
        }
      }

      if (newNotifiedIds.length > 100) {
        newNotifiedIds.removeRange(0, newNotifiedIds.length - 100);
      }
      await prefs.setStringList('notified_notification_ids', newNotifiedIds);

      if (mounted) {
        setState(() => _notificationCount = unread);
      }
    } catch (_) {}
  }

  Future<void> _loadSelectedMarket() async {
    final prefs = await SharedPreferences.getInstance();
    final storedMarket = prefs.getString('active_market') ?? 'EGX';
    final market = _marketOptions.any((m) => m.code == storedMarket)
        ? storedMarket
        : _marketOptions.first.code;
    setState(() {
      _selectedMarket = market;
    });
  }

  Future<void> _loadMarketOptions() async {
    setState(() => _loadingMarkets = true);
    try {
      final data = await api.getUnifiedMarkets();
      final rawMarkets = data['markets'] ?? data['data'] ?? data['items'];
      if (rawMarkets is List && rawMarkets.isNotEmpty) {
        final options = rawMarkets
            .map((e) {
              final map = e as Map<String, dynamic>;
              final code = map['code']?.toString() ??
                  map['market']?.toString() ??
                  map['symbol']?.toString() ??
                  '';
              if (code.isEmpty) return null;
              return _MarketOption(
                code,
                map['name_ar']?.toString() ??
                    map['name']?.toString() ??
                    map['country_ar']?.toString() ??
                    map['country']?.toString() ??
                    code,
              );
            })
            .whereType<_MarketOption>()
            .toList();
        if (options.isNotEmpty && mounted) {
          setState(() {
            _marketOptions = options;
            if (!_marketOptions.any((m) => m.code == _selectedMarket)) {
              _selectedMarket = options.first.code;
            }
          });
        }
      }
    } catch (e) {
      debugPrint('[App] Failed to load unified markets: $e');
    } finally {
      if (mounted) {
        setState(() => _loadingMarkets = false);
      }
    }
  }

  Future<void> _changeMarket(String market) async {
    final messenger = ScaffoldMessenger.of(context);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('active_market', market);
    if (!mounted) return;
    setState(() {
      _selectedMarket = market;
      _marketVersion++;
    });

    messenger.showSnackBar(
      SnackBar(
        content: Text('تم تحويل السوق النشط إلى $market'),
        duration: const Duration(seconds: 1),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  Future<void> _checkAuth() async {
    final loggedIn = await api.isAuthenticated();
    if (mounted) {
      setState(() {
        _isLoggedIn = loggedIn;
        if (loggedIn) {
          _loadUserData();
        } else {
          _user = null;
        }
      });
    }
  }

  Future<void> _restoreAuthToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token != null && token.isNotEmpty) {
        api.setAuthToken(token);
      }
    } catch (_) {}
  }

  Future<void> _loadUserData() async {
    final user = await api.getUser();
    if (mounted) {
      setState(() {
        _user = user;
      });
    }
  }

  void _refreshAuth() {
    _checkAuth();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
          Navigator.of(context).pop();
          return;
        }
        if (_currentIndex != 0) {
          _setTabIndex(0);
          return;
        }
        final now = DateTime.now();
        if (_lastBackPressedAt == null ||
            now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
          _lastBackPressedAt = now;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('اضغط مرة أخرى للخروج من التطبيق'),
                duration: Duration(seconds: 2),
              ),
            );
          return;
        }
        SystemNavigator.pop();
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
        key: _scaffoldKey,
        drawer: _buildDrawer(),
        // ── Persistent AppBar with drawer toggle + command bar ──
        appBar: AppBar(
          backgroundColor: context.palette.surface,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.menu_rounded, color: context.palette.text),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          title: Text(
            'مساعد الاستثمار',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: context.palette.text,
            ),
          ),
          actions: [
            // Notification Bell
            StreamBuilder<int>(
              initialData: _notificationCount,
              stream: _notificationCountStream,
              builder: (context, snapshot) {
                final count = snapshot.data ?? 0;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      icon: Icon(Icons.notifications_rounded,
                          color: context.palette.text),
                      onPressed: () => _navigateTo(const NotificationsScreen()),
                    ),
                    if (count > 0)
                      Positioned(
                        top: 4,
                        left: 4,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            count > 99 ? '99+' : '$count',
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            // Market Selector Dropdown
            PopupMenuButton<String>(
              initialValue: _selectedMarket,
              onSelected: _changeMarket,
              color: Theme.of(context).colorScheme.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 8,
              shadowColor: Colors.black.withValues(alpha: 0.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: context.palette.border, width: 1),
              ),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: context.palette.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MarketBadgeWidget(
                        marketCode: _selectedMarket, height: 22, showCode: true),
                    const SizedBox(width: 2),
                    Icon(Icons.arrow_drop_down,
                        size: 16, color: context.palette.text),
                  ],
                ),
              ),
              itemBuilder: (context) => _loadingMarkets
                  ? [
                      const PopupMenuItem<String>(
                        enabled: false,
                        child: SizedBox(
                          width: 180,
                          height: 40,
                          child: Center(
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: AppColors.primary)),
                        ),
                      ),
                    ]
                  : _marketOptions.map((option) {
                      final isSelected = option.code == _selectedMarket;
                      return PopupMenuItem<String>(
                        value: option.code,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              MarketBadgeWidget(
                                marketCode: option.code,
                                height: 22,
                                showCode: true,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  option.label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? AppColors.primary
                                        : Theme.of(context)
                                            .colorScheme
                                            .onSurface,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
            ),
            IconButton(
              icon: Icon(Icons.search_rounded, color: context.palette.text),
              onPressed: _showCommandBar,
            ),
            // Theme toggle (dark / light) — 1 tap from anywhere
            Consumer(
              builder: (context, ref, _) {
                final isDark = ref.watch(darkModeProvider);
                return IconButton(
                  icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode,
                      color: context.palette.text),
                  tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
                  onPressed: () async {
                    final next = !isDark;
                    ref.read(darkModeProvider.notifier).state = next;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('dark_mode', next);
                  },
                );
              },
            ),
            if (_isLoggedIn)
              GestureDetector(
                onTap: () => _navigateTo(const SettingsScreen()),
                child: Container(
                  margin: const EdgeInsets.only(left: 8, right: 8),
                  // THEME-OVERHAUL: solid Emerald بدل gradient نيون
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.transparent,
                    child: Text(
                      _getUserInitials(_user),
                      style: const TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13),
                    ),
                  ),
                ),
              )
            else
              GestureDetector(
                onTap: () async {
                  await _navigateTo(const AuthScreen());
                  _refreshAuth();
                },
                child: Container(
                  margin: const EdgeInsets.only(left: 8, right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: const BoxDecoration(
                    gradient: AppColors.gradientPurplePink,
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  child: const Text(
                    '✨',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
          ],
        ),
        body: IndexedStack(
          index: _currentIndex.clamp(0, 3),
          children: List.generate(4, (index) => _buildTabScreen(index)),
        ),
        // THEME-OVERHAUL-2: إزالة FloatingActionButton المشوه (gradient نيون)
        // واستبداله بزر بحث أنيق في شريط العنوان العلوي (موجود في AppBar)
        // مفيش FAB — التطبيق المؤسسي مفيهوش أزرار عشوائية
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: context.palette.surface,
            border: Border(top: BorderSide(color: context.palette.border, width: 1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex.clamp(0, 3),
            onTap: _setTabIndex,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.transparent,
            elevation: 0,
            selectedItemColor: AppColors.primaryLight,
            unselectedItemColor: context.palette.textMuted,
            selectedFontSize: 11,
            unselectedFontSize: 10,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.today_rounded),
                activeIcon: Icon(Icons.today, color: AppColors.primaryGlow),
                label: 'اليوم',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.radar_rounded),
                activeIcon: Icon(Icons.radar, color: AppColors.primaryGlow),
                label: 'الرادار',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.show_chart_rounded),
                activeIcon: Icon(Icons.show_chart, color: AppColors.primaryGlow),
                label: 'الأسواق',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.account_balance_wallet_rounded),
                activeIcon: Icon(Icons.account_balance_wallet, color: AppColors.primaryGlow),
                label: 'محفظتي',
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  // ===========================================================================
  // Command Bar - Quick search & navigation
  // ===========================================================================
void _showCommandBar() {
    showDialog(
      context: context,
      builder: (ctx) => _CommandBarDialog(
        onNavigate: (screen) {
          Navigator.pop(ctx);
          _navigateTo(screen);
        },
        onSwitchTab: (index) {
          Navigator.pop(ctx);
          _setTabIndex(index);
        },
      ),
    );
  }

// ── Share Sheet ──
  void _showShareSheet(BuildContext context) {
    showShareSheet(context, 'مساعد الاستثمار', body: 'منصة ذكية للاستثمار في البورصة المصرية');
  }

  // ===========================================================================
  // Side Drawer (Categorized Tree Structure)
  // ===========================================================================
  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: context.palette.background,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Header — THEME-OVERHAUL: solid Emerald بدل gradient
            Container(
              padding: const EdgeInsets.fromLTRB(20, 50, 20, 20),
              decoration: const BoxDecoration(
                color: AppColors.primaryDark,  // Emerald-700 (solid, institutional)
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.trending_up_rounded,
                        color: AppColors.white, size: 28),
                  ),
                  const SizedBox(height: 12),
                  const Text('مساعد الاستثمار',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.white,
                          fontFamily: 'Cairo')),
                  const SizedBox(height: 4),
                  Text('منصة الاستثمار الذكية',
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.white.withValues(alpha: 0.8))),
                  if (_isLoggedIn && _user != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor:
                                AppColors.white.withValues(alpha: 0.3),
                            child: Text(
                              _getUserInitials(_user),
                              style: const TextStyle(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_user?.username ?? _user?.name ?? 'مستخدم',
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.white)),
                                Text(_user?.email ?? '',
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: AppColors.white
                                            .withValues(alpha: 0.7)),
                                    overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        _navigateTo(const AuthScreen());
                        _refreshAuth();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                            color: AppColors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8)),
                        child: const Row(
                          children: [
                            Icon(Icons.login, color: AppColors.white, size: 16),
                            SizedBox(width: 8),
                            Text('تسجيل الدخول',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.white)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 8),

            // ── FOCUS-5-TASKS (2026-10-01): تنبيهات أسهمك الشخصية ──
            // زرار بارز في أول الـ drawer — أول حاجة العميل يضغط عليها.
            // بياخده لـ MyBriefingScreen (محفظته + تنبيهاته + أخبار أسهمه).
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF047857), Color(0xFF10B981)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF047857).withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _navigateTo(const MyBriefingScreen()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.notifications_active,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'تنبيهات أسهمك',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'محفظتك + تنبيهات Exit Radar + أخبار أسهمك',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_left,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            // ── 1. الأصول الأخرى (غير الأسهم) ──
            _buildTreeCategory(
              title: 'الأصول الأخرى',
              icon: Icons.candlestick_chart_rounded,
              badgeCount: '3',
              accentColor: AppColors.quantumEmerald,
              children: [
                _buildTreeSubItem(Icons.diamond_rounded, 'الذهب والمعادن', () => _navigateTo(const MetalsScreen())),
                _buildTreeSubItem(Icons.currency_exchange_rounded, 'أسعار الصرف والعملات', () => _navigateTo(const CurrencyScreen())),
                _buildTreeSubItem(Icons.currency_bitcoin_rounded, 'العملات الرقمية', () => _navigateTo(const CryptoScreen())),
              ],
            ),

            // ── 2. الأدوات والتحليل ──
            _buildTreeCategory(
              title: 'الأدوات والتحليل',
              icon: Icons.auto_awesome_rounded,
              badgeCount: '4',
              accentColor: AppColors.quantumGold,
              children: [
                _buildTreeSubItem(Icons.psychology_rounded, 'التحليل بالذكاء الاصطناعي', () => _navigateTo(const AiAnalysisScreen())),
                _buildTreeSubItem(Icons.filter_alt_rounded, 'المسح الفني (Screener)', () => _navigateTo(const ScreenerScreen())),
                _buildTreeSubItem(Icons.science_rounded, 'مركز الأدوات والمختبر', () => _navigateTo(const ToolsHubScreen())),
                _buildTreeSubItem(Icons.fact_check_rounded, 'تقييم دقة التوقعات', () => _navigateTo(const PredictionPerformanceScreen())),
              ],
            ),

            // ── 3. المتابعة والتنبيهات ──
            _buildTreeCategory(
              title: 'المتابعة والأخبار',
              icon: Icons.notifications_active_rounded,
              badgeCount: '3',
              accentColor: AppColors.info,
              children: [
                _buildTreeSubItem(Icons.visibility_rounded, 'قائمة المراقبة', () => _navigateTo(const WatchlistScreen())),
                _buildTreeSubItem(Icons.notifications_active_rounded, 'مركز التنبيهات الموحّد', () => _navigateTo(const AlertsCenterScreen())),
                _buildTreeSubItem(Icons.newspaper_rounded, 'الأخبار العاجلة', () => _navigateTo(const NewsScreen())),
              ],
            ),

            Divider(color: context.palette.border, height: 20),

            // ── مجتمعنا وروابطنا ──
            _buildTreeCategory(
              title: 'مجتمعنا وروابطنا',
              icon: Icons.people_rounded,
              badgeCount: '5',
              accentColor: AppColors.info,
              children: [
                _buildTreeSubItem(Icons.language, 'الموقع الإلكتروني', () => OfficialLinks.openUrl(OfficialLinks.website)),
                _buildTreeSubItem(Icons.smart_toy_rounded, 'بوت التحليل على تليجرام', () => OfficialLinks.openUrl(OfficialLinks.telegramBot)),
                _buildTreeSubItem(Icons.send_rounded, 'قناة تليجرام', () => OfficialLinks.openUrl(OfficialLinks.telegram)),
                _buildTreeSubItem(Icons.chat_rounded, 'جروب واتساب', () => OfficialLinks.openUrl(OfficialLinks.whatsapp)),
                _buildTreeSubItem(Icons.facebook_rounded, 'صفحة فيسبوك', () => OfficialLinks.openUrl(OfficialLinks.facebook)),
              ],
            ),

            Divider(color: context.palette.border, height: 20),

            _buildTreeSubItem(Icons.card_membership_rounded, 'باقات الاشتراك والترقية', () => _navigateTo(const SubscriptionScreen())),
            _buildTreeSubItem(Icons.settings_rounded, 'الإعدادات العامة', () => _navigateTo(const SettingsScreen())),
            _buildTreeSubItem(Icons.share_rounded, 'مشاركة التطبيق', () => _showShareSheet(context)),
            _buildTreeSubItem(
              Icons.login, _isLoggedIn ? 'تسجيل الخروج' : 'تسجيل الدخول', () {
                if (_isLoggedIn) {
                  _handleLogout();
                } else {
                  _navigateTo(const AuthScreen()).then((_) => _refreshAuth());
                }
              },
            ),

            const SizedBox(height: 16),
            // FIX (FLUTTER-PROD-1): استخدم الإصدار الفعلي من pubspec (3.0.1+44)
            // بدل ما نظهر '2.0.2' القديم
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'الإصدار 3.1.1+46 • © 2026 مساعد الاستثمار',
                style: TextStyle(fontSize: 10, color: context.palette.textMuted),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTreeCategory({
    required String title,
    required IconData icon,
    required String badgeCount,
    required Color accentColor,
    required List<Widget> children,
  }) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accentColor.withValues(alpha: 0.3)),
          ),
          child: Icon(icon, color: accentColor, size: 20),
        ),
        title: Text(
          title,
          style: TextStyle(color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 13),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            badgeCount,
            style: TextStyle(color: accentColor, fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ),
        children: children,
      ),
    );
  }

  Widget _buildTreeSubItem(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      contentPadding: const EdgeInsets.only(right: 28, left: 16),
      leading: Icon(icon, color: context.palette.textSecondary, size: 18),
      title: Text(
        title,
        style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
      ),
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
    );
  }

  // THEME-OVERHAUL-2: _showQuickHubModal + _buildQuickHubTile اتـ شالتهم
  // (كانوا بـ يستخدموا مع FloatingActionButton المشوه اللي شيلناه)

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تسجيل الخروج'),
          content: const Text('هل تريد تسجيل الخروج من حسابك؟'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style:
                  ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
              child:
                  const Text('خروج', style: TextStyle(color: AppColors.white)),
            ),
          ],
        ),
      ),
    );
    if (confirm == true) {
      await api.logout();
      setState(() {
        _user = null;
        _isLoggedIn = false;
      });
      if (mounted) Navigator.pop(context); // Close drawer
    }
  }

  String _getUserInitials(User? user) {
    if (user == null) return 'U';
    final String displayName = user.username ?? user.email;
    if (displayName.isEmpty) return 'U';
    return displayName[0].toUpperCase();
  }

  Future<void> _navigateTo(Widget screen) async {
    Navigator.pop(context); // Close drawer if open
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _refreshAuth(); // Refresh auth state when returning
  }
}

class _MarketOption {
  final String code;
  final String label;

  const _MarketOption(this.code, this.label);
}

// ===========================================================================
// Command Bar Dialog - Quick search & navigation palette
// ===========================================================================
class _CommandBarDialog extends StatefulWidget {
  final void Function(Widget screen) onNavigate;
  final void Function(int index) onSwitchTab;

  const _CommandBarDialog(
      {required this.onNavigate, required this.onSwitchTab});

  @override
  State<_CommandBarDialog> createState() => _CommandBarDialogState();
}

class _CommandBarDialogState extends State<_CommandBarDialog> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  final List<_CommandAction> _actions = [
    // Quick Access
    _CommandAction('قائمة المراقبة', Icons.visibility_outlined,
        Icons.visibility, () => const WatchlistScreen(), null),
    _CommandAction('تاريخ الأسهم', Icons.history, Icons.history,
        () => const StockHistoryScreen(ticker: 'EGX'), null),
    // Markets
    _CommandAction('الأسهم', Icons.trending_up, Icons.trending_up, null, 1),
    _CommandAction('الكريبتو', Icons.currency_bitcoin_outlined,
        Icons.currency_bitcoin, () => const CryptoScreen(), null),
    _CommandAction('العملات', Icons.swap_horiz, Icons.swap_horiz,
        () => const CurrencyScreen(), null),
    _CommandAction('الذهب والمعادن', Icons.toll_outlined, Icons.toll,
        () => const MetalsScreen(), null),
    // Analysis
    _CommandAction('التوقعات', Icons.lightbulb_outline, Icons.lightbulb,
        () => const RecommendationsScreen(), null),
    _CommandAction('حاسبة الزكاة', Icons.calculate_outlined, Icons.calculate,
        () => const ZakatScreen(), null),
    _CommandAction('تحليل AI', Icons.auto_awesome_outlined, Icons.auto_awesome,
        () => const AiAnalysisScreen(), null),
    _CommandAction('التعلم واختبار الاستراتيجيات', Icons.analytics_outlined,
        Icons.analytics, () => const LearningBacktestScreen(), null),
    // Advanced Tools (NEW)
    _CommandAction('المسح المتعدد', Icons.grid_view_outlined, Icons.grid_view,
        () => const ScreenerScreen(), null),
    _CommandAction('الشارت التفاعلي', Icons.candlestick_chart_outlined,
        Icons.candlestick_chart, () => const TradingChartScreen(ticker: 'EGX'), null),
    _CommandAction('محاكاة التداول', Icons.science_outlined, Icons.science,
        () => const SimulationScreen(), null),
    _CommandAction('تقييم التوقعات', Icons.fact_check_outlined,
        Icons.fact_check, () => const PredictionPerformanceScreen(), null),
    _CommandAction('يومية التداول', Icons.menu_book_outlined, Icons.menu_book,
        () => const TradingJournalScreen(), null),
    _CommandAction('التلاقي الذكي', Icons.hub_outlined, Icons.hub,
        () => const SmartConfluenceScreen(), null),
    _CommandAction('المراقبة اللحظية', Icons.radar_outlined, Icons.radar,
        () => const LiveMonitorScreen(), null),
    // Account
    _CommandAction('المحفظة', Icons.wallet_outlined, Icons.wallet, null, 3),
    _CommandAction('الاشتراكات', Icons.card_membership_outlined,
        Icons.card_membership, () => const SubscriptionScreen(), null),
    _CommandAction('الإعدادات', Icons.settings_outlined, Icons.settings,
        () => const SettingsScreen(), null),
    _CommandAction('تسجيل الدخول', Icons.login, Icons.login,
        () => const AuthScreen(), null),
    _CommandAction('فتح الموقع', Icons.language, Icons.language,
        () => const WebViewScreen(), null),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<_CommandAction> get _filtered {
    if (_query.isEmpty) return _actions;
    return _actions.where((a) => a.label.contains(_query)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
            maxWidth: MediaQuery.of(context).size.width * 0.9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Search field
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [AppColors.primaryDark, AppColors.primary]),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search, color: AppColors.white),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        autofocus: true,
                        style: const TextStyle(
                            color: AppColors.white, fontSize: 16),
                        decoration: InputDecoration(
                          hintText: 'ابحث أو اختر إجراء...',
                          hintStyle: TextStyle(
                              color: AppColors.white.withValues(alpha: 0.6)),
                          border: InputBorder.none,
                        ),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              // Actions grid
              Flexible(
                child: GridView.count(
                  crossAxisCount: 3,
                  padding: const EdgeInsets.all(16),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  shrinkWrap: true,
                  childAspectRatio: 1.1,
                  children: filtered.map((action) {
                    return InkWell(
                      onTap: () {
                        if (action.screenBuilder != null) {
                          widget.onNavigate(action.screenBuilder!());
                        } else if (action.tabIndex != null) {
                          widget.onSwitchTab(action.tabIndex!);
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.palette.border),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.primaryMuted,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(action.icon,
                                  size: 22, color: AppColors.primary),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              action.label,
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w600),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommandAction {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Widget Function()? screenBuilder;
  final int? tabIndex;

  _CommandAction(this.label, this.icon, this.activeIcon, this.screenBuilder,
      this.tabIndex);
}
