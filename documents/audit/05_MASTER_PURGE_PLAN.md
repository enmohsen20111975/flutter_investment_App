# 05 — خطة التطهير الكاملة لتطبيق Flutter (Master Purge & Refactor Plan)

> **تاريخ الاعتماد:** 2026-11-27  
> **المصادر المُتحقّق منها:** تقارير التدقيق `01` إلى `04` + تحقق Tech Lead المباشر من الكود الفعلي.  
> **الهدف:** حذف كل الكود الميت والملفات والباكيجات والأصول غير المستخدمة، تقليص حجم `.aab` بأكثر من 55% (من `60.6 MB` إلى `< 25 MB`)، توحيد الـ Theme، وإزالة بطء الإقلاع (`Skipped frames`) — **بدون كسر أي ميزة نشطة أو تعديل موقع الويب**.

---

## قواعد الأمان أثناء التطهير
1. **Commit مستقل لكل مرحلة** (سهولة التراجع الفوري عند أي مشكلة).
2. **بوابة تحقق إلزامية بعد كل مرحلة:** `flutter analyze` (`0 issues`) + `flutter test` (`All tests passed`).
3. **Rule 20 & Rule 27:** لا حسابات مالية محلية، لا بيانات وهمية، و`null` يبقى `null`.
4. **موقع الويب (`GLMinvestment`) لا يُعدّل**؛ كل التطهير محصور في مشروع Flutter.

---

## المرحلة 1 — تطهير الأصول والباكيجات (أكبر أثر على حجم `.aab`)

### 1.1 حذف الأصول الميتة (`assets/`)
| الملف | الحجم | القرار | السبب (مُتحقّق منه) |
|---|---|---|---|
| `assets/db/egx_investment.db` | **35.7 MB** | **حذف فوري** | 0 مراجع في `lib/` |
| `assets/db/gold_prices.db` | 32 KB | **حذف فوري** | 0 مراجع في `lib/` |
| `assets/charts/tradingview_advanced.html` | 2.7 KB | **حذف فوري** | `TradingViewAdvancedChart` يولّد HTML برمجياً |
| `assets/db/custom.db` | 324 KB | **إبقاء** | مستخدم فعلياً في `lib/api/local_database.dart:28` |
| `assets/charts/tradingview.html` | 6.8 KB | **إبقاء** | مستخدم في `TradingViewChart` |
| `assets/image/m2y.jpg`, `icone.jpg` | 1.45 MB | **إبقاء (مع ضغط `icone.jpg` لاحقاً)** | Splash + Launcher icon |

### 1.2 إزالة 11 باكيج غير مستخدمين من `pubspec.yaml`
`go_router`, `lottie`, `flutter_staggered_animations`, `animated_text_kit`, `flutter_bounce`, `animated_bottom_navigation_bar`, `connectivity_plus`, `timezone`, `flutter_switch`, `provider`, `cached_network_image`.
> **ملاحظة:** نحتفظ بـ `intl` لاعتماد `flutter_localizations` عليها.

---

## المرحلة 2 — تطهير الـ Widgets الميتة والمكررة (`lib/widgets/` و`lib/charts/`)

1. **حذف 7 ملفات Widget غير مستخدمة نهائياً:**
   - `lib/widgets/app_custom_app_bar.dart`
   - `lib/widgets/bubble_buttons.dart`
   - `lib/widgets/error_widget.dart`
   - `lib/widgets/fun_widgets.dart`
   - `lib/widgets/market_status_banner.dart`
   - `lib/widgets/portfolio_alerts_widget.dart`
   - `lib/widgets/stock_sparkline.dart`
2. **فحص باكيجات `confetti` و`flutter_animate` بعد حذف `fun_widgets.dart`:** إذا أصبحت 0 مراجع تُحذف من `pubspec.yaml`.
3. **إزالة الشارت المكرر:** التحقق من `lib/charts/tradingview_chart.dart` مقابل `lib/widgets/tradingview_chart.dart` وحذف النسخة غير المستخدمة.

