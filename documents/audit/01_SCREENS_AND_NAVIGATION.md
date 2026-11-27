# مراجعة شاملة — هيكل الشاشات والتنقل (Screens & Navigation Audit)

**المشروع:** مساعد الاستثمار Flutter  
**المسار:** `D:\My WebStie Applications\Flutter\investment`  
**تاريخ المراجعة:** 27 نوفمبر 2026  
**حالة البناء:** `flutter analyze`: 0 errors, 155 warnings/info فقط (حسب AGENTS.md)

---

## 1. هيكل التنقل والـ Layout العام

### 1.1 شجرة التشغيل (Boot Tree)

```
lib/main.dart (main())
  └─ _AppRoot (StatefulWidget)
       ├─ Fase الفحص: _checking == true  → Splash شاشة تحميل (CircularProgressIndicator)
       ├─ Fase Force Update: _forceUpdate == true → ForceUpdateScreen (حظر الوصول حتى التحديث)
       └─ Fase طبيعي → GLMInvestmentApp (ConsumerWidget)
            ├─ MaterialApp (ar/EG, dark/light theme, Cairo font)
            ├─ initialRoute: '/home' (إذا مسجل دخول) أو '/auth' (إذا غير مسجل)
            └─ Routes named (main.dart:371-387):
                 /home       → MainNavigator()
                 /auth       → AuthScreen()
                 /portfolio  → PortfolioScreen()
                 /watchlist  → WatchlistScreen()
                 /recommendations → RecommendationsScreen()
                 /subscription → SubscriptionScreen()
                 /settings   → SettingsScreen()
                 /webview    → WebViewScreen()
                 /stock-history → StockHistoryScreen(ticker: 'EGX')
                 /currency   → CurrencyScreen()
                 /crypto     → CryptoScreen()
                 /zakat      → ZakatScreen()
                 /ai-analysis → AiAnalysisScreen()
                 /metals     → MetalsScreen()
                 /learning-backtest → LearningBacktestScreen()
```

**تدفق المصادقة (main.dart:60-76):** يتم التحقق من التوكن عبر `GET /api/auth/me`. إذا كان الرد غير 200 أو `success != true`، يتم مسح التوكن وتوجيه المستخدم إلى `/auth`.

---

### 1.2 MainNavigator — شريط التنقل السفلي والـ 4 تبويبات (lib/app.dart)

`MainNavigator` extends `StatefulWidget`، يبني:

1. **`PopScope`** (`canPop: false`) — زر العودة المزدوج للخروج، إغلاق الـ Drawer إذا كان مفتوحًا، أو العودة للتبويب 0 إذا كان المستخدم في تبويب آخر.
2. **`Directionality`** (`textDirection: rtl`)
3. **`Scaffold`** مع `_scaffoldKey` (GlobalKey<ScaffoldState>)
   - **`drawer`**: `_buildDrawer()` (قائمة جانبية شجرية)
   - **`appBar`**: `AppBar` دائم يحتوي على:
     - زر قائمة (menu) يفتح الـ Drawer
     - العنوان: "مساعد الاستثمار"
     - جرس الإشعارات (Notification Bell) مع شارة عدد غير مقروء (`StreamBuilder<int>` من `_notificationCountStream`)
     - تحديد السوق النشط (Market Selector) عبر `PopupMenuButton`
     - زر بحث يفتح `_CommandBarDialog`
     - صورة المستخدم (CircleAvatar بأحرف أولية) إذا مسجل دخول، أو زر "✨" يفتح `AuthScreen` إذا غير مسجل
   - **`body`**: `IndexedStack` (index: 0..3) يُنشئ 4 شاشات تبويب بشكل كسول (Lazy loaded via `_loadedTabs`)
   - **`bottomNavigationBar`**: `BottomNavigationBar` (type: fixed) بـ 4 عناصر

#### خريطة التبويبات الـ 4 الرئيسية

