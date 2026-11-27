# تدقيق الوحدات والمظهر والأصول — investment_assistant Flutter

**المسار:** `D:\My WebStie Applications\Flutter\investment`
**الإصدار:** 3.1.0+45 (من pubspec.yaml)
**النطاق:** `lib/widgets/`, `lib/core/`, `lib/theme/`, `assets/`
**طبيعة العمل:** قراءة وتحليل فقط — لا تعديل ولا حذف لأي كود أو أصل.

---

## 1. جرد ملفات `lib/widgets/` (22 ملفاً)

الجدول أدناه يُسجّل كل ملف، وظيفته، المستدعين (USED) أو حالته غير مستخدم (UNUSED — مرشح للحذف).

| # | اسم الملف | الفئات/الويدجتات المحتواة | الوظيفة | مستخدم في (USED) | الحالة |
|---|-----------|--------------------------|---------|-------------------|--------|
| 1 | `app_card.dart` | `AppCard`, `AppCardHeader` | بطاقة موحدة موحدة الرأس والبدن مع دعم النقر والظل والحدود | `lib\screens\dashboard_screen.dart:892` | **USED** |
| 2 | `app_custom_app_bar.dart` | `AppCustomAppBar` | شريط تطبيق مخصص يعرض زر رجوع للشاشات الفرعية أو زر قائمة للشاشات الرئيسية | غير موجود كاستدعاء فعلي (يُذكر فقط في تعليقات الملف نفسه) | **UNUSED** |
| 3 | `bubble_buttons.dart` | `BubbleButton`, `BubbleFloatingButton`, `BubbleActionMenu`, `FloatingActionBubble` | أزرار عائمة ذات شكل فقعري وقائمة إجراءات منبثقة | غير موجود في أي شاشة أخرى | **UNUSED** |
| 4 | `daily_intelligence_card.dart` | `DailyIntelligenceCard` | بطاقة ذكاء يومي بثلاث تبويبات (نبض عالمي، إجراءات وإشاعات، تدفقات مستثمرين) | `lib\screens\today_screen.dart:220` | **USED** |
| 5 | `empty_state_widget.dart` | `EmptyStateWidget`, `NoResultsWidget` | واجهة حالة فارغة قابلة لإعادة الاستخدام مع زر إجراء اختياري | `exit_radar_screen.dart`, `multi_market_radar_screen.dart`, `market_regime_screen.dart`, `my_briefing_screen.dart`, `persona_screen.dart`, `radar_screen.dart` | **USED** |
| 6 | `error_widget.dart` | `AppErrorWidget`, `NetworkErrorWidget` | واجهة عرض خطأ مع زر إعادة المحاولة | غير موجود في أي شاشة أخرى | **UNUSED** |
| 7 | `freshness_badge.dart` | `FreshnessBadge` | شارة حداثة البيانات (نقطة ملونة + تسمية عربية) مع مصنع `fromInfo` | `prediction_performance_screen.dart:267`, `recommendations_screen.dart:383,389,394` | **USED** |
| 8 | `fun_widgets.dart` | `FunUtils`, `FunCard`, `FunButton`, `FunSectionHeader`, `FunBadge`, `FunLoadingIndicator`, `FunEmptyState`, `FunErrorState`, `PulseDot`, `ShimmerLoader`, `TickerTape`, `FunBottomNavigationBar`, `FunFloatingActionButton`, `GlowText`, `ParticleBackground`, `WaveDivider`, `HeroAnimated`, `FunSkeletonCard` | مكتبة مكونات من نوع تيك توك/ألعاب مع تأثيرات متحركة وكونFETI | غير موجود في أي شاشة أخرى | **UNUSED** |
| 9 | `investors_flow_card.dart` | `InvestorsFlowCard` | بطاقة تدفقات المستثمرين (مصريون/عرب/أجانب + مؤسسات مقابل أفراد) مع تنقل لشاشة المستثمرين | `lib\screens\dashboard_screen.dart:527` | **USED** |
| 10 | `loading_widget.dart` | `LoadingWidget`, `LoadingOverlay` | مؤشر تحميل دائري وطبقة تحميل прозافة | `exit_radar_screen.dart`, `market_regime_screen.dart`, `multi_market_radar_screen.dart`, `my_briefing_screen.dart`, `radar_screen.dart` | **USED** |
| 11 | `market_status_banner.dart` | `MarketStatusInfo`, `MarketStatusBanner`, `PersistentMarketBanner` | شريط حالة السوق (مفتوح/مغلق) مع استطلاع دوري | غير موجود في أي شاشة أخرى | **UNUSED** |
| 12 | `persona_card.dart` | `PersonaCard` | بطاقة فرصة الشخصنة مع شريط النقاط والأبواب | `lib\screens\persona_screen.dart:198` | **USED** |
| 13 | `portfolio_alerts_widget.dart` | `PortfolioAlertsWidget` | أداة تنبيهات المحفظة (TP/SL/Trailing) والتنبيهات الحيتانية ومعدل الربح | غير موجود في أي شاشة أخرى | **UNUSED** |
| 14 | `price_chart.dart` | `PriceChart`, enum `ChartType { line, area, candle }` | رسم بياني أصلي باستخدام `fl_chart` (خط، مساحة، شموع) | `lib\screens\trading_chart_screen.dart` | **USED** |
| 15 | `skeleton_loader.dart` | `SkeletonBox`, `SkeletonCard`, `SkeletonList`, `SkeletonStockItem`, `SkeletonChart`, `SkeletonDashboard`, `SkeletonPortfolio`, `SkeletonStockDetail`, `SkeletonAiAnalysis`, `SkeletonRecommendations` | هيكل هيكلي بتأثير لمعان (shimmer) لشاشات التحميل | العديد من الشاشات (ai_analysis, alerts_center, dual_track, hunter, live_monitor, notifications, persona, prediction_performance, prediction_tracking, recommendations, screener, smart_confluence, simulation, top_up_recommendations, trading_chart, wealth_charts) | **USED** |
| 16 | `state_view.dart` | `StateView`, `DataRowWidget`, `InfoCard`, `SectionHeader`, `ActionButton`, `BadgeWidget`, `ProgressBar`, `HeaderCard`, `ChipFilter` | مجموعة عروض الحالة (تحميل/خطأ/فارغ) وعناصر واجهة شائعة (بطاقة معلومات، رأس قسم، زر إجراء، شارة، شريط تقدم، رأس بطاقة، شريحة تصفية) | العشرات من الشاشات (ai_analysis, crypto, crypto_detail, currency, dashboard, dual_track, hunter, live_monitor, metals, learning_backtest, notifications, paper_trading, prediction_performance, prediction_tracking, recommendations, screener, settings, simulation, smart_confluence, subscription) | **USED** |
| 17 | `stock_icon.dart` | `StockIcon`, `StockIconMini`, `getSectorIcon()` | أيقونة سهم مع صورة شبكة وبديل إيموجي حسب القطاع | `lib\screens\watchlist_screen.dart:284` | **USED** |
| 18 | `stock_search_dialog.dart` | `StockSearchDialog` | نافذة بحث سهم مع شهادات شائعة وفتح تحليل أو شارت TradingView | `dashboard_screen.dart:429`, `tools_hub_screen.dart:44` | **USED** |
| 19 | `stock_sparkline.dart` | `StockSparkline` | رسم بياني مصغر (آخر 30 يوم) للسهم عبر API | غير موجود في أي شاشة أخرى | **UNUSED** |
| 20 | `tradingview_chart.dart` | `TradingViewChart`, `TradingViewChartWithControls`, enum `ChartType { candle, line, area }`, enum `ChartInterval` | شارت TradingView عبر WebView مع عناصر تحكم لنوع الشارت والفاصل الزمني | `lib\screens\stock_history_screen.dart:657,669` | **USED** |
| 21 | `tradingview_advanced_chart.dart` | `TradingViewAdvancedChart` | شارت TradingView متقدم आधुनिक مع شريط أدوات كامل ومؤشرات باللغة العربية | `lib\screens\stock_history_screen.dart:657`, `lib\screens\trading_chart_screen.dart:307` | **USED** |
| 22 | `upgrade_modal.dart` | `UpgradeModal` | نافذة سفلية للترقية إلى خطة بلس/بريميوم مع بطاقات المستويات | `learning_backtest_screen.dart`, `exit_radar_screen.dart`, `portfolio_screen.dart`, `stock_history_screen.dart`, `trading_chart_screen.dart`, `watchlist_screen.dart` | **USED** |

