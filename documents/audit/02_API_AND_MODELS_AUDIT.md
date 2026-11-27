# 02 — API & Models Audit

> Scope: `lib/api/` (4 files) + `lib/models/` (21 files) + `lib/repositories/` (3 files).
> Method: قراءة وتحليل فقط — كل معلومة أدناه مُتحقَّق منها بالبحث الفعلي داخل الكود (grep/Read).
> قاعدة المشروع: **ممنوع أي تعديل على كود**. هذا الملف توثيق فقط.
> تاريخ التدقيق: 2026-11-27.

---

## 0. ملخص تنفيذي (أرقام)

| البند | العدد |
|-------|-------|
| ملفات `lib/api/` | 4 (`client.dart` 5100 سطر، `local_database.dart` 420، `cache_manager.dart` 385، `mobile_api.dart` 277) |
| دوال `client.dart` العامة (public) | **233** |
| دوال **USED** (مستدعاة خارج `client.dart`) | **118** |
| دوال **DEAD** (غير مستدعاة في أي مكان) | **115** |
| ملفات `lib/models/` | 21 |
| Classes في `models/` | ~70 |
| Models ميتة فعلياً (DEAD chain) | ~14 class |
| Models مستخدمة (مباشرة أو غير مباشرة) | الباقي |
| ملفات `lib/repositories/` | 3 (`stock_repository`, `chart_repository`, `persona_repository`) |
| مخالفات Rule 27 (null→0 مالي داخل fromJson) | **10 ملفات / ~30 سطر** |

**أهم 3 نتائج:**
1. `client.dart` تجاوز **5100 سطر** وبه **115 دالة ميتة** (نصف الملف تقريباً) — مرشحة قوية للحذف.
2. **تعارض توثيقي**: `APIlist.md` و`AGENTS.md` يذكران تكاملات غير موجودة فعلياً في الكود (مثل `getMarketLiveData`)، و`APIlist.md` يسرد دوال غير موجودة أصلاً.
3. **مخالفة Rule 27** منتشرة في `gold.dart`, `zakat.dart`, `orderbook.dart`, `alert_model.dart`, `portfolio.dart`, `user.dart`, `recommendation.dart`.

---

## 1. طبقة الاتصال `lib/api/`

### 1.1 أدوار الملفات

| الملف | الأسطر | الدور |
|-------|--------|-------|
| `client.dart` | 5100 | **العميل المركزي** `GLMApiClient` (Singleton). يحتوي كل نداءات HTTP، التخزين المؤقت، المعالجة، والسقوط (fallbacks). يملك 3 نسخ Dio. |
| `mobile_api.dart` | 277 | **غلاف موحّد** `MobileApiService` (Singleton) يلتف حول `GLMApiClient` لإضافة **retry/backoff** (`_withRetry`) ورسائل خطأ عربية، ويفوّض التخزين بالكامل إلى `ApiCacheManager`. |
| `cache_manager.dart` | 385 | **مدير التخزين** `ApiCacheManager`: LRU في الذاكرة + استمرارية SharedPreferences + stale-while-revalidate + إزالة تكرار الطلبات (`_loading` completers) + `CacheTtl` constants. |
| `local_database.dart` | 420 | **SQLite محلي** `LocalDatabase` (Singleton, v3). جداول: `stock_history`, `local_alerts`, `api_cache` + قراءة `assets/db/custom.db` (stocks/market_indices/gold_prices/currency_rates). |

### 1.2 إعدادات Dio

`client.dart:33-110` — ثلاث نسخ Dio تُهيّأ في `_initDio()`:

| النسخة | الغرض | connectTimeout | receiveTimeout | Interceptors |
|--------|-------|----------------|----------------|--------------|
| `_dio` | الطلبات القياسية | 25s | 45s | onRequest (auth header) + onResponse/onError (مسح التوكن عند 401) |
| `_aiDio` | طلبات AI طويلة | 30s | **120s** | onRequest (auth) + onError (log فقط) |
| `_chartDio` | بيانات الشارت | 25s | 35s | onRequest (auth) + onError (log فقط) |

- `baseUrl = 'https://invist.m2y.net'` (قابل للتغيير عبر `setBaseUrl`).
- getters: `dio`, `aiDio`, `chartDio`.
- **ملاحظة**: `_aiDio` و`_chartDio` لا يمسحان التوكن عند 401 (نقص في الاتساق مع `_dio`).

### 1.3 التخزين المؤقت (Caching)

- `client.dart` يستخدم 3 helpers: `_cachedMap` / `_cachedList` / `_cachedValue` (123-179) — كلها تلتف حول `ApiCacheManager.instance.fetch` مع `throttle.execute` للـ map/list.
- `mobile_api.dart` يستخدم `ApiCacheManager.instance.fetch` مباشرة (تفويض كامل، لا تكرار تخزين).
- `CacheTtl`: market=3m, stockList=10m, userData=5m, normal=5m, longLived=24h, stockHistory=6h, staleGrace=30m.
- سعة الذاكرة `maxEntries=200` (LRU eviction). الاستمرارية حد أقصى 256KB للـ payload.