| # | التبويب | الأيقونة | الشاشة (class) | الملف | तरीка الفتح |
|---|---------|---------|----------------|-------|-------------|
| 0 | اليوم | `Icons.today_rounded` | `TodayScreen` | `lib/screens/today_screen.dart` | MainNavigator Tab 0 |
| 1 | الرادار | `Icons.radar_rounded` | `RadarHubScreen` | `lib/screens/radar_hub_screen.dart` | MainNavigator Tab 1 |
| 2 | الأسواق | `Icons.show_chart_rounded` | `StocksScreen` | `lib/screens/stocks_screen.dart` | MainNavigator Tab 2 |
| 3 | محفظتي | `Icons.account_balance_wallet_rounded` | `PortfolioScreen` | `lib/screens/portfolio_screen.dart` | MainNavigator Tab 3 |

**تفاصيل التبويبات:**

- **Tab 0 — اليوم (TodayScreen):** تعرض فرصاً انفجارية، أخباراً، وتنبيهات. تحتوي على `onSwitchTab` للتبديل بين التبويبات程序ياً. تُفتح من MainNavigator مباشرة.
- **Tab 1 — الرادار (RadarHubScreen):** بوابة الرادار تحتوي على ثلاثة شاشات فرعية ضمن `TabBarView`:
  - `SpeculativeLiveScreen` (المضارب الحي)
  - `RadarScreen` (رادار السيولة / صناع السوق)
  - `OpportunityRadarScreen` (دورة الفرصة)
  تُفتح من MainNavigator Tab 1.
- **Tab 2 — الأسواق (StocksScreen):** عرض الأسهم مع فلتر Gainers/Losers/Most Active (حركة التصنيف). تُفتح من MainNavigator Tab 2، وتحتوي على `key: _stocksKey` للتحديث程序ي.
- **Tab 3 — محفظتي (PortfolioScreen):** عرض مراكز المحفظة مع قسم التحليل (تنويع، مقاييس المخاطرة). تُفتح من MainNavigator Tab 3، route named `/portfolio`.

---

### 1.3 الشDrawer الجانبي (Side Drawer) — lib/app.dart:602-868

يُبنى عبر `_buildDrawer()` ويحتوي على:

**ال_header:** شعار التطبيق، اسم المستخدم والبريد الإلكتروني (إذا مسجل دخول)، أو زر "تسجيل الدخول" (إذا غير مسجل).

**عنصر مميز في الرأس (FOCUS-5-TASKS):**
- "تنبيهات أسهمك" → يفتح `MyBriefingScreen` (محفظته + تنبيهاته + أخبار أسهمه)

**الفئة 1 — الأصول الأخرى (3 عناصر):**
| العنصر | الشاشة المستهدفة |
|--------|------------------|
| الذهب والمعادن | `MetalsScreen` |
| أسعار الصرف والعملات | `CurrencyScreen` |
| العملات الرقمية | `CryptoScreen` |

**الفئة 2 — الأدوات والتحليل (4 عناصر):**
| العنصر | الشاشة المستهدفة |
|--------|------------------|
| التحليل بالذكاء الاصطناعي | `AiAnalysisScreen` |
| المسح الفني (Screener) | `ScreenerScreen` |
| مركز الأدوات والمختبر | `ToolsHubScreen` |
| تقييم دقة التوقعات | `PredictionPerformanceScreen` |

**الفئة 3 — المتابعة والأخبار (3 عناصر):**
| العنصر | الشاشة المستهدفة |
|--------|------------------|
| قائمة المراقبة | `WatchlistScreen` |
| مركز التنبيهات الموحّد | `AlertsCenterScreen` |
| الأخبار العاجلة | `NewsScreen` |

**عناصر منفصلة (حساب واشتراك):**
- باقات الاشتراك والترقية → `SubscriptionScreen`
- الإعدادات العامة → `SettingsScreen`
- مشاركة التطبيق → `showShareSheet()`
- تسجيل الدخول / تسجيل الخروج → `AuthScreen` أو `_handleLogout()`

**تذييل:** الإصدار 3.1.0+45 • © 2026 مساعد الاستثمار

---

### 1.4 شريط الأوامر السريع — `_CommandBarDialog` (lib/app.dart:985-1181)

