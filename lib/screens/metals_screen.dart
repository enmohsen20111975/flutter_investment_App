// ============================================================================
// مساعد الاستثمار Flutter - Metals Screen (Gold & Silver)
// Shows real-time gold/silver prices, historical charts, and gold weight calculator.
// Uses: GET /api/metals/gold, GET /api/metals/gold/history
// ============================================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/official_links.dart';
import '../theme/colors.dart';
import '../api/client.dart';
import '../models/types.dart';
import '../widgets/state_view.dart';

class MetalsScreen extends StatefulWidget {
  const MetalsScreen({super.key});

  @override
  State<MetalsScreen> createState() => _MetalsScreenState();
}

class _MetalsScreenState extends State<MetalsScreen> {
  Future<GoldResponse?>? _goldPricesFuture;
  Future<List<GoldHistoryPoint>>? _historyFuture;
  Future<Map<String, dynamic>>? _macroFuture;

  String _selectedKarat = '24';
  int _selectedDays = 30;

  // Calculator controller
  final _weightCtrl = TextEditingController();
  String _calcKarat = '24';
  double _calcResult = 0;

  @override
  void initState() {
    super.initState();
    _goldPricesFuture = _fetchGoldPrices();
    _historyFuture = _fetchGoldHistory();
    _macroFuture = _fetchMacro();
  }