### 1.4 جدول دوال `client.dart` — USED (118 دالة)

> "USED" = مستدعاة خارج `client.dart` (شاشة/خدمة/مستودع). العمود "المستدعون" من grep فعلي.

| # | الدالة | Endpoint | المستدعون (file) |
|---|--------|----------|------------------|
| 1 | `googleLogin` | POST /api/auth/google | auth_screen |
| 2 | `updateProfile` | PUT /api/auth/profile | auth_screen |
| 3 | `getUser` | (SharedPrefs) | app, auth_screen, subscription_service |
| 4 | `isAuthenticated` | (SharedPrefs) | app, settings_screen |
| 5 | `logout` | POST /api/auth/logout | app, settings_screen |
| 6 | `getMe` | GET /api/auth/me | settings_screen |
| 7 | `setAuthToken` | — | app, main |
| 8 | `setBaseUrl` | — | main, settings_screen |
| 9 | `getMarketOverview` | GET /api/market/overview | market_provider, dashboard_screen, stocks_screen |
| 10 | `getMarketSummary` | GET /api/market/overview | dashboard_screen |
| 11 | `getMarketIndices` | GET /api/market/indices | dashboard_screen, today_screen |
| 12 | `getMarketStatus` | GET /api/market/status | mobile_api, polling_service, market_status_banner |
| 13 | `getStocks` | GET /api/stocks | stock_repository, stocks_screen, stock_search_dialog |
| 14 | `getStockDetail` | GET /api/stocks/$ticker | stock_repository, stock_history_screen |
| 15 | `getStockHistory` | GET /api/stocks/$ticker/history | chart_repository, stock_history_screen |
| 16 | `getStockRecommendation` | GET /api/stocks/$ticker/recommendation | stock_repository, stock_history_screen |
| 17 | `getStockNews` | GET /api/stocks/$ticker/news | stock_history_screen |
| 18 | `getStockFundamentals` | GET /api/stocks/fundamentals | stock_history_screen |
| 19 | `getStockMovementClassification` | GET /api/stocks/movement-classification | stock_repository, dashboard_screen, stocks_screen |
| 20 | `getStockOrderBook` | GET /api/stocks/$symbol/orderbook | stock_history_screen |
| 21 | `getCompanyDisclosures` | GET /api/disclosures/company/$symbol | news_screen, stock_history_screen |
| 22 | `getCrypto` | GET /api/crypto | crypto_screen |
| 23 | `getCryptoDetail` | GET /api/crypto/$coinId | crypto_detail_screen |
| 24 | `getCryptoOHLC` | GET /api/crypto/ohlc | crypto_detail_screen |
| 25 | `getGold` | GET /api/market/gold | dashboard_screen, metals_screen |
| 26 | `getGoldHistory` | GET /api/market/gold/history | metals_screen |
| 27 | `getCurrency` | GET /api/currency | currency_screen |
| 28 | `getCurrencyList` | GET /api/currency/list | dashboard_screen |
| 29 | `convertCurrency` | POST /api/currency/convert | currency_screen |
| 30 | `getEgxInvestors` | GET /api/egx-investors | dashboard_screen, investors_screen, investors_flow_card |
| 31 | `getMobilePortfolio` | GET /api/mobile/portfolio | mobile_api, portfolio_screen, today_screen |
| 32 | `addToMobilePortfolio` | POST /api/mobile/portfolio | mobile_api |
| 33 | `removeMobilePortfolio` | DELETE /api/mobile/portfolio | mobile_api |
| 34 | `addToPortfolio` | POST /api/mobile/portfolio | portfolio_screen, top_up_recommendations_screen |
| 35 | `analyzePortfolio` | GET /api/mobile/portfolio/analyze | portfolio_screen |
| 36 | `getPortfolioHoldings` | GET /api/portfolio/holdings | top_up_recommendations, trading_journal, wealth_charts |
| 37 | `getPortfolioEquityCurve` | GET /api/portfolio/equity-curve | wealth_charts_screen |
| 38 | `getPortfolioRiskSummary` | GET /api/portfolio/risk-summary | wealth_charts_screen |
| 39 | `getWatchlistEnhanced` | GET /api/watchlist-enhanced | watchlist_screen |
| 40 | `addToWatchlist` | POST /api/watchlist | stock_history_screen, watchlist_screen |
| 41 | `removeFromWatchlist` | DELETE /api/watchlist/$id | watchlist_screen |
| 42 | `getAlerts` | GET /api/alerts | alerts_center_screen, alerts_screen, portfolio_alert_service |
| 43 | `createAlert` | POST /api/alerts/create | mobile_api, alerts_center_screen, alerts_screen |
| 44 | `deleteAlert` | DELETE /api/alerts/$id | mobile_api, alerts_center_screen, alerts_screen |
| 45 | `getAlertSettings` | GET /api/mobile/alerts/settings | mobile_api |
| 46 | `checkPortfolioAlerts` | (محلي/تنبيهات) | portfolio_alert_service, portfolio_alerts_widget |
| 47 | `getWhaleAlerts` | GET /api/whale-alerts | portfolio_alert_service, portfolio_alerts_widget |
| 48 | `getLiveMonitorLedger` | GET /api/live-monitor/ledger | portfolio_alerts_widget |
| 49 | `getMarketLiveQuotes` | GET /api/market/live-quotes | live_monitor_screen |
| 50 | `getMobilePredictions` | GET /api/mobile/predictions | mobile_api, stock_repository, ai_analysis, prediction_performance |
| 51 | `getGlobalPredictions` | GET /api/global-predictions | ai_analysis_screen |
| 52 | `getPerformanceDashboard` | GET /api/performance/dashboard | prediction_performance, prediction_tracking, recommendations |
| 53 | `getMobileRecommendations` | GET /api/mobile/recommendations | mobile_api, recommendations_screen |
| 54 | `getMarketRecommendations` | POST /api/v2/recommend | recommendations_screen |
| 55 | `getExpertRecommendations` | GET /api/recommendations/expert | recommendations_screen |
| 56 | `getMarketRegime` | GET /api/market/regime | market_regime_screen, today_screen |
| 57 | `getExitRadar` | GET /api/maker-radar/exit-radar | exit_radar_screen |
| 58 | `getMakerRadar` | GET /api/maker-radar | radar_screen |
| 59 | `warmupMakerRadar` | POST /api/maker-radar/warmup | radar_screen |
| 60 | `trackRadarStock` | POST /api/maker-radar/track | radar_screen |
| 61 | `getMultiMarketRadar` | GET /api/maker-radar/multi-market | multi_market_radar_screen |
| 62 | `getOpportunityRadar` | GET /api/opportunity-radar | opportunity_radar_screen, today_screen |
| 63 | `getOpportunityLifecycle` | GET /api/opportunity/$ticker/lifecycle | stock_history_screen |
| 64 | `getSpeculativeLiveOpportunities` | GET /api/speculative-live | speculative_live_screen, today_screen |
| 65 | `getLiquidityRadarTradePlan` | GET /api/maker-radar/trade-plan | stock_history_screen |
| 66 | `getStockComprehensive` | GET /api/stocks/$ticker/comprehensive | stock_history_screen |
| 67 | `getStockProfile` | GET /api/stocks/$ticker/profile | stock_history_screen |
| 68 | `getStockFlow` | GET /api/stocks/$ticker/flow | stock_history_screen |
| 69 | `getStockExplosive` | GET /api/stocks/$ticker/explosive | stock_history_screen |
| 70 | `getExplosiveOpportunities` | GET /api/explosive/opportunities | dashboard_screen, hunter_screen |
| 71 | `getHunterScreener` | POST /api/v2/recommend | mobile_api, screener_screen, simulation_screen, smart_confluence |
| 72 | `getConfluenceMarketScan` | GET /api/confluence/market-scan | smart_confluence_screen |
| 73 | `analyzeStock` | POST /api/ai/analyze-stock | persona_screen |
| 74 | `analyzeUnifiedStock` | GET /api/v2/unified/analyze | persona_repository |
| 75 | `scanUnifiedMarket` | POST /api/v2/unified/scan | persona_repository |
| 76 | `getMaestroAnalysis` | GET /api/maestro/analyze | persona_repository, persona_screen |
| 77 | `getUnifiedConfig` | GET /api/v2/unified/config | persona_repository |
| 78 | `getUnifiedPersonas` | GET /api/v2/unified/personas | persona_repository |
| 79 | `getUnifiedMarkets` | GET /api/v2/unified/markets | app |
| 80 | `getUnifiedLearningStatus` | GET /api/unified-learning/status | learning_backtest_screen |
| 81 | `getUnifiedLearningIndicators` | GET /api/unified-learning/indicators | learning_backtest_screen |
| 82 | `getUnifiedLearningPatterns` | GET /api/unified-learning/patterns | learning_backtest_screen |
| 83 | `mineUnifiedLearningLessons` | POST /api/unified-learning/mine-lessons | learning_backtest_screen |
| 84 | `runBacktest` | POST /api/backtest | learning_backtest_screen |
| 85 | `getLiveAnalysis` | GET /api/v2/live-analysis | ai_analysis_screen |
| 86 | `getDailyMarketIntelligence` | GET /api/public/daily-market-intelligence | daily_intelligence_card |
| 87 | `getDailyGlobalIntelligence` | GET /api/public/daily-global-intelligence | daily_intelligence_card |
| 88 | `getDailyInvestorFlows` | GET /api/public/daily-investor-flows | daily_intelligence_card |
| 89 | `getCrossAssetMacro` | GET /api/market/cross-asset-macro | metals_screen |
| 90 | `getDashboard` | GET /api/mobile/dashboard | mobile_api, market_provider, polling_service |
| 91 | `getMobileNotifications` | GET /api/mobile/notifications | app, mobile_api, notifications_screen |
| 92 | `markNotificationRead` | POST /api/mobile/notifications | mobile_api, alerts_center, notifications |
| 93 | `markAllNotificationsRead` | POST /api/mobile/notifications | mobile_api, alerts_center |
| 94 | `getMobileNews` | GET /api/mobile/news | mobile_api |
| 95 | `getLearningContent` | GET /api/learning/content | mobile_api |
| 96 | `updateLearningProgress` | POST /api/learning/progress | mobile_api |
| 97 | `sendAiChat` | POST /api/ai/chat | mobile_api |
| 98 | `getSubscriptionCurrent` | GET /api/subscription/current | mobile_api, subscription_screen |
| 99 | `getCurrentSubscription` | GET /api/subscription/current | subscription_service |
| 100 | `getSubscriptionPlansV2` | GET /api/subscription/plans | mobile_api, subscription_screen |
| 101 | `upgradeSubscription` | POST /api/subscription/upgrade | subscription_screen |
| 102 | `subscribeToPlan` | POST /api/subscription/subscribe | subscription_screen |
| 103 | `startTrial` | POST /api/subscription/trial | subscription_screen |
| 104 | `verifyGooglePlayReceipt` | POST /api/google-play/verify-receipt | subscription_screen |
| 105 | `verifyInstapayPayment` | POST /api/instapay/verify | subscription_screen |
| 106 | `createPaymobPayment` | POST /api/paymob/create-payment | subscription_screen |
| 107 | `getChartFullAnalysis` | GET /api/chart/full-analysis | trading_chart_screen |
| 108 | `placePaperOrder` | POST /api/paper-trading-v2/order | paper_trading_screen |
| 109 | `getPaperPositions` | GET /api/paper-trading-v2/positions | paper_trading_screen |
| 110 | `getPaperOrders` | GET /api/paper-trading-v2/orders | paper_trading_screen |
| 111 | `closePaperOrder` | POST /api/paper-trading-v2/close | paper_trading_screen |
| 112 | `resetPaperAccount` | POST /api/paper-trading-v2/reset | paper_trading_screen |
| 113 | `getPersonalizedNews` | GET /api/news/personalized | my_briefing_screen |
| 114 | `getUnifiedWatch` | GET /api/portfolio/unified-watch | my_briefing_screen |
| 115 | `getMinAppVersion` | GET /api/app/version | version_service |
| 116 | `healthCheck` | GET /api/health | settings_screen |
| 117 | `scoreToPersona` | (محلي) | risk_profiler_screen |