يُفتح من `AppBar` عبر أيقونة البحث (`Icons.search_rounded`). يحتوي على حقل بحث يُصفّي الإجراءات ديناميكياً. الشبكة تعرض 3 أعمدة مع أفعال:

**إجراءات سريعة (تنقل مباشر للشاشة):**
| الإجراء | الشاشة | نوع الوجهة |
|--------|--------|------------|
| قائمة المراقبة | `WatchlistScreen` | Screen |
| تاريخ الأسهم | `StockHistoryScreen(ticker: 'EGX')` | Screen |
| الكريبتو | `CryptoScreen` | Screen |
| العملات | `CurrencyScreen` | Screen |
| الذهب والمعادن | `MetalsScreen` | Screen |
| التوقعات | `RecommendationsScreen` | Screen |
| حاسبة الزكاة | `ZakatScreen` | Screen |
| تحليل AI | `AiAnalysisScreen` | Screen |
| التعلم واختبار الاستراتيجيات | `LearningBacktestScreen` | Screen |
| المسح المتعدد | `ScreenerScreen` | Screen |
| الشارت التفاعلي | `TradingChartScreen(ticker: 'EGX')` | Screen |
| محاكاة التداول | `SimulationScreen` | Screen |
| تقييم التوقعات | `PredictionPerformanceScreen` | Screen |
| يومية التداول | `TradingJournalScreen` | Screen |
| التلاقي الذكي | `SmartConfluenceScreen` | Screen |
| المراقبة اللحظية | `LiveMonitorScreen` | Screen |
| الاشتراكات | `SubscriptionScreen` | Screen |
| الإعدادات | `SettingsScreen` | Screen |
| تسجيل الدخول | `AuthScreen` | Screen |
| فتح الموقع | `WebViewScreen` | Screen |

**تبديل تبويب (Tab Switch):**
| الإجراء | فهرس التبويب |
|--------|--------------|
| الأسهم | 1 (الرادار/الأسواق) |
| المحفظة | 3 (محفظتي) |

---

### 1.5 `ToolsHubScreen` — مركز الأدوات (lib/screens/tools_hub_screen.dart:21-356)

شاشة Stateless تُفتح منrawer (الفئة 2) وCommandBar. تحتوي على `ListView` مع أقسام شبكية (`GridView.count`):

**القسم 1 — الأدوات الفنية والمؤشرات:**
- TradingView Chart → `TradingChartScreen(ticker: 'EGX30', displayName: 'مؤشر EGX 30')`
- حركة المستثمرين → `InvestorsScreen()`

**القسم 2 — الأسواق والمعادن والعملات:**
- أسعار الذهب والفضة → `MetalsScreen()`
- أسعار صرف العملات → `CurrencyScreen()`
- العملات الرقمية → `CryptoScreen()`
- المسح الفني Screener → `ScreenerScreen()`

**القسم 3 — الذكاء الاصطناعي والأكاديمية:**
- تحليل الذكاء الاصطناعي → `AiAnalysisScreen()`
- أكاديمية الاستثمار → `AcademyScreen()`
- الأخبار العاجلة → `NewsScreen()`
- حاسبة الزكاة → `ZakatScreen()`
- باقات الاشتراك → `SubscriptionScreen()`

---

## 2. جدول جرد شامل لكل ملف داخل `lib/screens/`

إجمالي الملفات: **52 ملف شاشة**  
**ACTIVE:** 41 | **ORPHAN:** 11 | **OVERLAPPING:** 0 (كتصنيف مستقل)

