# توثيق إعادة تنظيم تطبيق Flutter ومواءمة APIs مع الموقع الحي

> **تاريخ التوثيق:** 2026-11-23  
> **المستودعات:**
> - تطبيق الموبايل: `enmohsen20111975/flutter_investment_App` (`d:\My WebStie Applications\Flutter\investment`)
> - موقع الويب والباك إند: `enmohsen20111975/GLMinvestment` (`\\wsl.localhost\Ubuntu\home\meme\my_apps\GLMinvestment`)
> - السيرفر الإنتاجي: `https://invist.m2y.net`

---

## 1. ملخص تنفيذي للأعمال المنجزة

1. **مراجعة شاملة لجميع الشاشات ومسارات الـ API** (196 مساراً في التطبيق، 154 `GET` + 57 `POST/PUT/DELETE`) ومطابقتها مع `GLMinvestment` والموقع الحي.
2. **إصلاح أخطاء الباك إند (`GLMinvestment`)**: حل أخطاء `HTTP 500`، دعم `Bearer Token` في مسارات الاشتراك والدفع والمراقبة والتعلم، فصل مسار `SPECULATIVE_LIVE`، وإصلاح fallback المحفظة لمنع الأسعار الوهمية.
3. **إصلاح شاشات الرادار والأسهم والكريبتو والتتبع** في Flutter لتتوافق مع العقود الفعلية على السيرفر الحي.
4. **إعادة تنظيم تجربة المستخدم (UX)** من 5 تبويبات مزدحمة إلى **4 تبويبات رئيسية** (`اليوم`، `الرادار`، `الأسواق`، `محفظتي`)، وتنظيف الـ Drawer، وإزالة الشاشات المعطلة (`التقارير الصباحية`)، وإضافة معالجة زر الرجوع (`PopScope`).

---

## 2. إصلاحات Website / Backend API (`GLMinvestment`)

| المسار | المشكلة السابقة | الإصلاح المنفذ |
|---|---|---|
| `src/app/api/mobile/predictions/route.ts` | تجاهل `track` و`persona` في SQLite fallback وخلط `speculative_live` مع `balanced` | دعم `track=speculative_live` و`persona=gambler` وعزلها تماماً عن `balanced`/`orchestrator_v3` |
| `src/app/api/mobile/portfolio/route.ts` | استخدام `(livePrice \|\| purchase) * shares` كقيمة سوقية عند غياب السعر | إرجاع `current_price: null`, `price_status: 'unavailable'`, `value: null`, `pnl: null` عند غياب السعر الحي، مع `has_incomplete_prices` |
| `src/app/api/paper-trading-v2/orders/route.ts` و`positions/route.ts` | `HTTP 500` بسبب غياب استيراد `getSessionUserId` | إضافة `import { getSessionUserId } from '@/lib/auth-helper'` |
| `src/app/api/multi-market/sync/route.ts` | `HTTP 500` بسبب استدعاء دالة غير موجودة `getLightDb` | استبدالها بالدالة الصحيحة `getStocksDb` من `@/lib/egx-db` |
| `src/app/api/data-engine/status/route.ts` | `HTTP 500` عند غياب جدول `egksco_price_history` | حماية الاستعلام بـ `try/catch` مع fallback لجدول `price_history` |
| `src/app/api/watchlist/[id]/route.ts` | الاعتماد على كوكيز `getServerSession` فقط ورفض موبايل Bearer token بـ `401` | استبدالها بـ `getSessionUserId` من `@/lib/auth-helper` |
| `src/app/api/subscription/current/route.ts` و`check-access/route.ts` و`upgrade/route.ts` | رفض `Bearer Token` القادم من Flutter | استخدام `getSessionUserId` / `auth.userId` من `requireAuthAsync` |
| `src/app/api/paymob/create-payment/route.ts` و`learning/progress/route.ts` | رفض `Bearer Token` القادم من Flutter | استخدام `auth.userId` / `getSessionUserId` |
| `src/app/api/crypto/[id]/history/route.ts` | فشل `503` عند تمرير الرمز مثل `BTC` بدل `bitcoin` | إضافة خريطة `SYMBOL_TO_ID` لتحويل الرموز قبل طلب البيانات من Python |

---

## 3. إصلاحات وتحديثات تطبيق Flutter (`flutter_investment_App`)

