// ============================================================================
// مساعد الاستثمار Flutter - Today Screen (التبويب الأول: اليوم)
// يجمع أهم معلومات اليوم في شاشة واحدة دون تكرار محركات التحليل:
//   A. ملخص السوق وحالته (Regime + Index)
//   B. فرص المضارب الحي (SPECULATIVE_LIVE)
//   C. فرص تحت المراقبة (WATCHING / ARMED)
//   D. ملخص المحفظة (الحقيقي فقط)
//   E. التنبيهات المهمة
// ============================================================================

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/client.dart';
import '../models/portfolio.dart';
import '../models/radar_models.dart';
import '../theme/colors.dart';
import '../theme/app_palette.dart';
import '../widgets/daily_intelligence_card.dart';
import '../widgets/stock_logo.dart';
import '../widgets/market_badge.dart';
import 'alerts_center_screen.dart';
import 'stock_history_screen.dart';
import '../core/price_level_utils.dart';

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
  bool _opportunityDerived = false;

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
        _opportunityDerived = oppRadar.isDerived;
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
        backgroundColor: context.palette.background,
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
                              style: TextStyle(color: context.palette.textSecondary)),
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
                style: TextStyle(
                    color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(width: 8),
              MarketBadgeWidget(marketCode: _market, height: 22, showCode: true),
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
                        style: TextStyle(color: context.palette.textSecondary, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(
                      idxVal != null ? '$idxVal' : 'غير متاح',
                      style: TextStyle(
                          color: context.palette.text,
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
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('حالة السوق',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(width: 10),
              _buildRegimeGauge(regime),
            ],
          ),
          if (_marketUpdatedAt != null) ...[
            const SizedBox(height: 8),
            Text(
              'آخر تحديث: $_marketUpdatedAt',
              style: TextStyle(color: context.palette.textMuted, fontSize: 11),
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
            Text(
              'لا توجد فرص مضارب حي نشطة حالياً لهذا السوق.',
              style: TextStyle(color: context.palette.textMuted, fontSize: 12),
            )
          else
            ..._speculativeLive.map((opp) => _buildSpecRow(opp)),
        ],
      ),
    );
  }

  Widget _buildSpecRow(SpeculativeLiveOpportunity opp) {
    // Validate stop-loss against entry price
    final double? validatedStopLoss = resolveStopLossPrice(
      rawStopLoss: opp.stopLoss,
      referencePrice: opp.entryPrice,
      action: opp.signal,
    );

    // Validate target price against entry price
    final double? validatedTargetPrice = resolveTargetPrice(
      rawTarget: opp.targetPrice,
      referencePrice: opp.entryPrice,
      action: opp.signal,
    );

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
            StockLogoWidget(ticker: opp.ticker, size: 34, borderRadius: 8),
            const SizedBox(width: 10),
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
                        '${validatedTargetPrice != null ? ' • هدف: ${validatedTargetPrice.toStringAsFixed(2)}' : (opp.targetPrice != null ? ' • هدف: ${opp.targetPrice!.toStringAsFixed(2)}' : '')}'
                        '${validatedStopLoss != null ? ' • وقف: ${validatedStopLoss.toStringAsFixed(2)}' : (opp.stopLoss != null ? ' • وقف: ${opp.stopLoss!.toStringAsFixed(2)}' : '')}'
                    : 'السعر المرجعي غير متاح',
                style: TextStyle(color: context.palette.textSecondary, fontSize: 11),
              ),
            ),
            // Stop-loss badge with danger color if present
            if (validatedStopLoss != null || opp.stopLoss != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  validatedStopLoss != null
                      ? 'SL: ${validatedStopLoss.toStringAsFixed(2)}'
                      : 'SL: ${opp.stopLoss!.toStringAsFixed(2)}',
                  style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 10,
                      fontWeight: FontWeight.bold),
                ),
              )
            else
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
          if (_opportunityDerived) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.5)),
              ),
              child: const Text(
                'مستنتج من الرادار',
                style: TextStyle(
                    color: AppColors.warning,
                    fontSize: 10,
                    fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'بيانات تقديرية مستنتجة من رادار السيولة (سجل دورة الفرصة الرسمي غير متاح حالياً).',
              style: TextStyle(color: AppColors.warning, fontSize: 11),
            ),
            const SizedBox(height: 8),
          ],
          if (!_opportunityAvailable)
            Text(
              'بيانات دورة الفرصة غير متاحة حالياً من المصدر.',
              style: TextStyle(color: context.palette.textMuted, fontSize: 12),
            )
          else if (_watchingOpportunities.isEmpty)
            Text(
              'لا توجد فرص في مرحلة الانتظار أو الاستعداد حالياً.',
              style: TextStyle(color: context.palette.textMuted, fontSize: 12),
            )
          else
            ..._watchingOpportunities.map((o) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: StockLogoWidget(ticker: o.ticker, size: 34, borderRadius: 8),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => StockHistoryScreen(ticker: o.ticker)),
                  ),
                  title: Text(o.ticker,
                      style: TextStyle(
                          color: context.palette.text, fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    'المرحلة: ${o.discoveryState}${o.scenarioType != null ? ' • ${o.scenarioType}' : ''}',
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 11),
                  ),
                  trailing: Icon(Icons.chevron_left, color: context.palette.textMuted),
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
            Text(
              'سجّل الدخول لعرض ملخص محفظتك الفعلي.',
              style: TextStyle(color: context.palette.textMuted, fontSize: 12),
            )
          else if (positions.isEmpty)
            Text(
              'لا توجد مراكز مفتوحة في المحفظة حالياً.',
              style: TextStyle(color: context.palette.textMuted, fontSize: 12),
            )
          else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _metric('المراكز', '${positions.length}',
                      icon: Icons.account_balance_wallet_rounded,
                      color: AppColors.quantumEmerald),
                ),
                Expanded(
                  child: _metric(
                    'التكلفة',
                    '${(summary?.totalCostBasis ?? 0).toStringAsFixed(0)} ج.م',
                    icon: Icons.attach_money_rounded,
                    color: AppColors.info,
                  ),
                ),
                Expanded(
                  child: _metric(
                    'القيمة السوقية',
                    (!hasMissing && summary?.totalMarketValue != null)
                        ? '${summary!.totalMarketValue!.toStringAsFixed(0)} ج.م'
                        : 'غير مكتملة',
                    color: hasMissing ? AppColors.warning : context.palette.text,
                    icon: Icons.show_chart_rounded,
                  ),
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
            Text(
              'لا توجد تنبيهات عاجلة حالياً.',
              style: TextStyle(color: context.palette.textMuted, fontSize: 12),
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
        color: context.palette.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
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
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.45), width: 1),
          ),
          child: Icon(icon, color: color, size: 17),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
                color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14),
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

  Widget _metric(String label, String value,
      {Color? color, IconData? icon}) {
    final resolvedColor = color ?? context.palette.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: resolvedColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                      color: resolvedColor.withValues(alpha: 0.45), width: 1),
                ),
                child: Icon(icon, size: 14, color: resolvedColor),
              ),
            if (icon != null) const SizedBox(width: 6),
            Text(label,
                style:
                    TextStyle(color: context.palette.textMuted, fontSize: 11)),
          ],
        ),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                color: resolvedColor,
                fontWeight: FontWeight.bold,
                fontSize: 14)),
      ],
    );
  }

  // ‑‑ Market Regime Visual Gauge (radial semi-circle arc) ‑‑
  Widget _buildRegimeGauge(String regime) {
    double progress;
    Color color;
    switch (regime) {
      case 'AGGRESSIVE':
        progress = 0.92;
        color = AppColors.quantumEmerald;
        break;
      case 'DEFENSIVE':
        progress = 0.22;
        color = AppColors.quantumCrimson;
        break;
      default:
        progress = 0.55;
        color = AppColors.warning;
    }
    return SizedBox(
      width: 120,
      height: 66,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          CustomPaint(
            size: const Size(120, 60),
            painter: _RegimeArcPainter(
              sweep: progress,
              color: color,
              trackColor: context.palette.border,
            ),
          ),
          Positioned(
            bottom: 2,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  regime,
                  style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 11),
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: TextStyle(
                      color: context.palette.textMuted, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints a 180° semi-circle gauge track with a filled arc.
class _RegimeArcPainter extends CustomPainter {
  final double sweep; // 0..1
  final Color color;
  final Color trackColor;

  _RegimeArcPainter({
    required this.sweep,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 4);
    final radius = (size.width / 2) * 0.9;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, math.pi, math.pi, false, trackPaint);

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, math.pi, math.pi * sweep.clamp(0.0, 1.0), false,
        fillPaint);
  }

  @override
  bool shouldRepaint(covariant _RegimeArcPainter oldDelegate) =>
      oldDelegate.sweep != sweep ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}