  Future<GoldResponse?> _fetchGoldPrices() async {
    try {
      final data = await api.getGold();
      return GoldResponse.fromJson(data);
    } catch (e) {
      debugPrint('[Metals] Error fetching prices: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>> _fetchMacro() async {
    final prefs = await SharedPreferences.getInstance();
    final market = (prefs.getString('active_market') ?? 'EGX').toUpperCase();
    try {
      final macro = await api.getCrossAssetMacro(market: market, days: 30);
      if (!macro.success) return {};
      return {
        'goldFairValueGap': macro.goldFairValueGap,
        'realPurchasingPower': macro.realPurchasingPower,
        'measuredCorrelations': macro.measuredCorrelations,
        'dateFrom': macro.dateFrom,
        'dateTo': macro.dateTo,
        'series': macro.series.map((e) => e.raw).toList(),
        'market': macro.market,
        'indexSymbol': macro.indexSymbol,
        'currency': macro.currency,
        'days': macro.days,
      };
    } catch (e) {
      debugPrint('[Metals] macro error: $e');
      return {};
    }
  }

  Future<List<GoldHistoryPoint>> _fetchGoldHistory() async {
    try {
      final list =
          await api.getGoldHistory(karat: _selectedKarat, days: _selectedDays);
      return list
          .map((e) => GoldHistoryPoint.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[Metals] Error fetching history: $e');
      return [];
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _goldPricesFuture = _fetchGoldPrices();
      _historyFuture = _fetchGoldHistory();
      _macroFuture = _fetchMacro();
      _weightCtrl.clear();
      _calcResult = 0;
    });
  }

  void _calculateGoldValue(List<GoldPrice> karats, double silverPrice) {
    final weight = double.tryParse(_weightCtrl.text) ?? 0;
    if (weight <= 0) {
      setState(() => _calcResult = 0);
      return;
    }

    double pricePerGram = 0;
    if (_calcKarat == 'silver') {
      pricePerGram = silverPrice;
    } else {
      final kp = karats.firstWhere((k) => k.key == _calcKarat,
          orElse: () => GoldPrice(key: '', nameAr: '', pricePerGram: 0));
      pricePerGram = kp.pricePerGram;
    }

    setState(() {
      _calcResult = weight * pricePerGram;
    });
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          title: const Text('الذهب والمعادن',
              style:
                  TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold, color: AppColors.text)),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.share_rounded, size: 18),
              tooltip: 'مشاركة',
              onPressed: () async {
                final data = await _goldPricesFuture;
                if (!mounted || data == null) return;
                final karats = data.prices?.karats ?? [];
                final ounce = data.prices?.ounce;
                GoldPrice? findKarat(String key) {
                  for (final k in karats) {
                    if (k.key == key) return k;
                  }
                  return null;
                }

                String karatLine(String key) {
                  final k = findKarat(key);
                  if (k == null) return '';
                  return '${k.nameAr}: ${k.pricePerGram.toStringAsFixed(0)} ج.م';
                }

                final body = [
                  karatLine('24'),
                  karatLine('21'),
                  karatLine('18'),
                  if (ounce != null)
                    'أونصة الذهب: ${ounce.price.toStringAsFixed(0)} ج.م',
                ].where((s) => s.isNotEmpty).join('\n');
                if (!mounted) return;
                OfficialLinks.showQuickShareModal(
                  context,
                  title: 'أسعار الذهب اليوم',
                  body: body.isEmpty ? 'لا توجد بيانات أسعار متاحة' : body,
                );
              },
            ),
          ],
        ),
        body: FutureBuilder<GoldResponse?>(
          future: _goldPricesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              );
            }
            if (snapshot.hasError || snapshot.data == null) {
              return StateView(
                error: snapshot.hasError
                    ? snapshot.error.toString()
                    : 'حدث خطأ أثناء تحميل بيانات الذهب',
                onRetry: _refresh,
              );
            }

            final goldData = snapshot.data!;
            final prices = goldData.prices;
            final karats = prices?.karats ?? [];
            final silver = prices?.silver;
            final ounce = prices?.ounce;

            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const HeaderCard(
                      icon: Icons.diamond_outlined,
                      title: 'الذهب والمعادن الثمينة',
                      subtitle:
                          'أسعار المعادن الثمينة والعيارات المختلفة لحظة بلحظة',
                      gradientColors: [Color(0xFFD97706), Color(0xFFF59E0B)],
                    ),
                    const SizedBox(height: 16),

                    // Ounce and Silver Header Cards
                    Row(
                      children: [
                        if (ounce != null)
                          Expanded(
                            child: _buildOunceCard(ounce),
                          ),
                        if (silver != null) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildSilverCard(silver),
                          ),
                        ]
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Karats Grid
                    if (karats.isNotEmpty) ...[
                      const SectionHeader(
                          title: 'عيارات الذهب (سعر الجرام)',
                          icon: Icons.grid_view),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.4,
                        ),
                        itemCount: karats.length,
                        itemBuilder: (context, index) {
                          return _buildKaratCard(karats[index]);
                        },
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Chart Section
                    const SectionHeader(
                        title: 'المخطط التاريخي للأسعار',
                        icon: Icons.show_chart),
                    const SizedBox(height: 8),
                    _buildChartSection(karats),
                    const SizedBox(height: 20),

                    // Macro Analyst Section
                    const SectionHeader(
                        title: 'محلل الماكرو (الذهب / العملة / المؤشر)',
                        icon: Icons.insights),
                    const SizedBox(height: 8),
                    _buildMacroSection(),
                    const SizedBox(height: 20),
                    const SectionHeader(
                        title: 'حاسبة قيمة المعادن',
                        icon: Icons.calculate_outlined),
                    const SizedBox(height: 8),
                    _buildCalculatorSection(karats, silver?.pricePerGram ?? 0),
                    const SizedBox(height: 90),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMacroSection() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _macroFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data ?? {};
        if (data.isEmpty) {
          return const Text('بيانات الماكرو غير متوفرة حالياً',
              style: TextStyle(color: AppColors.textMuted));
        }

        final gap = data['goldFairValueGap'] is Map
            ? Map<String, dynamic>.from(data['goldFairValueGap'] as Map)
            : null;
        final gapLatest = gap?['latest'] is Map
            ? Map<String, dynamic>.from(gap!['latest'] as Map)
            : null;
        final rpp = data['realPurchasingPower'] is Map
            ? Map<String, dynamic>.from(data['realPurchasingPower'] as Map)
            : null;
        final corrs = data['measuredCorrelations'] is Map
            ? Map<String, dynamic>.from(data['measuredCorrelations'] as Map)
            : null;
        final corr30 = corrs?['30d'] is Map
            ? Map<String, dynamic>.from(corrs!['30d'] as Map)
            : null;

        final from = data['dateFrom']?.toString();
        final to = data['dateTo']?.toString();

        String fmtPct(dynamic v) =>
            v is num ? '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2)}%' : '—';
        String fmtNum(dynamic v) => v is num ? v.toStringAsFixed(2) : '—';

        Widget row(String label, String value) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(label,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.text)),
                ],
              ),
            );

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (from != null || to != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('الفترة: ${from ?? '—'} → ${to ?? '—'}',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textMuted)),
                ),
              row(
                'فجوة القيمة العادلة للذهب',
                fmtPct(gap?['latest_premium_discount_pct'] ??
                    gapLatest?['premium_discount_pct']),
              ),
              row(
                'دولار الصاغة الضمني / الرسمي',
                '${fmtNum(gapLatest?['implied_usd'])} / ${fmtNum(gapLatest?['official_usd'])}',
              ),
              const Divider(height: 14),
              row(
                'تغير المؤشر مقوّماً بالدولار',
                fmtPct(rpp?['index_in_usd_change_pct']),
              ),
              row(
                'تغير المؤشر مقوّماً بذهب عيار 21',
                fmtPct(rpp?['index_in_gold21_change_pct']),
              ),
              const Divider(height: 14),
              row('ارتباط المؤشر بالدولار (30 يوم)', fmtNum(corr30?['usd_rate'])),
              row('ارتباط المؤشر بعيار 21 (30 يوم)', fmtNum(corr30?['gold_21_gram'])),
              row('ارتباط المؤشر بالأونصة العالمية',
                  fmtNum(corr30?['global_ounce_usd'])),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOunceCard(GoldOunce ounce) {
    final isUp = (ounce.change ?? 0) >= 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.gradientGold,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('أوقية الذهب',
                  style: TextStyle(
                      color: AppColors.textDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
              Icon(Icons.stars, color: AppColors.textDark, size: 20),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${ounce.price.toStringAsFixed(0)} ج.م',
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: AppColors.textDark),
          ),
          const SizedBox(height: 4),
          if (ounce.change != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(isUp ? Icons.arrow_upward : Icons.arrow_downward,
                    color: isUp ? AppColors.success : AppColors.danger, size: 14),
                const SizedBox(width: 4),
                Text(
                  '${isUp ? '+' : ''}${ounce.change!.toStringAsFixed(0)} ج.م',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isUp ? AppColors.success : AppColors.danger),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSilverCard(SilverPrice silver) {
    final isUp = (silver.change ?? 0) >= 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('جرام الفضة',
                  style: TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
              Icon(Icons.circle, color: Colors.grey, size: 16),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${silver.pricePerGram.toStringAsFixed(1)} ج.م',
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: AppColors.text),
          ),
          if (silver.change != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(isUp ? Icons.trending_up : Icons.trending_down,
                    color: isUp ? AppColors.success : AppColors.danger, size: 14),
                const SizedBox(width: 4),
                Text(
                  '${isUp ? '+' : ''}${silver.change!.toStringAsFixed(1)} ج.م',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isUp ? AppColors.success : AppColors.danger),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildKaratCard(GoldPrice karat) {
    final isUp = (karat.change ?? 0) >= 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(karat.nameAr,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Text(
            '${karat.pricePerGram.toStringAsFixed(0)} ج.م',
            style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.white),
          ),
          if (karat.change != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(isUp ? Icons.arrow_upward : Icons.arrow_downward,
                    color: isUp ? AppColors.success : AppColors.danger, size: 12),
                const SizedBox(width: 4),
                Text(
                  '${isUp ? '+' : ''}${karat.change!.toStringAsFixed(0)}',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isUp ? AppColors.success : AppColors.danger),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChartSection(List<GoldPrice> karats) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          // Selectors Row
          Row(
            children: [
              // Karat Selector Dropdown
              Expanded(
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(8)),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      dropdownColor: Theme.of(context).colorScheme.surface,
                      value: _selectedKarat,
                      items: karats
                          .map((k) => DropdownMenuItem(
                                value: k.key,
                                child: Text(k.nameAr,
                                    style: const TextStyle(
                                        fontSize: 12, color: AppColors.text)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedKarat = val;
                            _historyFuture = _fetchGoldHistory();
                          });
                        }
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Timeframe selectors
              ...[7, 30, 90].map((days) => Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: ChoiceChip(
                      label: Text('$days يوم',
                          style: const TextStyle(fontSize: 11)),
                      selected: _selectedDays == days,
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.surfaceMuted,
                      labelStyle: TextStyle(
                          color: _selectedDays == days
                              ? AppColors.white
                              : AppColors.textSecondary),
                      onSelected: (val) {
                        if (val) {
                          setState(() {
                            _selectedDays = days;
                            _historyFuture = _fetchGoldHistory();
                          });
                        }
                      },
                    ),
                  )),
            ],
          ),
          const SizedBox(height: 20),

          // FutureBuilder for History Chart
          SizedBox(
            height: 200,
            child: FutureBuilder<List<GoldHistoryPoint>>(
              future: _historyFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary));
                }
                final points = snapshot.data ?? [];
                if (points.isEmpty) {
                  return const Center(
                      child: Text('لا توجد بيانات رسم بياني متاحة',
                          style: TextStyle(color: AppColors.textMuted)));
                }

                final prices = points.map((e) => e.price).toList();
                final maxPrice = prices.reduce((a, b) => a > b ? a : b);
                final minPrice = prices.reduce((a, b) => a < b ? a : b);
                final isUp = prices.last >= prices.first;

                return Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('أعلى: ${maxPrice.toStringAsFixed(0)} ج.م',
                            style: const TextStyle(
                                fontSize: 10, color: AppColors.success)),
                        Text('أدنى: ${minPrice.toStringAsFixed(0)} ج.م',
                            style: const TextStyle(
                                fontSize: 10, color: AppColors.danger)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _GoldChartPainter(
                            prices: prices,
                            color: isUp ? AppColors.success : AppColors.danger),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalculatorSection(List<GoldPrice> karats, double silverPrice) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Weight TextField
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _weightCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: AppColors.white),
                  decoration: const InputDecoration(
                    labelText: 'الوزن (بالجرام)',
                    hintText: 'مثال: 10',
                    prefixIcon: Icon(Icons.line_weight_outlined),
                  ),
                  onChanged: (_) => _calculateGoldValue(karats, silverPrice),
                ),
              ),
              const SizedBox(width: 10),
              // Karat Selector Dropdown
              Expanded(
                flex: 1,
                child: Container(
                  height: 58,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      dropdownColor: Theme.of(context).colorScheme.surface,
                      value: _calcKarat,
                      items: [
                        ...karats.map((k) => DropdownMenuItem(
                            value: k.key,
                            child: Text(k.nameAr,
                                style: const TextStyle(
                                    fontSize: 13, color: AppColors.text)))),
                        const DropdownMenuItem(
                            value: 'silver',
                            child: Text('فضة جرام',
                                style: TextStyle(
                                    fontSize: 13, color: AppColors.text))),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _calcKarat = val;
                          });
                          _calculateGoldValue(karats, silverPrice);
                        }
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Calculation Result
          if (_calcResult > 0)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: AppColors.gradientGold,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  const Text('القيمة التقريبية المعادلة',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark)),
                  const SizedBox(height: 6),
                  Text(
                    '${_calcResult.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// Line chart painter for gold history
class _GoldChartPainter extends CustomPainter {
  final List<double> prices;
  final Color color;

  _GoldChartPainter({required this.prices, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (prices.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;

    final min = prices.reduce((a, b) => a < b ? a : b);
    final max = prices.reduce((a, b) => a > b ? a : b);
    final range = max - min == 0 ? 1.0 : max - min;
    const padding = 8.0;

    final points = <Offset>[];
    for (int i = 0; i < prices.length; i++) {
      final x = padding +
          (i / (prices.length - 1).clamp(1, prices.length)) *
              (size.width - padding * 2);
      final y = size.height -
          padding -
          ((prices[i] - min) / range) * (size.height - padding * 2);
      points.add(Offset(x, y));
    }

    final fillPath = Path()..moveTo(points.first.dx, size.height);
    for (final point in points) {
      fillPath.lineTo(point.dx, point.dy);
    }
    fillPath.lineTo(points.last.dx, size.height);
    fillPath.close();
    canvas.drawPath(fillPath, fillPaint);

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(linePath, paint);

    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(points.first, 4.5, dotPaint);
    canvas.drawCircle(points.last, 4.5, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
