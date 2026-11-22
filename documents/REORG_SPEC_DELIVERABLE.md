# دليل الاستثمار – وثيقة إعادة تنظيم تطبيق Flutter Mobile (التسليم الأول وخطة التنفيذ)

> تاريخ التسجيل: 2026-11-23  
> المستودعات: `flutter_investment_App` (الواجهة) + `GLMinvestment` (Website / Backend API)

---

## 1. خريطة التنقل الحالية والجديدة

### الوضع الحالي (`lib/app.dart`) — 5 تبويبات:
1. الأسواق (`StocksScreen`)
2. الرادار (`RadarHubScreen`: الانفجارية، رادار السيولة، حالة السوق، رادار الخروج، الرادار الموحد)
3. المحفظة (`PortfolioScreen`)
4. المختبر (`ToolsHubScreen` — كان يكرر `HunterScreen` و`RadarScreen`)
5. الحساب (`SettingsScreen`)

### الهيكل الجديد — 4 تبويبات رئيسية:
1. **اليوم (`TodayScreen`)**: ملخص السوق النشط + فرص المضارب الحي (`SPECULATIVE_LIVE`) + فرص تحت المراقبة (`WATCHING`/`ARMED`) + ملخص المحفظة الفعلي + أهم التنبيهات.
2. **الرادار (`RadarHubScreen` — 3 أقسام)**:
   - المضارب الحي (`SPECULATIVE_LIVE`)
   - رادار السيولة (`/api/maker-radar?market={activeMarket}`)
   - دورة الفرصة (`/api/opportunity-radar?market={activeMarket}&stage=ALL`)
3. **الأسواق (`StocksScreen` + تفاصيل السهم الموحدة)**: السوق النشط، المؤشر، القطاعات، الصاعد/الهابط/النشط، البحث، المراقبة، الأصول الأخرى.
4. **محفظتي (`PortfolioScreen`)**: المراكز، التكلفة، القيمة السوقية الحقيقية فقط، وحالة السعر (`real` / `stale` / `unavailable`).

الحساب والإعدادات والتنبيهات والاشتراك والأدوات الثانوية تُفتح من رأس التطبيق (AppBar) والقائمة الجانبية (Drawer).

---

## 2. ربط الشاشات بالـ APIs الفعلية

| الشاشة / القسم | الـ API الفعلي |
|---|---|
| اليوم — ملخص السوق | `GET /api/market/overview?market={m}`, `GET /api/market/regime?market={m}`, `GET /api/market/indices` |
| اليوم والرادار — المضارب الحي | `GET /api/mobile/predictions?market={m}&persona=gambler&track=speculative_live` |
| اليوم والرادار — دورة الفرصة | `GET /api/opportunity-radar?market={m}&stage=ALL` |
| الرادار — رادار السيولة | `GET /api/maker-radar?market={m}` |
| الأسواق | `GET /api/stocks?market={m}`, `GET /api/market/top-movers?market={m}`, `GET /api/watchlist` |
| تفاصيل السهم | `GET /api/stocks/{t}/comprehensive`, `GET /api/stocks/{t}/opportunity-lifecycle`, `GET /api/v2/liquidity-radar/trade-plan?ticker={t}&market={m}` |
| محفظتي | `GET/POST/DELETE /api/mobile/portfolio`, `GET /api/mobile/portfolio/analyze` |

---

## 3. API Contract لـ `SPECULATIVE_LIVE`

- المسار: `GET /api/mobile/predictions?market={m}&track=speculative_live&persona=gambler&limit=20`
- يضمن عدم خلط نتائج `speculative_live` (`persona='gambler'`) مع مسار `balanced` / `orchestrator_v3`.
- يرجع: `ticker`, `market`, `persona`, `track`, `signal`, `entry_price`, `target_price`, `stop_loss`, `risk_reward`, `confidence`, `status`, `prediction_date`.

---

## 4. خطة إصلاح المحفظة

- **Website API (`src/app/api/mobile/portfolio/route.ts`)**: إزالة `(livePrice || purchase) * shares`، وإرجاع `null` للسعر والقيمة والربح/الخسارة عند غياب سعر حي صالح، مع `price_status` و`has_incomplete_prices`.
- **Flutter (`lib/screens/portfolio_screen.dart` + `lib/models/portfolio.dart`)**: إزالة `_liveStockPrices` ومعادلة `buyPrice * 1.085`، وجعل الحقول السوقية `nullable` وعرض "السعر غير متاح" عند غياب السعر.