> **العدد الفعلي: USED = 117، DEAD = 116، الإجمالي = 233.** (`getPaperTradingAccount` ميت — غير مستدعٍ — مُستبعَد من جدول USED.)

### 1.5 جدول دوال `client.dart` — DEAD (116 دالة، غير مستدعاة في أي مكان)

> كل الدوال التالية `ext=0, int=0` — لا يستدعيها أي ملف في `lib/` (لا شاشة، لا خدمة، لا مستودع، ولا حتى داخلياً في `client.dart`). مرشحات حذف.

**مجموعة Crypto (18):** `getCryptoBacktesting`, `getCryptoFlow`, `getCryptoFullAnalysis`, `getCryptoMrSignals`, `getCryptoPortfolio`, `getCryptoRecommendations`, `getCryptoStats`, `getCryptoStatus`, `getCryptoWatchlist`, `getExplosiveCryptos`, `getMobileCrypto`, `getMobileCryptoAnalysis`, `getMobileCryptoDetail`, `getMobileCryptoLearning`, `getMobileCryptoPortfolio`, `getMobileCryptoRecommendations`, `getMobileCryptoWatchlist`, `simulateCryptoTrade`.

**مجموعة Data-Engine (6):** `getDataEngineHealth`, `getDataEngineStocks`, `getDataEngineMetals`, `getDataEngineCrypto`, `getDataEngineForex`, `getDataEngineStatus`.

