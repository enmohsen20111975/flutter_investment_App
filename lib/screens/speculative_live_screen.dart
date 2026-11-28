// ============================================================================
// مساعد الاستثمار Flutter - Speculative Live Screen (المضارب الحي)
// يعرض فرص SPECULATIVE_LIVE فقط (persona='gambler', track='speculative_live')
// ============================================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/client.dart';
import '../core/official_links.dart';
import '../models/radar_models.dart';
import '../theme/colors.dart';
import 'stock_history_screen.dart';

class SpeculativeLiveScreen extends StatefulWidget {
  final int marketVersion;

  const SpeculativeLiveScreen({super.key, this.marketVersion = 0});

  @override
  State<SpeculativeLiveScreen> createState() => _SpeculativeLiveScreenState();
}

class _SpeculativeLiveScreenState extends State<SpeculativeLiveScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  bool _loading = true;
  String? _error;
  String _market = 'EGX';
  List<SpeculativeLiveOpportunity> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SpeculativeLiveScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.marketVersion != widget.marketVersion) {
      _load(forceRefresh: true);
    }
  }

  Future<void> _load({bool forceRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final market = (prefs.getString('active_market') ?? 'EGX').toUpperCase();
      _market = market;
      final items = await api.getSpeculativeLiveOpportunities(
        market: market,
        limit: 30,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل فرص المضارب الحي: $e';
        _loading = false;
      });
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
                child: CircularProgressIndicator(color: AppColors.quantumGold))
            : _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline,
                            size: 48, color: AppColors.danger),
                        const SizedBox(height: 12),
                        Text(_error!,
                            style: const TextStyle(color: Colors.white70)),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () => _load(forceRefresh: true),
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    color: AppColors.quantumGold,
                    onRefresh: () => _load(forceRefresh: true),
                    child: _items.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 120),
                              const Icon(Icons.bolt_outlined,
                                  size: 56, color: Colors.white30),
                              const SizedBox(height: 12),
                              Center(
                                child: Text(
                                  'لا توجد فرص مضارب حي حالياً في سوق $_market',
                                  style: const TextStyle(color: Colors.white54),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: _items.length + 1,
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.bolt_rounded,
                                          color: AppColors.quantumGold,
                                          size: 18),
                                      const SizedBox(width: 6),
                                      Text(
                                        'المضارب الحي • $_market (${_items.length})',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14),
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        icon: const Icon(Icons.refresh,
                                            color: Colors.white70, size: 18),
                                        onPressed: () =>
                                            _load(forceRefresh: true),
                                      ),
                                    ],
                                  ),
                                );
                              }
                              final opp = _items[index - 1];
                              return _buildCard(opp);
                            },
                          ),
                  ),
      ),
    );
  }

  Widget _buildCard(SpeculativeLiveOpportunity opp) {
    final isPending = opp.status.toUpperCase() == 'PENDING';
    final isWin = opp.status.toUpperCase().contains('HIT') ||
        opp.status.toUpperCase().contains('PROFIT');
    final statusColor = isWin
        ? AppColors.quantumEmerald
        : isPending
            ? AppColors.quantumGold
            : AppColors.quantumCrimson;

    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => StockHistoryScreen(ticker: opp.ticker)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.quantumGlass,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.quantumGlassBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  opp.ticker,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.quantumGold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    opp.signal,
                    style: const TextStyle(
                        color: AppColors.quantumGold,
                        fontSize: 10,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    opp.status,
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.share_rounded, size: 18),
                  color: Colors.white70,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'مشاركة',
                  onPressed: () => OfficialLinks.showQuickShareModal(
                    context,
                    title: 'فرصة مضارب حي: ${opp.ticker}',
                    body: _shareBody(opp),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
             Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _level('المرجعي', opp.entryPrice),
                _level('الهدف', opp.targetPrice, color: AppColors.quantumEmerald),
                if (opp.targetPrice2 != null)
                  _level('هدف 2', opp.targetPrice2, color: AppColors.quantumEmerald),
                _level('الوقف', opp.stopLoss, color: AppColors.quantumCrimson),
                _level('R:R', opp.riskReward, suffix: 'x'),
              ],
            ),
            if (opp.preferredEntryPrice != null || (opp.entryGuidance != null && opp.entryGuidance!.isNotEmpty)) ...[
              const SizedBox(height: 8),
              Text(
                'إرشاد الدخول: ${opp.preferredEntryPrice != null ? opp.preferredEntryPrice!.toStringAsFixed(2) : ''}${opp.entryGuidance != null && opp.entryGuidance!.isNotEmpty ? ' — ${opp.entryGuidance}' : ''}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
            if (opp.detectedAt != null) ...[
              const SizedBox(height: 8),
              Text(
                'وقت الرصد: ${opp.detectedAt}',
                style: const TextStyle(color: Colors.white38, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _level(String label, double? val,
      {Color color = Colors.white, String suffix = ''}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 10)),
        const SizedBox(height: 2),
        Text(
          val != null ? '${val.toStringAsFixed(2)}$suffix' : '—',
          style: TextStyle(
              color: color, fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    );
  }

  String _fmt(double? v) => v != null ? v.toStringAsFixed(2) : '—';

  String _shareBody(SpeculativeLiveOpportunity opp) {
    return 'الإشارة: ${opp.signal}\n'
        'السعر المرجعي: ${_fmt(opp.entryPrice)}\n'
        'الهدف 1: ${_fmt(opp.targetPrice)}\n'
        'الهدف 2: ${_fmt(opp.targetPrice2)}\n'
        'الوقف: ${_fmt(opp.stopLoss)}\n'
        'R:R: ${opp.riskReward != null ? '${opp.riskReward!.toStringAsFixed(2)}x' : '—'}';
  }
}