### ويدجتات مكررة الوظيفة (Duplicates)

1. **حالات التحميل/الخطأ/الفارغ:**
   - `state_view.dart` يوفر `StateView` (تحميل/خطأ/فارغ في ويدجيت واحد).
   - `empty_state_widget.dart` يوفر `EmptyStateWidget` (حالة فارغة فقط).
   - `error_widget.dart` يوفر `AppErrorWidget` / `NetworkErrorWidget` (حالة خطأ فقط).
   - `loading_widget.dart` يوفر `LoadingWidget` / `LoadingOverlay` (تحميل فقط).
   - `fun_widgets.dart` يوفر `FunEmptyState`, `FunErrorState`, `FunLoadingIndicator` (نسخ متحركة مكررة لنفس الغرض).
   → تداخل كبير بين 5 ملفات تؤدي وظيفة متشابهة.

2. **البطاقات:**
   - `app_card.dart` (`AppCard`) vs `fun_widgets.dart` (`FunCard`) — كلاهما بطاقة حاوية مع دعم النقر والخلفية.
   - `state_view.dart` (`InfoCard`, `HeaderCard`) — بطاقات معلوماتية ورؤوس أقسام متداخلة مع `AppCard`.

3. **الشارتات:**
   - `price_chart.dart` (`PriceChart`, `ChartType`) vs `tradingview_chart.dart` (`TradingViewChart`, `ChartType`) — كلاهما يعرف enum `ChartType` بقيم `line, area, candle` مع أن `price_chart` يستخدم `fl_chart` و `tradingview_chart` يستخدم WebView.
   - `tradingview_chart.dart` (في `lib/widgets/`) vs `lib/charts/tradingview_chart.dart` — اسم فئة مكرر تمامًا (`TradingViewChart`) في مجلدين مختلفين.