**مجموعة Sync/Market (7):** `syncMultiMarkets`, `syncMarket`, `syncMarketLive`, `getMarketConnections`, `getMarketIncrementalSync`, `getMarketExitStatus`, `getMarketTopMovers`.

**مجموعة Learning/Backtest (6):** `runIntelligentLearning`, `runIterativeLearning`, `runKimiBacktest`, `runUnifiedBacktest`, `runWalkForward`, `getBacktestingResults`.

**مجموعة Radar/Scanner (9):** `getRadarAccuracy`, `getRadarLiveWatch`, `getRadarStockData`, `getRadarTrackedStocks`, `untrackRadarStock`, `getPersonalizedRadar`, `getScannerQuick`, `getPersonaAnalyze`, `getPersonaVector`.

**مجموعة Portfolio/Finance (9):** `getPortfolio`, `removeFromPortfolio`, `getPortfolioAccounts`, `createPortfolioAccount`, `getAccountEquityCurve`, `getPortfolioCashflow`, `getPortfolioIntelligence`, `getPortfolioMaster`, `getFinanceAssets`, `addFinanceAsset`, `deleteFinanceAsset`.

**مجموعة Market/News/Reports (11):** `getMarketInvesting`, `getMarketAiInsights`, `getNews`, `getNewsFeed`, `getDailyMarketReport`, `getWeeklyMarketReport`, `getWeeklyReport`, `getMorningBell`, `getMarketExitStatus`, `getHonestLiveTracking`, `getFomoMissed`, `getFomoMissedOpportunities`.