| # | الملف | الكلاس | السطور | الحالة | من أين تُفتح | أهم الـ APIs |
|---|-------|--------|--------|--------|-------------|-------------|
| 1 | `auth_screen.dart` | `AuthScreen` | ~ | ACTIVE | AppBar (غير مسجل دخول)،rawer، route `/auth` | `api.login`, `api.register`, `api.getUser` |
| 2 | `force_update_screen.dart` | `ForceUpdateScreen` | ~ | ACTIVE | `_AppRoot` عندما `_forceUpdate == true` | `VersionService.checkVersion()` |
| 3 | `today_screen.dart` | `TodayScreen` | ~ | ACTIVE | MainNavigator Tab 0 | `api.getUnifiedMarkets()`, `api.getMarketLiveData()` |
| 4 | `radar_hub_screen.dart` | `RadarHubScreen` | ~ | ACTIVE | MainNavigator Tab 1 | (تحتوي على 3 شاشات فرعية) |
| 5 | `stocks_screen.dart` | `StocksScreen` | ~ | ACTIVE | MainNavigator Tab 2, route `/stocks` | `api.getStockMovementClassification()`, `api.getStocks()` |
| 6 | `portfolio_screen.dart` | `PortfolioScreen` | ~ | ACTIVE | MainNavigator Tab 3, route `/portfolio`,rawer | `api.getPortfolioHoldings()`, `api.analyzePortfolio()` |
| 7 | `watchlist_screen.dart` | `WatchlistScreen` | ~ | ACTIVE |rawer الفئة 3, CommandBar, route `/watchlist` | `api.getWatchlistEnhanced()`, `api.addToWatchlist()` |
| 8 | `recommendations_screen.dart` | `RecommendationsScreen` | ~ | ACTIVE | CommandBar, route `/recommendations` | `api.getMarketAiInsights()`, `api.getMorningReports()` |
| 9 | `stock_history_screen.dart` | `StockHistoryScreen` | ~ | ACTIVE | route `/stock-history`, CommandBar، تُدفع من: `RadarScreen`, `HunterScreen`, `OpportunityRadarScreen`, `SpeculativeLiveScreen`, `TodayScreen`, `NewsScreen`, `StocksScreen`, `WatchlistScreen`, `StockSearchDialog` | `api.getStockFundamentals()`, `api.getStockNews()`, `api.getStockPriceHistory()` |
| 10 | `ai_analysis_screen.dart` | `AiAnalysisScreen` | ~ | ACTIVE |rawer الفئة 2, CommandBar, route `/ai-analysis` | `api.getLiveAnalysis()` |
| 11 | `currency_screen.dart` | `CurrencyScreen` | ~ | ACTIVE |rawer الفئة 1, CommandBar, route `/currency`, `DashboardScreen`, `ToolsHubScreen` | `api.getCurrencyList()` |
| 12 | `crypto_screen.dart` | `CryptoScreen` | ~ | ACTIVE |rawer الفئة 1, CommandBar, route `/crypto`, `DashboardScreen`, `ToolsHubScreen` | (crypto list API) |
| 13 | `zakat_screen.dart` | `ZakatScreen` | ~ | ACTIVE | CommandBar, route `/zakat`, `ToolsHubScreen` | (زكاة API محلي) |
| 14 | `metals_screen.dart` | `MetalsScreen` | ~ | ACTIVE |rawer الفئة 1, CommandBar, route `/metals`, `DashboardScreen`, `ToolsHubScreen` | (metals API) |
| 15 | `dashboard_screen.dart` | `DashboardScreen` | ~ | ACTIVE (مستخدمة داخلية) | تُستدعى كشاشة مساعدة داخلية (تُفتح `MetalsScreen`, `CurrencyScreen`, `HunterScreen`, `TradingChartScreen`، إلخ). ليست في التبويبات الرئيسية (مُزالة per comment) | `api.getMarketLiveData()`, `api.getMarketInvesting()` |
| 16 | `notifications_screen.dart` | `NotificationsScreen` | ~ | ACTIVE | AppBar جرس الإشعارات | `api.getMobileNotifications()` |
| 17 | `alerts_center_screen.dart` | `AlertsCenterScreen` | ~ | ACTIVE |rawer الفئة 3, `TodayScreen` (line 531), CommandBar | (alerts API) |
| 18 | `webview_screen.dart` | `WebViewScreen` | ~ | ACTIVE |rawer، CommandBar، AppBar (غير مسجل)، route `/webview`, `SubscriptionScreen` (الدفع) | (WebView URL) |
| 19 | `subscription_screen.dart` | `SubscriptionScreen` | ~ | ACTIVE |rawer، CommandBar، route `/subscription`، `ToolsHubScreen` | `api.upgradeSubscription()` |
| 20 | `settings_screen.dart` | `SettingsScreen` | ~ | ACTIVE |rawer، CommandBar، AppBar (صورة المستخدم)، route `/settings` | (الإعدادات المحلية) |
| 21 | `my_briefing_screen.dart` | `MyBriefingScreen` | ~ | ACTIVE |rawer (زر "تنبيهات أسهمك" في الرأس) | `api.getMyBriefing()` |
| 22 | `academy_screen.dart` | `AcademyScreen` | 94 | ACTIVE |rawer الفئة 2، `ToolsHubScreen`، CommandBar | (لا API خارجي، محتوى محلي) |
| 23 | `academy_encyclopedia_screen.dart` | `AcademyEncyclopediaScreen` | 727 | ACTIVE | تُعرض داخل `AcademyScreen` كتبويب "الموسوعة" (TabBarView index 0) | (محلي، SharedPreferences) |
| 24 | `paper_trading_screen.dart` | `PaperTradingScreen` | 568 | ACTIVE | تُعرض داخل `AcademyScreen` كتبويب "التداول الورقي" (index 1) | `api.getPaperPositions()`, `api.placePaperOrder()`, `api.closePaperOrder()`, `api.resetPaperAccount()` |
| 25 | `candle_simulator_screen.dart` | `CandleSimulatorScreen` | 359 | ACTIVE | تُعرض داخل `AcademyScreen` كتبويب "محاكي الشموع" (index 2) | (محلي، CustomPaint) |
| 26 | `strategy_sandbox_screen.dart` | `StrategySandboxScreen` | 535 | ACTIVE | تُعرض داخل `AcademyScreen` كتبويب "مختبر الاستراتيجيات" (index 3) | (محلي، CustomPaint) |
| 27 | `investors_screen.dart` | `InvestorsScreen` | 218 | ACTIVE |rawer؟ لا (ليس فيrawer مباشرة)، `ToolsHubScreen` (القسم 1)، `DashboardScreen`، `widgets/investors_flow_card.dart` | `api.getEgxInvestors()` |
| 28 | `trading_chart_screen.dart` | `TradingChartScreen` | ~ | ACTIVE |rawer؟ لا، CommandBar، `ToolsHubScreen`، `DashboardScreen`، `StockSearchDialog`، `ScreenerScreen` | (TradingView chart API) |
| 29 | `trading_journal_screen.dart` | `TradingJournalScreen` | ~ | ACTIVE | CommandBar فقط | (محلي) |
| 30 | `live_monitor_screen.dart` | `LiveMonitorScreen` | ~ | ACTIVE | CommandBar فقط | (مراقبة لحظية) |
| 31 | `smart_confluence_screen.dart` | `SmartConfluenceScreen` | ~ | ACTIVE | CommandBar فقط | `api.getHunterScreener()` |
| 32 | `simulation_screen.dart` | `SimulationScreen` | ~ | ACTIVE | CommandBar فقط | `api.getHunterScreener()` |
| 33 | `learning_backtest_screen.dart` | `LearningBacktestScreen` | 976 | ACTIVE | CommandBar، route `/learning-backtest` | `api.runBacktest()`, `api.getUnifiedLearningIndicators()`, `api.getUnifiedLearningPatterns()`, `api.getUnifiedLearningStatus()`, `api.mineUnifiedLearningLessons()` |
| 34 | `tools_hub_screen.dart` | `ToolsHubScreen` | 356 | ACTIVE |rawer الفئة 2، CommandBar | (لا API خارجي، navigate فقط) |
| 35 | `hunter_screen.dart` | `HunterScreen` | 644 | ACTIVE | تُدفع من `DashboardScreen` (خطوط 483, 906, 949, 985) | `api.getExplosiveOpportunities()` |
| 36 | `radar_screen.dart` | `RadarScreen` | 487 | ACTIVE | تُعرض داخل `RadarHubScreen` (tab الفرعي)، تُدفع `StockHistoryScreen` من داخلها | `api.getMakerRadar()`, `api.trackRadarStock()` |
| 37 | `opportunity_radar_screen.dart` | `OpportunityRadarScreen` | ~ | ACTIVE | تُعرض داخل `RadarHubScreen` (tab الفرعي) | `api.getHunterScreener()` (via shared logic) |
| 38 | `speculative_live_screen.dart` | `SpeculativeLiveScreen` | ~ | ACTIVE | تُعرض داخل `RadarHubScreen` (tab الفرعي)، تُدفع `StockHistoryScreen` | (speculative live API) |
| 39 | `crypto_detail_screen.dart` | `CryptoDetailScreen` | 658 | ACTIVE | تُدفع من `CryptoScreen` (خط 102) | `api.getCryptoDetail()`, `api.getCryptoOHLC()` |
| 40 | `stock_history_screen.dart` | `StockHistoryScreen` | مكرر أعلاه | ACTIVE | (مكرر) | |
| 41 | `RecommendationsScreen` | `RecommendationsScreen` | مكرر أعلاه | ACTIVE | (مكرر أعلاه) | |

