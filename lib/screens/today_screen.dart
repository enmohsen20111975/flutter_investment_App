// ============================================================================
// مساعد الاستثمار Flutter - Today Screen (التبويب الأول: اليوم)
// يجمع أهم معلومات اليوم في شاشة واحدة دون تكرار محركات التحليل:
//   A. ملخص السوق وحالته (Regime + Index)
//   B. فرص المضارب الحي (SPECULATIVE_LIVE)
//   C. فرص تحت المراقبة (WATCHING / ARMED)
//   D. ملخص المحفظة (الحقيقي فقط)
//   E. التنبيهات المهمة
// ============================================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/client.dart';
import '../models/portfolio.dart';
import '../models/radar_models.dart';
import '../theme/colors.dart';
import '../widgets/daily_intelligence_card.dart';
import 'alerts_center_screen.dart';
import 'stock_history_screen.dart';

class TodayScreen extends StatefulWidget {
  final int marketVersion;
  final void Function(int tabIndex)? onSwitchTab;

  const TodayScreen({
    super.key,
    this.marketVersion = 0,
    this.onSwitchTab,
  });

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  bool _loading = true;
  String? _error;
  String _market = 'EGX';

  Map<String, dynamic> _regime = {};
  Map<String, dynamic>? _mainIndex;
  String? _marketUpdatedAt;

  List<SpeculativeLiveOpportunity> _speculativeLive = [];
  List<RadarOpportunity> _watchingOpportunities = [];
  bool _opportunityAvailable = true;

  PortfolioResponse? _portfolio;
  bool _portfolioUnauthorized = false;

  List<Map<String, dynamic>> _alerts = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void didUpdateWidget(covariant TodayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.marketVersion != widget.marketVersion) {
      _loadAll();
    }
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final market = (prefs.getString('active_market') ?? 'EGX').toUpperCase();
      _market = market;

      final results = await Future.wait([
        api.getMarketRegime(market: market).catchError((_) => <String, dynamic>{}),
        api.getMarketIndices().catchError((_) => <dynamic>[]),
        api.getSpeculativeLiveOpportunities(market: market, limit: 6).catchError((_) => <SpeculativeLiveOpportunity>[]),
        api.getOpportunityRadar(market: market, stage: 'ALL').catchError(
              (_) => OpportunityRadarResponse(
                success: false,
                available: false,
                counts: const {},
                items: const [],
              ),
            ),
        api.getMobilePortfolio().then<PortfolioResponse?>((v) {
          _portfolioUnauthorized = false;
          return v;
        }).catchError((_) {
          _portfolioUnauthorized = true;
          return null;
        }),
        _fetchTopAlerts(),
      ]);

      if (!mounted) return;

      final regimeData = results[0] as Map<String, dynamic>;
      final indices = results[1] as List<dynamic>;
      final specLive = results[2] as List<SpeculativeLiveOpportunity>;
      final oppRadar = results[3] as OpportunityRadarResponse;
      final portfolio = results[4] as PortfolioResponse?;
      final alerts = results[5] as List<Map<String, dynamic>>;

      Map<String, dynamic>? matchedIndex;
      for (final idx in indices.whereType<Map>()) {
        final m = Map<String, dynamic>.from(idx);
        final sym = (m['symbol'] ?? m['name'] ?? '').toString().toUpperCase();
        if (market == 'EGX' && sym.contains('EGX30')) {
          matchedIndex = m;
          break;
        } else if (market == 'TADAWUL' && (sym.contains('TASI') || sym.contains('TADAWUL'))) {
          matchedIndex = m;
          break;
        }
      }
      matchedIndex ??= indices.whereType<Map>().isNotEmpty
          ? Map<String, dynamic>.from(indices.whereType<Map>().first)
          : null;

      final watchList = oppRadar.items
          .where((o) =>
              o.discoveryState.toUpperCase() == 'WATCHING' ||
              o.discoveryState.toUpperCase() == 'ARMED')
          .take(6)
          .toList();