**مجموعة Sharia/Zakat (5):** `getShariaList`, `getShariaDetail`, `calculatePurification`, `calculateZakat`, `getMobileZakat`.

**مجموعة Stock/Chart (8):** `getStockProfessionalAnalysis`, `getStockPublishData`, `getBatchAnalysis`, `getIntradayChart`, `getEntryTiming`, `getLiquidityFootprint`, `getSectorTreemap`, `getSignalTimeline`, `getSignalTrackerStats`, `getSmartMonitorSignals`.

**مجموعة Sector/Risk (4):** `getSectorIntelligence`, `getRiskDecisionTable`, `getRiskStockTypes`, `getBagHolderRescue`.

**مجموعة Auth/Subscription (7):** `clearAuth`, `credentialsLogin`, `register`, `registerPushToken`, `checkSubscriptionAccess`, `getSubscriptionPlans`, `getSubscriptionStatus`, `createSubscriptionCheckout`, `verifyPayment`.

**مجموعة Local (3):** `getLocalStocks`, `getLocalStockDetail`, `getLocalStockHistory`.

**أخرى:** `getLeagueReport`, `getWatchlist`, `getWatchlists`, `manageWatchlist`, `getWatchlistIntelligence`, `getPredictions`, `getRecommendations`, `getTopPredictions`, `getPredictionPerformance`, `getUnifiedPredictions`, `getUnifiedStocks`, `getPaperTradingAccount`, `publishStockToTelegram`, `getStockPublishData`.

> **العدد الدقيق: 116 دالة ميتة** (تفصيل المجموعات أعلاه يغطيها؛ بعض التكرار في العناوين تم دمجه).

### 1.6 التحقق من Endpoints غير موجودة / قديمة

**أ. دوال تستدعي endpoints غير موثّقة في `APIlist.md` (-undocumented):**
- Maker-Radar: `/api/maker-radar/*` (exit-radar, multi-market, timeline, entry-timing, footprint, sector-treemap, signal-tracker, live-watch, track, warmup, trade-plan).
- Paper Trading: `/api/paper-trading-v2/*` (account, order, positions, orders, close, reset).
- Data-Engine: `/api/data-engine/*` (health, stocks, metals, crypto, forex, status).
- Mobile Crypto: `/api/mobile/crypto/*` (10 endpoints).
- Backtesting/Unified: `/api/backtesting/unified`, `/api/kimi/backtest/run`, `/api/walk-forward/run`, `/api/crypto-backtesting`, `/api/crypto/simulation`.
- Learning: `/api/unified-learning/*`.
- Others: `/api/confluence/*`, `/api/persona/analyze/*`, `/api/risk/*`, `/api/fomo/*`, `/api/telegram/publish-stock`, `/api/push/register`, `/api/instapay/verify`, `/api/whale-alerts`, `/api/live-monitor/ledger`, `/api/egx-investors`.

**ب. دوال endpoint الخاص بها يختلف عن `APIlist.md` (drift):**
| الدالة | Endpoint في الكود | الموثّق في APIlist |
|--------|-------------------|--------------------|
| `getStockProfessionalAnalysis` | `/api/stocks/$ticker/unified` | `/api/stocks/[ticker]/professional-analysis` |
| `getBatchAnalysis` | `/api/v2/live-analysis` | `/api/stocks/batch-analysis` |
| `getGoldPrices` (DEAD) | `/api/market/gold` | (مكرر مع `getGold`) |
| `getNews`/`getNewsFeed` (DEAD) | `/api/news` | `/api/news/latest` |