4. **الأزرار العائمة:**
   - `bubble_buttons.dart` (`BubbleFloatingButton`, `FloatingActionBubble`) vs `fun_widgets.dart` (`FunFloatingActionButton`) — كلاهما زر عائم طافي.

---

## 2. جرد ملفات `lib/core/` (8 ملفاً)

| اسم الملف | المحتوى الأساسي | الحالة |
|-----------|----------------|--------|
| `theme.dart` | `AppThemeCore` — ThemeData للوضع الفاتح والداكن مع `fontFamily: 'Cairo'` | مستخدم في `lib/app.dart` |
| `share.dart` | دوال مشاركة اجتماعية (فيسبوك، تويتر، واتساب، تليجرام، لينكد إن، نسخ) | غير واضح الاستدعاء المباشر في الشاشات التي تم فحصها |
| `official_links.dart` | `OfficialLinks` — روابط المنصة الرسمية ونافذة مشاركة تحليل السهم | مستخدم في شاشات المشاركة |
| `json_isolate.dart` | `parseJsonMap`, `parseJsonList`, `parseJsonAny` — تحليل JSON في خلفية Isolate مع عتبة 8KB | أداة مساعدة (utility) |
| `constants.dart` | `AppConstants` — عنوان API، مهلة الاتصال، التقسيم الصفحي، حدود الاشتراك، مفاتيح SharedPreferences | مستخدم على نطاق التطبيق |
| `app_localizations.dart` | `AppLocalizations` + `LocalizationProvider` — نظام ترجمة عربي/إنجليزي بسيط | مستخدم لتحديد لغة التطبيق (افتراضي عربي مصر) |