      setState(() {
        _regime = regimeData;
        _mainIndex = matchedIndex;
        _marketUpdatedAt =
            (regimeData['updated_at'] ?? regimeData['timestamp'])?.toString();
        _speculativeLive = specLive;
        _watchingOpportunities = watchList;
        _opportunityAvailable = oppRadar.available;
        _portfolio = portfolio;
        _alerts = alerts;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل ملخص اليوم: $e';
        _loading = false;
      });
    }
  }

  Future<List<Map<String, dynamic>>> _fetchTopAlerts() async {
    try {
      final res = await api.dio.get('/api/notifications');
      final data = res.data;
      List raw = const [];
      if (data is List) {
        raw = data;
      } else if (data is Map) {
        final l = data['notifications'] ?? data['items'] ?? data['data'] ?? const [];
        if (l is List) raw = l;
      }
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .take(5)
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.quantumBg,
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.quantumEmerald),
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline,
                              size: 48, color: AppColors.danger),
                          const SizedBox(height: 12),
                          Text(_error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70)),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadAll,
                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: AppColors.quantumEmerald,
                    onRefresh: _loadAll,
                    child: ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        _buildMarketSummaryCard(),
                        const SizedBox(height: 14),
                        DailyIntelligenceCard(
                          market: _market,
                          key: ValueKey(
                              'intel_${_market}_${widget.marketVersion}'),
                        ),
                        const SizedBox(height: 14),
                        _buildSpeculativeLiveSection(),
                        const SizedBox(height: 14),
                        _buildWatchingSection(),
                        const SizedBox(height: 14),
                        _buildPortfolioSummarySection(),
                        const SizedBox(height: 14),
                        _buildAlertsSection(),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
      ),
    );
  }

  // A. ملخص السوق
  Widget _buildMarketSummaryCard() {
    final regime = (_regime['regime'] ?? 'غير متاح').toString().toUpperCase();
    final regimeColor = regime == 'AGGRESSIVE'
        ? AppColors.quantumEmerald
        : regime == 'DEFENSIVE'
            ? AppColors.quantumCrimson
            : AppColors.warning;
    final idxName = _mainIndex?['name_ar'] ?? _mainIndex?['symbol'] ?? 'المؤشر الرئيسي';
    final idxVal = _mainIndex?['current_value'] ?? _mainIndex?['value'];
    final idxChg = (_mainIndex?['change_percent'] as num?)?.toDouble();

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.today_rounded, color: AppColors.quantumEmerald, size: 18),
              const SizedBox(width: 8),
              Text(
                'ملخص السوق • $_market',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: regimeColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: regimeColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  regime,
                  style: TextStyle(
                      color: regimeColor, fontWeight: FontWeight.bold, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(idxName.toString(),
                        style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(
                      idxVal != null ? '$idxVal' : 'غير متاح',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18),
                    ),
                  ],
                ),
              ),
              if (idxChg != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: (idxChg >= 0 ? AppColors.quantumEmerald : AppColors.quantumCrimson)
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${idxChg >= 0 ? '+' : ''}${idxChg.toStringAsFixed(2)}%',
                    style: TextStyle(
                      color: idxChg >= 0 ? AppColors.quantumEmerald : AppColors.quantumCrimson,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),
          if (_marketUpdatedAt != null) ...[
            const SizedBox(height: 8),
            Text(
              'آخر تحديث: $_marketUpdatedAt',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  // B. فرص المضارب الحي
  Widget _buildSpeculativeLiveSection() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'فرص المضارب الحي (SPECULATIVE_LIVE)',
            Icons.bolt_rounded,
            AppColors.quantumGold,
            actionLabel: 'فتح الرادار',
            onAction: () => widget.onSwitchTab?.call(1),
          ),
          const SizedBox(height: 10),
          if (_speculativeLive.isEmpty)
            const Text(
              'لا توجد فرص مضارب حي نشطة حالياً لهذا السوق.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            )
          else
            ..._speculativeLive.map((opp) => _buildSpecRow(opp)),
        ],
      ),
    );
  }

  Widget _buildSpecRow(SpeculativeLiveOpportunity opp) {
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => StockHistoryScreen(ticker: opp.ticker)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.quantumSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.quantumGlassBorder),
        ),
        child: Row(
          children: [
            Text(opp.ticker,
                style: const TextStyle(
                    color: AppColors.quantumGold,
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                opp.entryPrice != null
                    ? 'مرجعي: ${opp.entryPrice!.toStringAsFixed(2)}'
                        '${opp.targetPrice != null ? ' • هدف: ${opp.targetPrice!.toStringAsFixed(2)}' : ''}'
                        '${opp.stopLoss != null ? ' • وقف: ${opp.stopLoss!.toStringAsFixed(2)}' : ''}'
                    : 'السعر المرجعي غير متاح',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.quantumEmerald.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                opp.status,
                style: const TextStyle(
                    color: AppColors.quantumEmerald,
                    fontSize: 10,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // C. فرص تحت المراقبة (WATCHING / ARMED)
  Widget _buildWatchingSection() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'فرص تحت المراقبة (WATCH / ARMED)',
            Icons.visibility_rounded,
            AppColors.info,
            actionLabel: 'دورة الفرصة',
            onAction: () => widget.onSwitchTab?.call(1),
          ),
          const SizedBox(height: 10),
          if (!_opportunityAvailable)
            const Text(
              'بيانات دورة الفرصة غير متاحة حالياً من المصدر.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            )
          else if (_watchingOpportunities.isEmpty)
            const Text(
              'لا توجد فرص في مرحلة الانتظار أو الاستعداد حالياً.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            )
          else
            ..._watchingOpportunities.map((o) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => StockHistoryScreen(ticker: o.ticker)),
                  ),
                  title: Text(o.ticker,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    'المرحلة: ${o.discoveryState}${o.scenarioType != null ? ' • ${o.scenarioType}' : ''}',
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_left, color: Colors.white38),
                )),
        ],
      ),
    );
  }

  // D. ملخص المحفظة
  Widget _buildPortfolioSummarySection() {
    final summary = _portfolio?.summary;
    final positions = _portfolio?.positions ?? const [];
    final hasMissing = (summary?.hasIncompletePrices ?? false) ||
        positions.any((p) => !p.hasValidPrice);

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'ملخص محفظتي',
            Icons.account_balance_wallet_rounded,
            AppColors.quantumEmerald,
            actionLabel: 'عرض المحفظة',
            onAction: () => widget.onSwitchTab?.call(3),
          ),
          const SizedBox(height: 10),
          if (_portfolioUnauthorized)
            const Text(
              'سجّل الدخول لعرض ملخص محفظتك الفعلي.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            )
          else if (positions.isEmpty)
            const Text(
              'لا توجد مراكز مفتوحة في المحفظة حالياً.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            )
          else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _metric('المراكز', '${positions.length}'),
                _metric(
                  'التكلفة',
                  '${(summary?.totalCostBasis ?? 0).toStringAsFixed(0)} ج.م',
                ),
                _metric(
                  'القيمة السوقية',
                  (!hasMissing && summary?.totalMarketValue != null)
                      ? '${summary!.totalMarketValue!.toStringAsFixed(0)} ج.م'
                      : 'غير مكتملة',
                  color: hasMissing ? AppColors.warning : Colors.white,
                ),
              ],
            ),
            if (hasMissing) ...[
              const SizedBox(height: 6),
              const Text(
                'تنبيه: بعض الأسعار غير متوفرة حالياً، لذلك لم يتم احتساب قيمة سوقية مؤكدة.',
                style: TextStyle(color: AppColors.warning, fontSize: 11),
              ),
            ],
          ],
        ],
      ),
    );
  }

  // E. التنبيهات المهمة
  Widget _buildAlertsSection() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'التنبيهات المهمة',
            Icons.notifications_active_rounded,
            AppColors.warning,
            actionLabel: 'الكل',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AlertsCenterScreen()),
            ),
          ),
          const SizedBox(height: 10),
          if (_alerts.isEmpty)
            const Text(
              'لا توجد تنبيهات عاجلة حالياً.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            )
          else
            ..._alerts.map((a) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.circle, size: 8, color: AppColors.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          (a['title'] ?? a['message'] ?? 'تنبيه').toString(),
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.quantumGlass,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.quantumGlassBorder),
      ),
      child: child,
    );
  }

  Widget _sectionHeader(
    String title,
    IconData icon,
    Color color, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(actionLabel,
                style: TextStyle(color: color, fontSize: 12)),
          ),
      ],
    );
  }

  Widget _metric(String label, String value, {Color color = Colors.white}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 14)),
      ],
    );
  }
}