**ج. دوال مذكورة في `APIlist.md` كـ "Integrated" لكنها غير موجودة في الكود (doc drift):**
`searchStocks`, `getExpertStats`, `createExpertRecommendation`, `updateExpertRecommendation`, `deleteExpertRecommendation`, `getAIRecommend`, `getStockAnalysis`, `activateSubscription`, `checkFeatureAccess`, `createPayment`, `getFinanceObligations`, `getFinanceReports`, `fetchRemoteVersion`, `getMarketLiveData`.
> `getMarketLiveData` مذكور في `AGENTS.md` كمُضاف، لكن الموجود فعلياً هو `getMarketLiveQuotes` فقط (تعليق في `client.dart:3101` يشير لـ "alias for getMarketLiveData" لكن لا توجد الدالة).

**د. تعارض `AGENTS.md` مع الواقع:**
`AGENTS.md` يدّعي أن `dashboard_screen` يستخدم `getMarketLiveData()` و`getMarketInvesting()` و`getMarketAiInsights()`. الحقيقة: الثلاثة **DEAD** (غير مستدعاة) — `getMarketLiveData` غير موجود أصلاً، و`getMarketInvesting`/`getMarketAiInsights` معرّفتان لكن لا استدعاء لهما. (راجع `dashboard_screen.dart` — لا يستدعيها.)

---

## 2. جرد `lib/models/` و`lib/repositories/`

### 2.1 الجداول — كل ملف Models

> "USED" = مستخدم مباشرة من كود التطبيق (خارج models). "INDIRECT" = nested type داخل Response حيّ. "DEAD" = السلسلة كاملة غير مستخدمة.

| الملف | Classes | الحالة |
|-------|---------|--------|
| `alert_model.dart` | `PriceAlert` | USED (7) |
| `chart_data_model.dart` | `ChartDataModel` | USED (11) |
| | `ChartDataResponse` | **DEAD** (self-only) |
| `crypto.dart` | `CryptoAsset` | USED (4) |
| `disclosure.dart` | `CompanyDisclosure` | USED (10) |
| `gold.dart` | `GoldPrice` | USED (5) |
| | `GoldResponse` | USED (4) |
| | `GoldPrices` | INDIRECT (داخل GoldResponse الحيّ) |
| | `GoldOunce` | INDIRECT |
| | `SilverPrice` | INDIRECT |
| | `SilverOunce` | INDIRECT |
| | `GoldBullion` | INDIRECT |
| | `GoldHistoryPoint` | USED (4) |
| | `GoldHistoryResponse` | **DEAD** |
| | `Currency` | USED (7) |
| | `CurrencyResponse` | **DEAD** |
| | `ConversionResult` | USED (3) |
| `intelligence_models.dart` | `DailyMarketIntelligence` | USED (6) |
| | `DailyMarketIntelligenceData` | INDIRECT |
| | `CorporateAction` | USED (2) |
| | `Rumor` | USED (2) |
| | `DailyGlobalIntelligence` | USED (6) |
| | `DailyGlobalIntelligenceData` | INDIRECT |
| | `DailyInvestorFlows` | USED (6) |
| | `DailyInvestorFlowsData` | INDIRECT |
| | `CrossAssetMacro` | USED (5) |
| | `CrossAssetSeriesPoint` | INDIRECT |
| `json_helpers.dart` | (دوال مساعدة فقط) | USED |
| `market.dart` | `MarketStatus` | USED (1) |
| | `MarketOverview` | USED (6) |
| | `MarketIndex` | INDIRECT |
| | `MarketStock` | INDIRECT |
| | `MarketSummary` | INDIRECT |
| `orderbook.dart` | `OrderBook` | USED (7) |
| | `OrderBookEntry` | INDIRECT |
| `persona_model.dart` | `PersonaOpportunity` | USED (2) |
| | `PersonaConfig` | **DEAD** |
| `portfolio.dart` | `PortfolioResponse` | USED (12) |
| | `PortfolioSummary` | USED (2) |
| | `PortfolioPosition` | INDIRECT (داخل PortfolioResponse) |
| `prediction_model.dart` | `PredictionModel` | USED (3) |
| `radar_models.dart` | `SpeculativeLiveOpportunity` | USED (8) |
| | `RadarOpportunity` | USED (1) |
| | `OpportunityRadarResponse` | USED (6) |
| | `OpportunityLifecycle` | USED (5) |
| `recommendation.dart` | `Recommendation` | USED (2) |
| | `ExpertRecommendation` | USED (11) |
| | `ExpertStats` | USED (9) |
| | `Prediction` | USED (4) |
| | `AIRecommendation` | **DEAD** |
| `sharia.dart` | `ShariaStockMetric` | **DEAD** (سلسلة Sharia غير موصولة بـ UI) |
| | `ShariaSourceRow` | **DEAD** |
| | `ShariaPurificationRate` | **DEAD** |
| | `ShariaDetailResponse` | **DEAD** |
| | `PurificationResult` | **DEAD** |
| `stock.dart` | `Stock` | USED (24) |
| | `StockHistoryResponse` | USED (5) |
| | `StockHistory` | INDIRECT |
| | `StockHistorySummary` | INDIRECT |
| | `StockDetailResponse` | **DEAD** |
| | `StockRecommendationResponse` | **DEAD** |
| | `AnalyzedStock` | **DEAD** |
| | `BatchAnalysisResponse` | **DEAD** |
| | `BatchAnalysisSummary` | **DEAD** |
| `stock_model.dart` | `StockModel` | USED (8) |
| `types.dart` | `ApiError` (+ barrel exports) | **DEAD** (ApiError غير مستخدم) |
| `user.dart` | `User` | USED (13) |
| | `AuthResponse` | USED (4) |
| | `SubscriptionPlan` | **DEAD** |
| `watchlist.dart` | `WatchlistResponse` | USED (10) |
| | `WatchlistItem` | INDIRECT |
| `zakat.dart` | `ZakatCalculation` | **DEAD** |