---

## 3. نظام التصميم والمظهر (Theme System)

### الملفات المعنية
- `lib/theme/colors.dart` — `AppColors` + `AppSpacing` + `AppRadius`
- `lib/theme/typography.dart` — `AppTypography` + `AppTheme` (light/dark)
- `lib/core/theme.dart` — `AppThemeCore` (نسخة مكررة تقريبًا من `AppTheme` في typography.dart)

### الألوان (`AppColors`)

النظام مصمم على لوحة **Institutional Dark** (أوبسيديان/سلت/زمردي/ذهبي):

| المجموعة | الألوان الأساسية |
|-----------|------------------|
| **Primary** | `primary = 0xFF10B981` (زمردي مؤسسي)، `primaryDark`, `primaryLight`, `primaryMuted`, `primaryContainer`, `primaryGlow` |
| **Secondary** | `secondary = 0xFF14B8A6` (سلاتي تيل)، `secondaryDark`, `secondaryLight`, `secondaryMuted` |
| **Accent** | `accent = 0xFFF59E0B` (ذهب منقح)، `accentDark`, `accentLight`, `accentMuted` |
| **دلالي** | `success/buy = 0xFF00D084`، `warning/hold = 0xFFF59E0B`، `danger/sell = 0xFFF43F5E`، `info = 0xFF38BDF8` |
| **خلفيات** | `background = 0xFF080B11` (أوبسيديان عميق)، `surface = 0xFF0F172A`، `surfaceMuted`, `surfaceHover`, `surfaceDim` |
| **نص** | `text = 0xFFF8FAFC`، `textSecondary = 0xFF94A3B8`، `textMuted = 0xFF64748B` |
| **حدود/بطاقات** | `border = 0xFF1E293B`، `card = 0xFF0F172A` |
| **شارت** | `chartUp = 0xFF00D084`، `chartDown = 0xFFF43F5E`، `chartNeutral` |
| **متنوع** | `white`, `black`, `transparent`, `overlay`, `overlayLight`, `google = 0xFF4285F4` |

### خلط الألوان القديمة والجديدة

**نعم، يوجد خلط واضح بين ثلاثة مستويات:**

1. **ألوان النظام الجديدة (AppColors):** `background`, `surface`, `primary`, `quantum*` إلخ.
2. **التعريفاتukat الكم (Quantum aliases) — في `colors.dart` السطور 148-154:** `quantumBg` (= `0xFF080B11` = background)، `quantumSurface` (= surface)، `quantumGlass`, `quantumGlassBorder`, `quantumEmerald` (= primary)، `quantumGold` (= accent)، `quantumCrimson` (= danger). هذه مستخدمة بكثافة في `daily_intelligence_card.dart`, `stock_search_dialog.dart`, `investors_flow_card.dart`, `exit_radar_screen.dart`, `alerts_screen.dart`.
3. **ألوان hardcoded `Color(0xFF...)` منتشرة في الكود:**
   - `lib\main.dart:288` — `Color(0xFFF8F9FA)` للخلفية
   - `lib\main.dart:302` — `Color(0xFF1A1A2E)`
   - `lib\app.dart:725` — `Color(0xFF047857)`, `Color(0xFF10B981)`
   - `lib\core\official_links.dart:246,265` — ألوان واتساب/تليجرام/لينكد إن/فيسبوك
   - `lib\core\share.dart:61-65` — ألوان منصات المشاركة
   - `lib\widgets\market_status_banner.dart` — `Color(0xFF1B5E20)`, `Color(0xFF2E7D32)`, `Color(0xFFB71C1C)`, `Color(0xFFC62828)`, `Color(0xFF76FF03)`, `Color(0xFFFF5252)` — كلها Hardcoded ولا تستخدم AppColors
   - `lib\widgets\stock_search_dialog.dart:304` — `Color(0xFF0F5A47)` في تدرج الشارة
   - `lib\widgets\stock_sparkline.dart:86` — `Color(0xFF10B981)`, `Color(0xFFEF4444)` — Hardcoded بدلاً من AppColors
   - `lib\widgets\fun_widgets.dart:698` — `Color(0xFF1A1025)`, `Color(0xFF281A3A)` في شريط التنقل السفلي