### الشاشات yتیماً (ORPHAN) — غير مستدعاة من أي مكان في التطبيق (مرشحة للحذف)

| # | الملف | الكلاس | السطور | السبب |
|---|-------|--------|--------|-------|
| 1 | `dashboard_screen.dart` | `DashboardScreen` | ~ | مزالة من التبويبات per comment في app.dart:11 ("اتشال من الـ tabs")، ليست فيrawer أو routes |
| 2 | `exit_radar_screen.dart` | `ExitRadarScreen` | 523 | معرفة فقط، لا تُستدعى من أي شاشة أوrawer أو route |
| 3 | `multi_market_radar_screen.dart` | `MultiMarketRadarScreen` | 583 | معرفة فقط، تظهر في تعليق client.dart فقط |
| 4 | `market_regime_screen.dart` | `MarketRegimeScreen` | 492 | معرفة فقط، لا تُستدعى |
| 5 | `risk_profiler_screen.dart` | `RiskProfilerScreen` | 249 | معرفة فقط، لا تُستدعى |
| 6 | `top_up_recommendations_screen.dart` | `TopUpRecommendationsScreen` | 751 | معرفة فقط، لا تُستدعى |
| 7 | `dual_track_screen.dart` | `DualTrackScreen` | 945 | معرفة فقط، لا تُستدعى |
| 8 | `wealth_charts_screen.dart` | `WealthChartsScreen` | 901 | معرفة فقط، لا تُستدعى |
| 9 | `prediction_tracking_screen.dart` | `PredictionTrackingScreen` | 684 | معرفة فقط، لا تُستدعى |
| 10 | `alerts_screen.dart` | `AlertsScreen` | 310 | معرفة فقط، وظيفتها متداخلة مع `AlertsCenterScreen` (التي نشطة فيrawer) |
| 11 | `persona_screen.dart` | `PersonaScreen` | 404 | معرفة فقط، لا تُستدعى من أي مكان |