### 2.2 Models مكررة

| التكرار | التفاصيل |
|---------|---------|
| **`stock.dart` ⟷ `stock_model.dart`** | `Stock` و`StockModel` **نفس الحقول تقريباً** (ticker, name, nameAr, sector, currentPrice, peRatio, rsi, ma50…). كلاهما **USED**: `Stock` (24) عبر `stock.dart`/الشاشات، `StockModel` (8) عبر `stock_repository.dart`. تكرار فعلي — مرشح دمج. |
| **`recommendation.dart` → `Prediction` ⟷ `prediction_model.dart` → `PredictionModel`** | كلاهما يمثل التوقعات. `Prediction` USED (4)، `PredictionModel` USED (3). تكرار. |
| **`stock.dart` → `StockRecommendationResponse` ⟷ `recommendation.dart` → `Recommendation`** | كلاهما توصية سهم. الأول DEAD، الثاني USED. |
| **`Recommendation` ⟷ `ExpertRecommendation`** | توصيات مختلفة (عامة vs خبراء) — ليست تكراراً مباشراً لكنها متشابهة. |

### 2.3 مخالفات Rule 27 (تحويل مالي `null` → `0` افتراضياً داخل `fromJson`)

> Rule 27: يُمنع تحويل القيم المالية `null` إلى `0` — لأن `0` يخلق بيانات مضللة (سعر 0 = مجاني/معطّل). يجب إبقاؤها `double?`.

| الملف | السطر | الكود المخالف | الخطورة |
|-------|-------|---------------|---------|
| `alert_model.dart` | 31 | `targetPrice: … ?? 0.0` | عالية (سعر هدف) |
| `gold.dart` | 20 | `pricePerGram: parseDouble(…) ?? 0` | عالية |
| `gold.dart` | 87 | `price: parseDouble(…) ?? 0` (GoldOunce) | عالية |
| `gold.dart` | 104 | `pricePerGram: … ?? 0` (SilverPrice) | عالية |
| `gold.dart` | 120 | `price: … ?? 0` (SilverOunce) | عالية |
| `gold.dart` | 138 | `price: … ?? 0` (GoldBullion) | عالية |
| `gold.dart` | 156 | `price: … ?? 0` (GoldHistoryPoint) | عالية |
| `gold.dart` | 241-243 | `amount/rate/result: … ?? 0` (ConversionResult) | عالية |
| `orderbook.dart` | 19 | `price: … ?? 0.0` | عالية |
| `orderbook.dart` | 20 | `volume: … ?? 0` | متوسطة |
| `portfolio.dart` | 66 | `quantity: parseInt(…) ?? 0` | متوسطة (كمية) |
| `portfolio.dart` | 68-69 | `avgBuyPrice: parseDouble(…) ?? 0` | **عالية جداً** (متوسط شراء) |
| `portfolio.dart` | 159 | `totalCostBasis: parseDouble(…) ?? 0` | عالية |
| `user.dart` | 149 | `price: parseDouble(json['price']) ?? 0` (SubscriptionPlan) | عالية |
| `recommendation.dart` | 98 | `confidence: parseDouble(…) ?? 0` (AIRecommendation) | متوسطة |
| `recommendation.dart` | 186-187 | `successRate/avgReturn: … ?? 0` (ExpertStats) | متوسطة |
| `zakat.dart` | 35-45 | **كل الحقول** `… ?? 0` (ZakatCalculation) | عالية (لكن ZakatCalculation DEAD) |
| `prediction_model.dart` | 95-101 | `_toInt` يعيد `0` عند null (confidence/technicalScore) | متوسطة (scores) |
| `persona_model.dart` | 50 | `passed = … ?? 0` | منخفضة (عدّاد) |
| `radar_models.dart` | 120 | `countsMap[…] = parseInt(…) ?? 0` | منخفضة (عدّاد) |