### أ) إعادة هيكلة التنقل وتجربة المستخدم (`lib/app.dart`)
- **تحويل التبويبات الرئيسية من 5 إلى 4 تبويبات**:
  1. **اليوم (`TodayScreen`)** — [lib/screens/today_screen.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/screens/today_screen.dart): ملخص السوق + حالة السوق (`Regime`) + فرص المضارب الحي (`SPECULATIVE_LIVE`) + فرص تحت المراقبة (`WATCHING`/`ARMED`) + ملخص المحفظة الفعلي + أهم التنبيهات.
  2. **الرادار (`RadarHubScreen`)** — [lib/screens/radar_hub_screen.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/screens/radar_hub_screen.dart): 3 أقسام موحّدة:
     - **المضارب الحي** ([lib/screens/speculative_live_screen.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/screens/speculative_live_screen.dart))
     - **رادار السيولة** ([lib/screens/radar_screen.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/screens/radar_screen.dart)) — إزالة `AppBar`/`TabBar` المتداخلين واستبدالهما بـ `ChoiceChip` + تمرير السوق النشط.
     - **دورة الفرصة** ([lib/screens/opportunity_radar_screen.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/screens/opportunity_radar_screen.dart)) — فلاتر المراحل `ALL`, `EARLY_DISCOVERY`, `WATCHING`, `ARMED`, `TRIGGERED`, `INVALIDATED`.
  3. **الأسواق (`StocksScreen`)**: السوق النشط والبحث والقوائم وتفاصيل السهم الموحدة.
  4. **محفظتي (`PortfolioScreen`)** — [lib/screens/portfolio_screen.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/screens/portfolio_screen.dart).
- **معالجة زر الرجوع (`PopScope`)**: إغلاق الـ Drawer إن كان مفتوحاً ← الرجوع لتبويب اليوم إن كان المستخدم في تبويب آخر ← الضغط مرتين خلال ثانيتين للخروج.
- **تنظيف الـ Drawer و`ToolsHubScreen`**: اختصار القائمة الجانبية من +40 عنصراً مكرراً إلى 3 مجموعات مركّزة + الحساب، وإزالة تكرار `HunterScreen` و`RadarScreen` من [lib/screens/tools_hub_screen.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/screens/tools_hub_screen.dart).

### ب) إصلاح المحفظة والبيانات الوهمية
- إزالة `_liveStockPrices` ومعادلة `buyPrice * 1.085` من `lib/screens/portfolio_screen.dart`.
- تحديث [lib/models/portfolio.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/models/portfolio.dart) لجعل `currentPrice`, `marketValue`, `unrealizedPnl`, `unrealizedPnlPercent` قابلة للـ `null` (`double?`) مع `priceStatus` و`hasIncompletePrices`، وعرض `"السعر غير متاح"` / `"غير محسوب"` عند غياب السعر.

### ج) إصلاح مسارات API وتفاصيل السهم في `lib/api/client.dart` والشاشات
- تصحيح `'/api/stocks/\$ticker/unified'` ← `'/api/stocks/$ticker/unified'` في `getMaestroAnalysis`.
- تصحيح `getStockMovementClassification` ← `/api/market/top-movers`.
- تصحيح `getExplosiveOpportunities` ← `/api/explosive` مع تطبيع `top_candidates`.
- تصحيح `getCryptoOHLC` ← `/api/crypto/{coinId}/history` وتحويل `prices` إلى `ohlcv`.
- تصحيح `getMakerRadar`، `getExitRadar`، `getMultiMarketRadar` لتتوافق مع الاستجابة الموحدة (`stocks` / `phase` / `priority`).
- تحديث [lib/screens/prediction_tracking_screen.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/screens/prediction_tracking_screen.dart) من `/api/predictions/tracking/list` (`410 Deprecated`) إلى `/api/predictions/honest-tracking/list`.
- إضافة Models في [lib/models/radar_models.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/models/radar_models.dart) وربط `/api/opportunity-radar` و`/api/stocks/{ticker}/opportunity-lifecycle` و`/api/v2/liquidity-radar/trade-plan` في `client.dart` وتبويب `دورة الفرصة والخطة` داخل [lib/screens/stock_history_screen.dart](file:///d:/My%20WebStie%20Applications/Flutter/investment/lib/screens/stock_history_screen.dart).
- **إلغاء التقارير الصباحية المعطلة**: حذف `reports_screen.dart` وإزالة `getMorningReports()` وجميع روابطها في `app.dart` و`tools_hub_screen.dart` و`recommendations_screen.dart`.

---

## 4. نتائج التحقق النهائي
- `flutter analyze`: **`No issues found!`**
- `flutter test`: **`All tests passed!` (3/3)**
- Commit محلي في `flutter_investment_App`: `560a135` (جاهز للرفع عبر `git push origin main` بعد تجديد توثيق GitHub في جهازك).