### الخطوط (`AppTypography`)

- خط العائل: `Cairo` (معرّف كـ `static const String? _fontFamily = null` — أي أن الخط غير مفعّل فعليًا؛ التطبيق يستخدم الخط الافتراضي لـ Flutter ما لم تتم إضافة `google_fonts`).
- ميزة `tabularFigures` مفعّلة على جميع الأنماط لمنع اهتزاز الأرقام أثناء تحديث الأسعار.
- الأنماط المحددة: `headline1..4`, `titleLarge/Medium/Small`, `bodyLarge/Medium/Small`, `labelLarge/Small`, `priceLarge/Medium/Small`, `percentChange`.
- أبعاد الخط: من `xs=10` إلى `xxxxx=48`.

### الأبعاد (`AppRadius` و `AppSpacing`)

**`AppRadius`** (في colors.dart): `none=0`, `xs=2`, `sm=6`, `base=8`, `md=12` (الأساسي للبطاقات), `lg=16`, `xl=20`, `xxl=24`, `xxxl=28`, `full=9999`.

**`AppSpacing`** (في colors.dart): `xs=4`, `sm=8`, `md=12`, `base=16`, `lg=20`, `xl=24`, `xxl=32`, `xxxl=40`, `xxxxl=48`.

يوجد تداخل مع `AppConstants` في `lib/core/constants.dart` الذي يعيد تعريف نفس أبعاد ההامش ونصف القطر بأسماء مختلفة (`paddingXs..xxxxl`, `radiusNone..radiusFull`).

### دعم الوضع الداكن/الفاتح (Dark/Light)

- يُعرّف كلا النمطين في `lib/theme/typography.dart` (`AppTheme.lightTheme`, `AppTheme.darkTheme`) و `lib/core/theme.dart` (`AppThemeCore.lightTheme`, `AppThemeCore.darkTheme`).
- التطبيق مصمم كثاني أساسًا (dark-first): `background = 0xFF080B11`, `surfaceDark = 0xFF0F172A`.
- النمط الفاتح موجود ولكن لا يوجد دليل واضح على وجود toggler للتبديل بين الوضعين في الشاشات التي تم فحصها (هناك `prefDarkMode` في constants.dart مما يشير إلى دعم مخطط له).

### دعم RTL (اللغة العربية)

- `lib\core\app_localizations.dart`: يدعم `ar/EG` افتراضيًا و `en/US`؛ دالة `tr(ar, en)` للتبديل.
- العديد من الويدجات تلتف بـ `Directionality(textDirection: TextDirection.rtl)`: `stock_search_dialog.dart`, `daily_intelligence_card.dart`, `tradingview_advanced_chart.dart`, `upgrade_modal.dart`.
- HTML الشارت المتقدم يُنشأ بـ `<html lang="ar" dir="rtl">`.
- لا يوجد تأكيد على تطبيق `rtl: true` بشكل شامل على مستوى `MaterialApp` في `app.dart` (لم يُ inspected بالكامل في هذا النطاق).

---

## 4. جرد مجلد `assets/` بالكامل

الملفات مصرّحة جميعها في `pubspec.yaml` تحت `flutter: assets:` للمجلدات `assets/charts/`, `assets/image/`, `assets/db/`.

### `assets/image/`

| الملف | الحجم (بايت) | التصريح في pubspec | الاستخدام في الكود | الحالة |
|-------|--------------|-------------------|-------------------|--------|
| `m2y.jpg` | 159,490 (~156 KB) | نعم — `flutter_native_splash.background_image` و `android_12.image` | شاشة البدء الأصلية فقط | **USED** (لل Splash Screen) |
| `icone.jpg` | 1,350,276 (~1.29 MB) | نعم — `flutter_launcher_icons.image_path` و `adaptive_icon_foreground` | أيقونة التطبيق الأصلية فقط | **USED** (لأيقونة launcher) |

