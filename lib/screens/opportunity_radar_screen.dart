// ============================================================================
// مساعد الاستثمار Flutter - Opportunity Radar Screen (دورة الفرصة)
// يستعرض /api/opportunity-radar?market={m}&stage={s}
// ============================================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/client.dart';
import '../models/radar_models.dart';
import '../theme/colors.dart';
import 'stock_history_screen.dart';

class OpportunityRadarScreen extends StatefulWidget {
  final int marketVersion;

  const OpportunityRadarScreen({super.key, this.marketVersion = 0});

  @override
  State<OpportunityRadarScreen> createState() => _OpportunityRadarScreenState();
}

class _OpportunityRadarScreenState extends State<OpportunityRadarScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const _stages = <Map<String, String>>[
    {'key': 'ALL', 'label': 'الكل'},
    {'key': 'EARLY_DISCOVERY', 'label': 'اكتشاف مبكر'},
    {'key': 'WATCHING', 'label': 'مراقبة'},
    {'key': 'ARMED', 'label': 'جاهز'},
    {'key': 'TRIGGERED', 'label': 'مُفعّل'},
    {'key': 'INVALIDATED', 'label': 'ملغي'},
  ];

  bool _loading = true;
  String _market = 'EGX';
  String _stage = 'ALL';
  OpportunityRadarResponse? _resp;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant OpportunityRadarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.marketVersion != widget.marketVersion) {
      _load(forceRefresh: true);
    }
  }

  Future<void> _load({bool forceRefresh = false}) async {
    if (!mounted) return;
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    final market = (prefs.getString('active_market') ?? 'EGX').toUpperCase();
    _market = market;
    final resp = await api.getOpportunityRadar(
      market: market,
      stage: _stage,
      forceRefresh: forceRefresh,
    );
    if (!mounted) return;
    setState(() {
      _resp = resp;
      _loading = false;
    });
  }

  Widget _derivedBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.warning, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مستنتج من الرادار',
                  style: TextStyle(
                    color: AppColors.warning,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'بيانات تقديرية مستنتجة من رادار السيولة (سجل دورة الفرصة الرسمي غير متاح حالياً)',
                  style: TextStyle(
                    color: AppColors.warning.withValues(alpha: 0.9),
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final resp = _resp;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.quantumBg,
        body: Column(
          children: [
            if (resp != null && resp.isDerived) _derivedBanner(),
            // Stage filter chips
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _stages.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  final st = _stages[i];
                  final key = st['key']!;
                  final count = resp?.counts[key];
                  final selected = _stage == key;
                  return ChoiceChip(
                    label: Text(
                      count != null ? '${st['label']} ($count)' : st['label']!,
                      style: TextStyle(
                        fontSize: 11,
                        color: selected ? Colors.black : Colors.white70,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    selected: selected,
                    selectedColor: AppColors.quantumEmerald,
                    backgroundColor: AppColors.quantumSurface,
                    onSelected: (_) {
                      setState(() => _stage = key);
                      _load();
                    },
                  );
                },
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.quantumEmerald))
                  : (resp == null || !resp.available)
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.timeline_outlined,
                                    size: 56, color: Colors.white30),
                                const SizedBox(height: 12),
                                Text(
                                  resp?.reason ??
                                      'بيانات دورة الفرصة غير متاحة حالياً لسوق $_market',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white54),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: () => _load(forceRefresh: true),
                                  child: const Text('تحديث'),
                                ),
                              ],
                            ),
                          ),
                        )
                          : RefreshIndicator(
                          color: AppColors.quantumEmerald,
                          onRefresh: () => _load(forceRefresh: true),
                          child: resp.items.isEmpty
                              ? ListView(
                                  children: const [
                                    SizedBox(height: 120),
                                    Center(
                                      child: Text(
                                        'لا توجد فرص في هذه المرحلة حالياً',
                                        style: TextStyle(color: Colors.white54),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.all(12),
                                  itemCount: resp.items.length,
                                  itemBuilder: (context, idx) {
                                    final item = resp.items[idx];
                                    final derived = resp.isDerived;
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      decoration: BoxDecoration(
                                        color: AppColors.quantumGlass,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                            color:
                                                AppColors.quantumGlassBorder),
                                      ),
                                      child: ListTile(
                                        onTap: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => StockHistoryScreen(
                                                ticker: item.ticker),
                                          ),
                                        ),
                                        title: Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              item.ticker,
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppColors.info
                                                    .withValues(alpha: 0.18),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                item.discoveryState,
                                                style: const TextStyle(
                                                    color: AppColors.info,
                                                    fontSize: 10,
                                                    fontWeight:
                                                        FontWeight.bold),
                                              ),
                                            ),
                                            if (derived)
                                              Container(
                                                padding: const EdgeInsets
                                                    .symmetric(
                                                    horizontal: 6,
                                                    vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: AppColors.warning
                                                      .withValues(alpha: 0.18),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: const Text(
                                                  'مستنتج من الرادار',
                                                  style: TextStyle(
                                                      color: AppColors.warning,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold),
                                                ),
                                              ),
                                          ],
                                        ),
                                        subtitle: Text(
                                          '${item.signalState ?? '—'}'
                                          '${item.scenarioType != null ? ' • ${item.scenarioType}' : ''}'
                                          '${item.updatedAt != null ? ' • ${item.updatedAt}' : ''}',
                                          style: const TextStyle(
                                              color: Colors.white54,
                                              fontSize: 11),
                                        ),
                                        trailing: const Icon(
                                            Icons.chevron_left,
                                            color: Colors.white38),
                                      ),
                                    );
                                  },
                                ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