---

## المرحلة 3 — تطهير الشاشات اليتيمة (`lib/screens/` — ~6,000 سطر)

### 3.1 حذف مؤكد (بديلها نشط ومعتمد)
- `dashboard_screen.dart` (استُبدلت بـ `today_screen.dart`)
- `alerts_screen.dart` (استُبدلت بـ `alerts_center_screen.dart`)
- `risk_profiler_screen.dart` (غير مستدعاة)
- `persona_screen.dart` (غير مستدعاة)
- `prediction_tracking_screen.dart` (غير مستدعاة؛ استُبدلت بـ `prediction_performance_screen.dart`)

### 3.2 قرار المالك (حذف أو إعادة ربط)
- `exit_radar_screen.dart` (523 سطر)
- `multi_market_radar_screen.dart` (583 سطر)
- `market_regime_screen.dart` (492 سطر — ملخصها موجود بالفعل في `TodayScreen`)
- `top_up_recommendations_screen.dart` (751 سطر)
- `dual_track_screen.dart` (945 سطر)
- `wealth_charts_screen.dart` (901 سطر)

### 3.3 تنظيف التوابع اليتيمة بعد حذف الشاشات
- حذف أي Widget/Repository أصبح بلا مستدعين (مثل `app_card.dart`, `investors_flow_card.dart`, `persona_card.dart`, `persona_repository.dart`).
- مراجعة وتنظيف `_CommandBarDialog` في `lib/app.dart` لإزالة أي اختصارات قديمة غير مرغوبة.

---

## المرحلة 4 — تطهير `lib/api/client.dart` والـ Models (~2,500 سطر)

1. **حذف الـ 116+ دالة الميتة في `lib/api/client.dart`** (Crypto الميتة 18 دالة، Data-Engine 6، Sync/Market 7، Learning/Backtest 6، Radar/Scanner 9، Portfolio/Finance 9، Reports/News 11، Sharia/Zakat 5، إلخ) لتقليص الملف من 5,100 سطر إلى النصف تقريباً.
2. **توحيد 401 Interceptor:** إضافة مسح التوكن عند `401` في `_aiDio` و`_chartDio` كما هو مطبّق في `_dio`.
3. **حذف الـ Models الميتة:** `ChartDataResponse`, `GoldHistoryResponse`, `CurrencyResponse`, `PersonaConfig`, وأي Model أصبح بلا مستخدم بعد المرحلة 3.
4. **إصلاح مخالفات Rule 27 المتبقية:** منع تحويل `null` إلى `0` للحقول المالية داخل `fromJson` في `gold.dart`, `zakat.dart`, `orderbook.dart`, `alert_model.dart`, `recommendation.dart`.

---

## المرحلة 5 — توحيد الـ Theme وتحسين الأداء والـ Layout

1. **توحيد الـ Theme:** دمج `lib/core/theme.dart` (`AppThemeCore`) مع `lib/theme/typography.dart` (`AppTheme`) في مصدر واحد، وتقليل ألوان `Color(0xFF...)` المكتوبة يدوياً.
2. **حل مشكلة `Skipped 66 frames` عند الإقلاع:**
   - تأجيل `PollingService.startDashboardPolling()` لما بعد أول Frame (`addPostFrameCallback`).
   - نقل فك JSON الكبير إلى `lib/core/json_isolate.dart` (`compute`).
   - تجميع طلبات أسعار التنبيهات في `PortfolioAlertService` بدلاً من حلقة طلبات متتالية لكل سهم.
3. **تحسين الـ Layout:** إزالة `Nested Scaffold` في `AcademyEncyclopediaScreen` داخل `AcademyScreen`.

---

## المرحلة 6 — التحقق النهائي وبناء `.aab` نظيف لـ Google Play

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
flutter build appbundle --release
```
- **المستهدف:** `0 issues` في `flutter analyze`، نجاح كل الاختبارات، وحجم `.aab` أقل من **25 MB** بدلاً من `60.6 MB`.