ملاحظة: `icone.jpg` بحجم 1.29 MB كبير نسبيًا لأيقونة تطبيق وقد يساهم في زيادة حجم AAB.

### `assets/db/`

| الملف | الحجم (بايت) | التصريح في pubspec | الاستخدام في الكود | الحالة |
|-------|--------------|-------------------|-------------------|--------|
| `custom.db` | 331,776 (~324 KB) | نعم | لم يتم العثور على استدعاء فعلي في الكود المocr (لا `custom.db` في lib/) | **UNUSED** (مرشح للحذف) |
| `egx_investment.db` | 35,766,272 (~35.7 MB) | نعم | لم يتم العثور على استدعاء صريح باسم الملف في lib/؛ يُفترض استخدامه عبر sqflite локально but غير مؤكد | **UNCERTAIN** (حجم ضخم — يحتاج تحقق) |
| `gold_prices.db` | 32,768 (32 KB) | نعم | لم يتم العثور على استدعاء فعلي في الكود | **UNUSED** (مرشح للحذف) |

ملاحظة هامة: `egx_investment.db` بحجم 35.7 MB هو ضخم جدًا وسيؤثر بشكل كبير على حجم AAB التطبيق إن لم يُستخدم فعليًا.

### `assets/charts/`

| الملف | الحجم (بايت) | التصريح في pubspec | الاستخدام في الكود | الحالة |
|-------|--------------|-------------------|-------------------|--------|
| `tradingview.html` | 6,952 (~6.8 KB) | نعم | `TradingViewChart._initWebView()` يستدعي `loadFlutterAsset('assets/charts/tradingview.html')` | **USED** |
| `tradingview_advanced.html` | 2,761 (~2.7 KB) | نعم | `TradingViewAdvancedChart` يستخدم `loadHtmlString` مع HTML يُولد برمجيًا داخل `_generateHtml()` — لا يُحمّل هذا الملف | **UNUSED** (مرشح للحذف) |

---

## 5. توصيات موجزة (للمراجعة فقط، لا تعديل)

1. **إزالة الويدجتات غير المستخدمة (UNUSED):** `app_custom_app_bar.dart`, `bubble_buttons.dart`, `error_widget.dart`, `fun_widgets.dart`, `market_status_banner.dart`, `portfolio_alerts_widget.dart`, `stock_sparkline.dart`.
2. **دمج المكررات:** توحيد حالات الحالة (StateView / EmptyStateWidget / AppErrorWidget / LoadingWidget / Fun* variants) في ملف واحد. توحيد `AppCard` مع `FunCard` و `InfoCard`.
3. **الشارتات المكررة:** حذف `lib/charts/tradingview_chart.dart` المكرر أو دمجه مع `lib/widgets/tradingview_chart.dart`. توحيد enum `ChartType` المكرر بين `price_chart.dart` و `tradingview_chart.dart`.
4. **الTheme:** توحيد `AppTheme` (في typography.dart) مع `AppThemeCore` (في core/theme.dart). استبدال ألوان `Color(0xFF...)` hardcoded في `market_status_banner.dart`, `stock_sparkline.dart`, `stock_search_dialog.dart`, `fun_widgets.dart`, `app.dart`, `main.dart` بـ `AppColors`.
5. **الأصول:** مراجعة `egx_investment.db` (35.7 MB) للتأكيد على استخدامه؛ حذف `custom.db`, `gold_prices.db`, `tradingview_advanced.html` إن لم تُستخدم.
6. **RTL/Dark:** التأكد من تفعيل `rtl` و `darkTheme` بشكل شامل في `MaterialApp` في `app.dart`.

---

**نهاية التقرير.** لم يتم تعديل أو حذف أي ملف.