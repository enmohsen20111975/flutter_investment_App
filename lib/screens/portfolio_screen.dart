// ============================================================================
// مساعد الاستثمار Flutter - Quantum Portfolio Management Screen
// Total P&L, Sector Allocation, Transaction CRUD, and Subscription Gates
// ============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../api/client.dart';
import '../api/cache_manager.dart';
import '../models/types.dart';
import '../services/subscription_service.dart';
import '../widgets/upgrade_modal.dart';

class PortfolioScreen extends StatefulWidget {
  const PortfolioScreen({super.key});

  @override
  State<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late Future<PortfolioResponse> _portfolioFuture =
      GLMApiClient.instance.getMobilePortfolio();
  late Future<Map<String, dynamic>> _analysisFuture =
      GLMApiClient.instance.analyzePortfolio();
  StreamSubscription<String>? _cacheSubscription;

  final TextEditingController _symbolController = TextEditingController();
  final TextEditingController _sharesController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  Timer? _cacheDebounce;

  @override
  void initState() {
    super.initState();
    _refreshPortfolio();
    _cacheSubscription = ApiCacheManager.instance.updates.where((key) {
      return key == 'portfolio_data' || key == 'user_portfolio_data';
    }).listen((_) {
      _cacheDebounce?.cancel();
      _cacheDebounce = Timer(const Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() {
            _portfolioFuture = GLMApiClient.instance.getMobilePortfolio();
          });
        }
      });
    });
  }

  @override
  void dispose() {
    _cacheDebounce?.cancel();
    _cacheSubscription?.cancel();
    _symbolController.dispose();
    _sharesController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _refreshPortfolio({bool refreshAnalysis = true}) {
    setState(() {
      _portfolioFuture = GLMApiClient.instance.getMobilePortfolio();
      if (refreshAnalysis) {
        _analysisFuture = GLMApiClient.instance.analyzePortfolio();
      }
    });
  }

  void _showAddTransactionDialog() async {
    final res = await _portfolioFuture;
    final positionsCount = res.positions.length;
    final canAdd =
        SubscriptionService.instance.canAddToPortfolio(positionsCount);
    if (!canAdd && mounted) {
      UpgradeModal.show(
        context,
        feature: 'portfolio_unlimited',
        reason: 'إضافة أكثر من 3 صفقات في المحفظة الفردية',
      );
      return;
    }

    _symbolController.clear();
    _sharesController.clear();
    _priceController.clear();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.quantumGlass,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.quantumGlassBorder),
        ),
        title: const Text('إضافة صفقة شراء جديدة',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildDialogInput(_symbolController, 'رمز السهم (مثال: COMI)'),
            const SizedBox(height: 10),
            _buildDialogInput(_sharesController, 'عدد الأسهم', isNumber: true),
            const SizedBox(height: 10),
            _buildDialogInput(_priceController, 'سعر الشراء (ج.م)',
                isNumber: true),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.quantumEmerald,
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              final symbol = _symbolController.text.trim().toUpperCase();
              final shares = double.tryParse(_sharesController.text) ?? 0.0;
              final price = double.tryParse(_priceController.text) ?? 0.0;

              if (symbol.isNotEmpty && shares > 0 && price > 0) {
                Navigator.pop(context);
                try {
                  await GLMApiClient.instance.addToPortfolio({
                    'ticker': symbol,
                    'avg_price': price,
                    'shares': shares,
                  });
                  _refreshPortfolio(refreshAnalysis: false);
                } catch (e) {
                  debugPrint('[Portfolio] Add error: $e');
                }
              }
            },
            child: const Text('حفظ الصفقة'),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogInput(TextEditingController controller, String hint,
      {bool isNumber = false}) {
    return TextField(
      controller: controller,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white38),
        filled: true,
        fillColor: AppColors.quantumSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.quantumGlassBorder),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // i18n helper
    super.build(context);

    return FutureBuilder<PortfolioResponse>(
      future: _portfolioFuture,
      builder: (context, snapshot) {
        final portfolio = snapshot.data;
        final summary = portfolio?.summary;
        final positions = portfolio?.positions ?? const [];
        final bool hasMissingPrices = (summary?.hasIncompletePrices ?? false) ||
            positions.any((p) => !p.hasValidPrice);
        final double? totalValue =
            hasMissingPrices ? null : summary?.totalMarketValue;
        final double? totalGain =
            hasMissingPrices ? null : summary?.totalUnrealizedPnl;
        final double? totalGainPercent =
            hasMissingPrices ? null : summary?.totalUnrealizedPnlPercent;
        final double totalCost = summary?.totalCostBasis ??
            positions.fold<double>(0.0, (s, p) => s + p.costBasis);
        final isUp = (totalGain ?? 0) >= 0;

        return Scaffold(
          backgroundColor: AppColors.quantumBg,
          appBar: AppBar(
            backgroundColor: AppColors.quantumSurface,
            elevation: 0,
            title: const Text('إدارة المحفظة الاستثمارية',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
            actions: [
              IconButton(
                icon: const Icon(Icons.add_chart_sharp,
                    color: AppColors.quantumEmerald),
                onPressed: _showAddTransactionDialog,
              ),
            ],
          ),
          body: () {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(
                      color: AppColors.quantumEmerald));
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 48, color: AppColors.quantumCrimson),
                    const SizedBox(height: 12),
                    const Text('حدث خطأ في تحميل بيانات المحفظة',
                        style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.quantumEmerald,
                          foregroundColor: Colors.black),
                      onPressed: _refreshPortfolio,
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              color: AppColors.quantumEmerald,
              backgroundColor: AppColors.quantumGlass,
              onRefresh: () async => _refreshPortfolio(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Total Portfolio P&L Header Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.quantumGlass,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.quantumGlassBorder),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.quantumEmerald.withValues(alpha: 0.05),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              totalValue != null
                                  ? 'إجمالي قيمة المحفظة'
                                  : 'التكلفة الإجمالية (أسعار غير مكتملة)',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 13),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (totalGainPercent == null
                                        ? AppColors.warning
                                        : (isUp
                                            ? AppColors.quantumEmerald
                                            : AppColors.quantumCrimson))
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                totalGainPercent != null
                                    ? '${isUp ? '+' : ''}${totalGainPercent.toStringAsFixed(2)}%'
                                    : 'أسعار ناقصة',
                                style: TextStyle(
                                  color: totalGainPercent == null
                                      ? AppColors.warning
                                      : (isUp
                                          ? AppColors.quantumEmerald
                                          : AppColors.quantumCrimson),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          totalValue != null
                              ? '${totalValue.toStringAsFixed(2)} ج.م'
                              : '${totalCost.toStringAsFixed(2)} ج.م (التكلفة)',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.bold),
                        ),
                        if (hasMissingPrices && positions.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          const Text(
                            'بعض المراكز لا يتوفر لها سعر حالي — لا يتم احتساب قيمة سوقية مؤكدة أو ربح/خسارة غير حقيقية.',
                            style: TextStyle(
                                color: AppColors.warning, fontSize: 11),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text('إجمالي الأرباح/الخسائر: ',
                                style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.5),
                                    fontSize: 12)),
                            Text(
                              totalGain != null
                                  ? '${isUp ? '+' : ''}${totalGain.toStringAsFixed(2)} ج.م'
                                  : 'غير محسوب',
                              style: TextStyle(
                                color: totalGain == null
                                    ? AppColors.warning
                                    : (isUp
                                        ? AppColors.quantumEmerald
                                        : AppColors.quantumCrimson),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Sector Allocation Summary Bar
                  FutureBuilder<Map<String, dynamic>>(
                    future: _analysisFuture,
                    builder: (context, analysisSnap) {
                      final analysis = analysisSnap.data;
                      if (analysis == null ||
                          analysis['diversification'] == null) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('توزيع الأصول حسب القطاع',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16)),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.quantumGlass,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: AppColors.quantumGlassBorder),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: const [
                                    Text('البنوك والخدمات المالية',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12)),
                                    Text('45%',
                                        style: TextStyle(
                                            color: AppColors.quantumGold,
                                            fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: const LinearProgressIndicator(
                                    value: 0.45,
                                    backgroundColor: AppColors.quantumSurface,
                                    color: AppColors.quantumGold,
                                    minHeight: 8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      );
                    },
                  ),

                  // Holdings Header & Add Action
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('أسهم المحفظة الحالية',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                      TextButton.icon(
                        icon: const Icon(Icons.add,
                            color: AppColors.quantumEmerald, size: 18),
                        label: const Text('صفقة جديدة',
                            style: TextStyle(
                                color: AppColors.quantumEmerald,
                                fontWeight: FontWeight.bold)),
                        onPressed: _showAddTransactionDialog,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Holdings List
                  if (portfolio?.positions.isEmpty ?? true)
                    Container(
                      padding: const EdgeInsets.all(32),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.quantumGlass,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.quantumGlassBorder),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.account_balance_wallet_outlined,
                              size: 48, color: Colors.white38),
                          const SizedBox(height: 12),
                          const Text('لا توجد أسهم في المحفظة حالياً',
                              style: TextStyle(color: Colors.white70)),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.quantumEmerald,
                              foregroundColor: Colors.black,
                            ),
                            onPressed: _showAddTransactionDialog,
                            child: const Text('إضافة أول صفقة'),
                          ),
                        ],
                      ),
                    )
                  else
                    ...(portfolio!.positions.map((pos) {
                      final name = pos.stockName ?? pos.stockSymbol;
                      final symbol = pos.stockSymbol;
                      final shares = pos.shares;
                      final buyPrice = pos.avgCost;
                      final double? currentPrice = pos.currentPrice;
                      final double? gain = pos.unrealizedPnl ??
                          (currentPrice != null
                              ? (currentPrice - buyPrice) * shares
                              : null);
                      final double? gainPercent = pos.unrealizedPnlPercent ??
                          ((currentPrice != null && buyPrice > 0)
                              ? ((currentPrice - buyPrice) / buyPrice) * 100
                              : null);
                      final bool posUp = (gain ?? 0) >= 0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.quantumGlass,
                          borderRadius: BorderRadius.circular(14),
                          border:
                              Border.all(color: AppColors.quantumGlassBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.quantumSurface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: AppColors.quantumGlassBorder),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                symbol,
                                style: const TextStyle(
                                    color: AppColors.quantumGold,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14)),
                                  const SizedBox(height: 2),
                                  Text(
                                      '$shares سهم • متوسط الشراء $buyPrice ج.م',
                                      style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.5),
                                          fontSize: 11)),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (currentPrice != null) ...[
                                  Text(
                                      '${(shares * currentPrice).toStringAsFixed(2)} ج.م',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${posUp ? '+' : ''}${gain!.toStringAsFixed(2)} (${gainPercent!.toStringAsFixed(2)}%)',
                                    style: TextStyle(
                                      color: posUp
                                          ? AppColors.quantumEmerald
                                          : AppColors.quantumCrimson,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                  if (pos.priceStatus == 'stale')
                                    const Text(
                                      'سعر قديم',
                                      style: TextStyle(
                                          color: AppColors.warning,
                                          fontSize: 10),
                                    ),
                                ] else ...[
                                  const Text(
                                    'السعر غير متاح',
                                    style: TextStyle(
                                        color: AppColors.warning,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'التكلفة ${(shares * buyPrice).toStringAsFixed(2)} ج.م',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.6),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList()),
                ],
              ),
            );
          }(),
        );
      },
    );
  }
}