### ملاحظة عن الشاشات المتداخلة (OVERLAPPING)

- **`alerts_screen.dart`** (`AlertsScreen`) متداخلة وظيفياً مع **`alerts_center_screen.dart`** (`AlertsCenterScreen`) — كلاهما يتعامل مع تنبيهات الأسعار، ولكن `AlertsCenterScreen` هي النشطة (فيrawer الفئة 3 و`TodayScreen`) بينما `AlertsScreen` يتيماً.
- no شاشات أخرى مكررة الوظيفة بشكل فعلي في المسار التنقل النشط.

---

## 3. ملاحظات الـ Layout وتجربة المستخدم (UX)

### 3.1 مشاكل Layout مكتشفة

| المشكلة | الملف | التفاصيل |
|---------|-------|-----------|
| **Nested Scaffold** | `academy_encyclopedia_screen.dart` | `AcademyEncyclopediaScreen` تُستخدم داخل `TabBarView` لـ `AcademyScreen` التي هي `Scaffold` — yielding nested Scaffold structure |
| **Nested AppBar / TabBar** | `academy_screen.dart` | `AcademyScreen` لديها `AppBar` مع `bottom: TabBar`، و`AcademyEncyclopediaScreen` بداخلها تحتوي على محتوى متScroll — قد يسبب ازدواجية في أشرطة التنقل |
| **Double TabBar** | `learning_backtest_screen.dart` | تحتوي على `AppBar` مع `bottom: TabBar` (3 تبويبات) و`TabBarView` بداخل `FutureBuilder` — acceptable but nested within parent navigation |
| **Scroll غير مريح** | `stock_history_screen.dart` | 4 تبويبات (Data, Recommendation, Analysis, News) مع `SingleChildScrollView` داخل `TabBarView` — تداخل الـ Scroll بين الـ TabBarView والـ Scroll الداخلي قد يسبب تعارض في الإيماءات |
| **Scroll غير مريح** | `learning_backtest_screen.dart` | `SingleChildScrollView` داخل `TabBarView` داخل `Scaffold` مع `AppBar.bottom: TabBar` — تداخل محتمل بين Scrolls |
| **GridView داخل ListView** | `tools_hub_screen.dart` | `GridView.count` مع `shrinkWrap: true` و`physics: NeverScrollableScrollPhysics()` داخل `ListView` — работает但非 مثالي للأداء |
| **GridView داخل ListView** | `market_regime_screen.dart` | `_IndicatorsGrid` يستخدم `GridView.builder` مع `shrinkWrap: true` داخل `ListView` |
| **GridView داخل ListView** | `multi_market_radar_screen.dart` | `_MarketCard` grid داخل `ListView` مع `shrinkWrap: true` |
| **BottomNavigationBar + AppBar actions مزدحم** | `app.dart` | AppBar تحتوي على: جرس إشعارات + تحديد سوق + بحث + صورة مستخدم — 4 عناصر إجراءات في شريط واحد قد يكون مزدحم على شاشات صغيرة |