> **ملاحظة Rule 27**: `stock.dart`, `stock_model.dart`, `crypto.dart`, `market.dart`, `watchlist.dart`, `sharia.dart`, `intelligence_models.dart`, `chart_data_model.dart`, `persona_model.dart` (الحقول المالية) — **ملتزمة** (تستخدم `parseDouble` القابل لـ null بدون `?? 0`). المخالفات محصورة في الجدول أعلاه.

### 2.4 المستودعات `lib/repositories/`

| الملف | Classes | الحالة | ملاحظات |
|-------|---------|--------|---------|
| `stock_repository.dart` | `StockRepository` | USED | Singleton. يستدعي `getStocks`, `getStockMovementClassification`, `getStockDetail`, `getMobilePredictions`, `getStockRecommendation`. يحوّل لـ `StockModel`/`PredictionModel`/`Recommendation`. |
| `chart_repository.dart` | `ChartRepository` | USED | Singleton. يقرأ من `LocalDatabase` أولاً ثم `getStockHistory`. يحوّل لـ `ChartDataModel`. |
| `persona_repository.dart` | `PersonaRepository` | USED | Singleton. يستدعي `getUnifiedPersonas`, `scanUnifiedMarket`, `analyzeUnifiedStock`, `getMaestroAnalysis`, `getUnifiedConfig`. فيه fallback صلب لـ 3 personas (gambler/balanced/conservative). |

> المستودعات الثلاثة كلها **مستخدمة** ولا يوجد مستودع ميت.

---

## 3. ملخص الأرقام وتوصيات التنظيف

### 3.1 أرقام `client.dart`
- إجمالي الأسطر: **5100**.
- الدوال العامة: **233**.
- USED: **117** | DEAD: **116**.
- نسبة الميت: **~50%**.
- 3 نسخ Dio، 3 helpers تخزين، ~150 endpoint فريد (منها ~80 غير موثّق في `APIlist.md`).

### 3.2 أرقام `models/`
- 21 ملف، ~70 class.
- DEAD chain: **~14 class** (`ChartDataResponse`, `GoldHistoryResponse`, `CurrencyResponse`, `PersonaConfig`, `AIRecommendation`, `StockDetailResponse`, `StockRecommendationResponse`, `AnalyzedStock`, `BatchAnalysisResponse`, `BatchAnalysisSummary`, `ApiError`, `SubscriptionPlan`, `ZakatCalculation`, + سلسلة Sharia الخمسة).
- تكرارات: 3 أزواج على الأقل.
- مخالفات Rule 27: **10 ملفات / ~30 سطر**.

### 3.3 توصيات التنظيف

**لـ `client.dart`:**
1. **حذف الـ 116 دالة الميتة** (القائمة في 1.5) — يقلّص الملف للنصف تقريباً (من 5100 إلى ~2500 سطر). ابدأ بمجموعات Crypto (18) وData-Engine (6) وMobile-Crypto (10) لأنها الأكثر.
2. **توحيد `_aiDio`/`_chartDio`** مع `_dio` لمسح التوكن عند 401 (الاتساق).
3. **تصحيح التعليقات/التوثيق**: `getMarketLiveData` غير موجود — إمّا إضافة الدالة أو تصحيح `AGENTS.md`/`APIlist.md`.
4. **مطابقة endpoints** مع `APIlist.md` أو تحديث `APIlist.md` ليشمل الـ ~80 endpoint غير الموثّقة (maker-radar, paper-trading, data-engine…).
5. حذف دوال `getNews`/`getNewsFeed` المكررة على نفس `/api/news` (كلاهما DEAD).

**لـ `models/`:**
1. **دمج `Stock` + `StockModel`** في model واحد (إبقاء `Stock` الأكثر استخداماً، أو ترحيل `stock_repository` لاستخدام `Stock`).
2. **دمج `Prediction` + `PredictionModel`**.
3. **حذف الـ 14 class الميتة** (بعد التأكد من عدم وجود استخدام ديناميكي).
4. **إصلاح Rule 27**: إزالة `?? 0` من الحقول المالية في `gold.dart`, `alert_model.dart`, `orderbook.dart`, `portfolio.dart` (الأهم `avgCost`), `user.dart` (SubscriptionPlan), `recommendation.dart`, `zakat.dart` — واستبدالها بـ `double?`.
5. **Sharia**: إمّا توصيل سلسلة `sharia.dart` بشاشة فعلية (الموديلات معرّفة لكن `getShariaList`/`getShariaDetail` DEAD)، أو حذف السلسلة.
6. `types.dart` هو barrel export — إبقاؤه، لكن `ApiError` داخله ميت.

---
*نهاية التدقيق — 02_API_AND_MODELS_AUDIT.md*