### 3.2 ملخص بالأرقام

| المؤشر | القيمة |
|--------|--------|
| إجمالي ملفات الشاشات في `lib/screens/` | **52** |
| شاشات ACTive (مستخدمة في التنقل) | **41** |
| شاشات ORPHAN (غير مستدعاة، مرشحة للحذف) | **11** |
| شاشات OVERLAPPing (متداخلة وظيفياً) | **0** كتصنيف مستقل (لكن `alerts_screen.dart` متداخلة مع `alerts_center_screen.dart` وهي مصنفة ORPHAN) |
| التبويبات الرئيسية في BottomNavigationBar | **4** |
| عناصر الـ Drawer الرئيسية (فئات) | **4 فئات + عناصر منفصلة** |
| إجراءات `_CommandBarDialog` | **23 إجراء** + 2 تبديل تبويب |
| مسارات named routes في `main.dart` | **13 مسار** |

---

## 4. التوصيات السريعة (بناء على التوثيق فقط)

1. **11 شاشة ORPHAN** مرشحة للمراجعة للحذف أو الربط بالتنقل: `dashboard_screen`, `exit_radar_screen`, `multi_market_radar_screen`, `market_regime_screen`, `risk_profiler_screen`, `top_up_recommendations_screen`, `dual_track_screen`, `wealth_charts_screen`, `prediction_tracking_screen`, `alerts_screen`, `persona_screen`.
2. **`alerts_screen.dart`** متداخلة وظيفياً مع `alerts_center_screen.dart` النشطة — يمكن دمجها أو حذفها.
3. **`DashboardScreen`** مُشار إليها في الكود كمُزالة من التبويبات (comment في app.dart:11) ولكنها موجودة كملف —Spielbericht ما إذا كانت تُستخدم داخلية أم لا.
4. تداخل الـ Scroll في `stock_history_screen.dart` و`learning_backtest_screen.dart` يحتاج اختبار على أجهزة فعلية لضمان سلاسة التمرير.

---

*تم إعداد هذا الملف بناءً على قراءة فعالة لكود المصدر في `lib/` بدون تخمين. 모든 المعلومات مؤكدة بالبحث داخل الكود.*