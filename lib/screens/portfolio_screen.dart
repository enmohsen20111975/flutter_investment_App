// ============================================================================
// مساعد الاستثمار Flutter - Quantum Portfolio Management Screen
// Total P&L, Sector Allocation, Transaction CRUD, and Subscription Gates
// ============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../theme/colors.dart';
import '../theme/app_palette.dart';
import '../api/client.dart';
import '../api/cache_manager.dart';
import '../models/types.dart';
import '../services/subscription_service.dart';
import '../widgets/upgrade_modal.dart';
import '../core/price_level_utils.dart';
import '../widgets/stock_logo.dart';
import 'stock_history_screen.dart';

class PortfolioScreen extends StatefulWidget {
  const PortfolioScreen({super.key});

  @override
  State<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late Future<PortfolioResponse> _portfolioFuture;
  StreamSubscription<String>? _cacheSubscription;

  final TextEditingController _symbolController = TextEditingController();
  final TextEditingController _sharesController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _stopLossController = TextEditingController();
  final TextEditingController _targetPriceController = TextEditingController();
  Timer? _cacheDebounce;

  @override
  void initState() {
    super.initState();
    _portfolioFuture = GLMApiClient.instance.getMobilePortfolio();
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
    _stopLossController.dispose();
    _targetPriceController.dispose();
    super.dispose();
  }

  void _refreshPortfolio({bool refreshAnalysis = true}) {
    setState(() {
      _portfolioFuture = GLMApiClient.instance.getMobilePortfolio();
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
    _stopLossController.clear();
    _targetPriceController.clear();

    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: context.palette.surfaceMuted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: context.palette.border),
            ),
            title: Text('إضافة صفقة شراء جديدة',
                style: TextStyle(color: context.palette.text)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDialogInput(_symbolController, 'رمز السهم (مثال: COMI)'),
                  SizedBox(height: 10),
                  _buildDialogInput(_sharesController, 'عدد الأسهم',
                      isNumber: true),
                  SizedBox(height: 10),
                  _buildDialogInput(_priceController, 'سعر الشراء (ج.م)',
                      isNumber: true),
                  SizedBox(height: 10),
                  _buildDialogInput(_stopLossController, 'سعر وقف الخسارة (اختياري)',
                      isNumber: true),
                  SizedBox(height: 10),
                  _buildDialogInput(_targetPriceController, 'السعر المستهدف (اختياري)',
                      isNumber: true),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    isSubmitting ? null : () => Navigator.pop(dialogContext),
                child: Text('إلغاء',
                    style: TextStyle(
                        color: context.palette.text.withValues(alpha: 0.5))),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.quantumEmerald,
                  foregroundColor: Colors.black,
                ),
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final symbol =
                            _symbolController.text.trim().toUpperCase();
                        final shares =
                            double.tryParse(_sharesController.text) ?? 0.0;
                        final price =
                            double.tryParse(_priceController.text) ?? 0.0;
                        final stopLoss =
                            double.tryParse(_stopLossController.text);
                        final targetPrice =
                            double.tryParse(_targetPriceController.text);

                        if (symbol.isEmpty || shares <= 0 || price <= 0) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: context.palette.surface,
                                content: Text(
                                    'يرجى إدخال رمز السهم وعدد الأسهم وسعر الشراء',
                                    style: TextStyle(color: context.palette.text)),
                              ),
                            );
                          }
                          return;
                        }

                        // Validate stop-loss < buy price for BUY orders
                        if (stopLoss != null && stopLoss > 0 && stopLoss >= price) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: context.palette.surface,
                                content: Text(
                                    'سعر وقف الخسارة يجب أن يكون أقل من سعر الشراء',
                                    style: TextStyle(color: AppColors.quantumCrimson)),
                              ),
                            );
                          }
                          return;
                        }

                        // Validate target price > buy price for BUY orders
                        if (targetPrice != null && targetPrice > 0 && targetPrice <= price) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: context.palette.surface,
                                content: Text(
                                    'السعر المستهدف يجب أن يكون أكبر من سعر الشراء',
                                    style: TextStyle(color: AppColors.quantumCrimson)),
                              ),
                            );
                          }
                          return;
                        }

                        setDialogState(() => isSubmitting = true);
                        try {
                          final payload = {
                            'ticker': symbol,
                            'avg_price': price,
                            'shares': shares,
                          };
                          if (stopLoss != null && stopLoss > 0) {
                            payload['stop_loss'] = stopLoss;
                          }
                          if (targetPrice != null && targetPrice > 0) {
                            payload['target_price'] = targetPrice;
                          }
                          await GLMApiClient.instance.addToPortfolio(payload);
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          _refreshPortfolio(refreshAnalysis: false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: context.palette.surface,
                                content: Text(
                                    'تمت إضافة صفقة $symbol بنجاح',
                                    style:
                                        TextStyle(color: context.palette.text)),
                              ),
                            );
                          }
                        } catch (e) {
                          debugPrint('[Portfolio] Add error: $e');
                          if (dialogContext.mounted) {
                            setDialogState(() => isSubmitting = false);
                          }
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: context.palette.surface,
                                content: Text(
                                    'فشل حفظ الصفقة: $e',
                                    style: TextStyle(
                                        color: AppColors.quantumCrimson)),
                              ),
                            );
                          }
                        }
                      },
                child: isSubmitting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.black),
                      )
                    : Text('حفظ الصفقة'),
              ),
            ],
          );
        },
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
      style: TextStyle(color: context.palette.text),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: context.palette.textMuted),
        filled: true,
        fillColor: context.palette.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: context.palette.border),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteLots(
      AggregatedPortfolioPosition pos) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.palette.surfaceMuted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.palette.border),
        ),
        title: Text(
          pos.lotCount > 1
              ? 'حذف جميع صفقات ${pos.stockSymbol}'
              : 'حذف صفقة ${pos.stockSymbol}',
          style: TextStyle(color: context.palette.text, fontSize: 16),
        ),
        content: Text(
          pos.lotCount > 1
              ? 'سيتم حذف ${pos.lotCount} صفقات لهذا السهم من المحفظة. هل أنت متأكد؟'
              : 'هل تريد حذف هذه الصفقة من المحفظة؟',
          style: TextStyle(color: context.palette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('إلغاء',
                style: TextStyle(
                    color: context.palette.text.withValues(alpha: 0.6))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.quantumCrimson,
              foregroundColor: context.palette.text,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      for (final lot in pos.lots) {
        if (lot.id.isNotEmpty) {
          await GLMApiClient.instance.removeMobilePortfolio(lot.id);
        }
      }
      _refreshPortfolio();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: context.palette.surface,
            content: Text('تم حذف ${pos.stockSymbol} من المحفظة',
                style: TextStyle(color: context.palette.text)),
          ),
        );
      }
    } catch (e) {
      debugPrint('[Portfolio] Delete error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: context.palette.surface,
            content: Text('فشل الحذف: $e',
                style: TextStyle(color: AppColors.quantumCrimson)),
          ),
        );
      }
    }
  }

  /// Computes real sector allocation from the portfolio positions.
  /// Groups by [PortfolioPosition.sector] (fallback 'أخرى'), weighted by
  /// market value (fallback cost basis), and returns descending percentages.
  List<MapEntry<String, double>> _computeSectorAllocation(
      List<PortfolioPosition> positions) {
    final Map<String, double> weights = {};
    double total = 0;
    for (final p in positions) {
      final sector = (p.sector ?? '').trim().isNotEmpty
          ? p.sector!.trim()
          : 'أخرى';
      final weight = (p.marketValue != null && p.marketValue! > 0)
          ? p.marketValue!
          : (p.costBasis > 0 ? p.costBasis : 0);
      if (weight <= 0) continue;
      weights[sector] = (weights[sector] ?? 0) + weight;
      total += weight;
    }
    if (total <= 0) return const [];
    final entries = weights.entries
        .map((e) => MapEntry(e.key, (e.value / total) * 100))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries;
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
        final aggregated = aggregateBySymbol(positions);
        final sectorAllocation = _computeSectorAllocation(positions);

        return Scaffold(
          backgroundColor: context.palette.background,
          appBar: AppBar(
            backgroundColor: context.palette.surface,
            elevation: 0,
            title: Text('إدارة المحفظة الاستثمارية',
                style: TextStyle(
                    color: context.palette.text, fontWeight: FontWeight.bold)),
            actions: [
              IconButton(
                icon: Icon(Icons.add_chart_sharp,
                    color: AppColors.quantumEmerald),
                onPressed: _showAddTransactionDialog,
              ),
            ],
          ),
          body: () {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(
                  child: CircularProgressIndicator(
                      color: AppColors.quantumEmerald));
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline,
                        size: 48, color: AppColors.quantumCrimson),
                    SizedBox(height: 12),
                    Text('حدث خطأ في تحميل بيانات المحفظة',
                        style: TextStyle(color: context.palette.textSecondary)),
                    SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.quantumEmerald,
                          foregroundColor: Colors.black),
                      onPressed: _refreshPortfolio,
                      child: Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              color: AppColors.quantumEmerald,
              backgroundColor: context.palette.surfaceMuted,
              onRefresh: () async => _refreshPortfolio(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Total Portfolio P&L Header Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: context.palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: context.palette.border),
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
                              style: TextStyle(
                                  color: context.palette.textSecondary, fontSize: 13),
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
                        SizedBox(height: 8),
                        Text(
                          totalValue != null
                              ? '${totalValue.toStringAsFixed(2)} ج.م'
                              : '${totalCost.toStringAsFixed(2)} ج.م (التكلفة)',
                          style: TextStyle(
                              color: context.palette.text,
                              fontSize: 26,
                              fontWeight: FontWeight.bold),
                        ),
                        if (hasMissingPrices && positions.isNotEmpty) ...[
                          SizedBox(height: 6),
                          Text(
                            'بعض المراكز لا يتوفر لها سعر حالي — لا يتم احتساب قيمة سوقية مؤكدة أو ربح/خسارة غير حقيقية.',
                            style: TextStyle(
                                color: AppColors.warning, fontSize: 11),
                          ),
                        ],
                        SizedBox(height: 12),
                        Row(
                          children: [
                            Text('إجمالي الأرباح/الخسائر: ',
                                style: TextStyle(
                                    color: context.palette.text.withValues(alpha: 0.5),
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
                        SizedBox(height: 10),
                        _buildPnLBreakdown(positions),
                      ],
                    ),
                  ),

                  SizedBox(height: 20),

                  // Portfolio Donut Chart — real distribution by sector
                  _buildPortfolioDonut(sectorAllocation),
                  // Holdings Header & Add Action
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('أسهم المحفظة الحالية',
                          style: TextStyle(
                              color: context.palette.text,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                      TextButton.icon(
                        icon: Icon(Icons.add,
                            color: AppColors.quantumEmerald, size: 18),
                        label: Text('صفقة جديدة',
                            style: TextStyle(
                                color: AppColors.quantumEmerald,
                                fontWeight: FontWeight.bold)),
                        onPressed: _showAddTransactionDialog,
                      ),
                    ],
                  ),
                  SizedBox(height: 10),

                  // Holdings List
                  if (aggregated.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(32),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: context.palette.surfaceMuted,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: context.palette.border),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.account_balance_wallet_outlined,
                              size: 48, color: context.palette.textMuted),
                          SizedBox(height: 12),
                          Text('لا توجد أسهم في المحفظة حالياً',
                              style: TextStyle(color: context.palette.textSecondary)),
                          SizedBox(height: 12),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.quantumEmerald,
                              foregroundColor: Colors.black,
                            ),
                            onPressed: _showAddTransactionDialog,
                            child: Text('إضافة أول صفقة'),
                          ),
                        ],
                      ),
                    )
                  else
                    ...(aggregated.map((pos) {
                      final name = pos.stockName ?? pos.stockSymbol;
                      final symbol = pos.stockSymbol;
                      final shares = pos.totalShares;
                      final buyPrice = pos.weightedAvgCost;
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
                        decoration: BoxDecoration(
                          color: context.palette.surfaceMuted,
                          borderRadius: BorderRadius.circular(14),
                          border:
                              Border.all(color: context.palette.border),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  StockHistoryScreen(ticker: symbol),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    StockLogoWidget(
                                      ticker: symbol,
                                      sector: pos.sector,
                                      size: 44,
                                      borderRadius: 10,
                                    ),
                                    SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(name,
                                                    style: TextStyle(
                                                        color: context.palette.text,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14),
                                                    overflow:
                                                        TextOverflow.ellipsis),
                                              ),
                                              if (pos.lotCount > 1) ...[
                                                SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: AppColors
                                                        .quantumEmerald
                                                        .withValues(alpha: 0.2),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                  child: Text(
                                                    '${pos.lotCount} صفقات',
                                                    style: TextStyle(
                                                        color: AppColors
                                                            .quantumEmerald,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 10),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                              '$shares سهم • متوسط الشراء ${buyPrice.toStringAsFixed(2)} ج.م',
                                              style: TextStyle(
                                                  color: context.palette.text
                                                      .withValues(alpha: 0.5),
                                                  fontSize: 11)),
                                          if (pos.stopLoss != null &&
                                              pos.stopLoss! > 0) ...[
                                            SizedBox(height: 4),
                                            Builder(builder: (_) {
                                              final sl = resolveStopLossPrice(
                                                rawStopLoss: pos.stopLoss,
                                                referencePrice: buyPrice,
                                              );
                                              final breached = currentPrice !=
                                                      null &&
                                                  currentPrice > 0 &&
                                                  currentPrice <= pos.stopLoss!;
                                              final color = breached
                                                  ? AppColors.quantumCrimson
                                                  : AppColors.warning;
                                              final slText = sl != null
                                                  ? formatStopLoss(
                                                          stopLoss: sl,
                                                          referencePrice:
                                                              buyPrice) ??
                                                      '${sl.toStringAsFixed(2)} ج.م'
                                                  : '${pos.stopLoss!.toStringAsFixed(2)} ج.م';
                                              return Container(
                                                padding: const EdgeInsets
                                                    .symmetric(
                                                    horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: color.withValues(
                                                      alpha: 0.15),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                      color: color.withValues(
                                                          alpha: 0.4)),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                        breached
                                                            ? Icons
                                                                .warning_amber_rounded
                                                            : Icons
                                                                .shield_outlined,
                                                        size: 11,
                                                        color: color),
                                                    SizedBox(width: 3),
                                                    Text(
                                                      'وقف الخسارة: $slText',
                                                      style: TextStyle(
                                                          color: color,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 10),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            }),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        if (currentPrice != null) ...[
                                          Text(
                                              '${((pos.marketValue ?? (shares * currentPrice))).toStringAsFixed(2)} ج.م',
                                              style: TextStyle(
                                                  color: context.palette.text,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14)),
                                          SizedBox(height: 2),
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
                                            Text(
                                              'سعر قديم',
                                              style: TextStyle(
                                                  color: AppColors.warning,
                                                  fontSize: 10),
                                            ),
                                        ] else ...[
                                          Text(
                                            'السعر غير متاح',
                                            style: TextStyle(
                                                color: AppColors.warning,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'التكلفة ${pos.totalCost.toStringAsFixed(2)} ج.م',
                                            style: TextStyle(
                                              color: context.palette.text
                                                  .withValues(alpha: 0.6),
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    IconButton(
                                      icon: Icon(Icons.delete_outline,
                                          color: AppColors.quantumCrimson,
                                          size: 20),
                                      onPressed: () =>
                                          _confirmDeleteLots(pos),
                                    ),
                                  ],
                                ),
                                if (pos.lotCount > 1) ...[
                                  SizedBox(height: 10),
                                  Divider(
                                      color: context.palette.border,
                                      height: 1),
                                  SizedBox(height: 8),
                                  ...pos.lots.map((lot) => Padding(
                                        padding: const EdgeInsets.only(
                                            bottom: 4),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${lot.shares} سهم @ ${lot.avgCost.toStringAsFixed(2)} ج.م',
                                                style: TextStyle(
                                                    color: context.palette.text
                                                        .withValues(alpha: 0.6),
                                                    fontSize: 11),
                                              ),
                                            ),
                                            IconButton(
                                              icon: Icon(
                                                  Icons.close,
                                                  color: AppColors
                                                      .quantumCrimson,
                                                  size: 16),
                                              onPressed: () =>
                                                  _confirmDeleteLots(
                                                AggregatedPortfolioPosition(
                                                  stockSymbol: lot.stockSymbol,
                                                  stockName: lot.stockName,
                                                  sector: lot.sector,
                                                  totalShares: lot.shares,
                                                  totalCost: lot.costBasis,
                                                  weightedAvgCost:
                                                      lot.avgCost,
                                                  lots: [lot],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )),
                                ],
                              ],
                            ),
                          ),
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

  // ── Profit/Loss mini breakdown bar in the header card ──
  Widget _buildPnLBreakdown(List<PortfolioPosition> positions) {
    double profitValue = 0;
    double lossValue = 0;
    for (final p in positions) {
      final mv = (p.marketValue != null && p.marketValue! > 0)
          ? p.marketValue!
          : p.costBasis;
      if (mv <= 0) continue;
      if ((p.unrealizedPnl ?? 0) >= 0) {
        profitValue += mv;
      } else {
        lossValue += mv;
      }
    }
    final total = profitValue + lossValue;
    if (total <= 0) return SizedBox.shrink();
    final greenPct = profitValue / total;
    final greenFlex = (greenPct * 100).round().clamp(1, 99);
    final redFlex = 100 - greenFlex;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'توزيع الأداء: ${(greenPct * 100).toStringAsFixed(0)}% مراكز رابحة',
          style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
        ),
        SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              flex: greenFlex,
              child: Container(
                height: 8,
                color: AppColors.quantumEmerald,
              ),
            ),
            Expanded(
              flex: redFlex,
              child: Container(
                height: 8,
                color: AppColors.quantumCrimson,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Portfolio Donut Chart — real distribution by sector (fl_chart PieChart) ──
  Widget _buildPortfolioDonut(List<MapEntry<String, double>> entries) {
    if (entries.isEmpty) return SizedBox.shrink();
    final total = entries.fold<double>(0, (s, e) => s + e.value);
    if (total <= 0) return SizedBox.shrink();

    final colors = [
      AppColors.primary,
      AppColors.secondary,
      AppColors.accent,
      AppColors.info,
      AppColors.warning,
      AppColors.danger,
      AppColors.success,
      AppColors.primaryLight,
      AppColors.secondaryLight,
      AppColors.accentLight,
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('توزيع المحفظة حسب القطاع',
              style: TextStyle(
                  color: context.palette.text,
                  fontWeight: FontWeight.bold,
                  fontSize: 16)),
          SizedBox(height: 14),
          SizedBox(
            height: 210,
            child: Row(
              children: [
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: PieChart(
                      PieChartData(
                        pieTouchData: PieTouchData(enabled: true),
                        centerSpaceRadius: 42,
                        sectionsSpace: 3,
                        borderData: FlBorderData(show: false),
                        sections: List.generate(entries.length, (i) {
                          final e = entries[i];
                          final pct = total > 0 ? (e.value / total * 100) : 0;
                          return PieChartSectionData(
                            value: e.value,
                            color: colors[i % colors.length],
                            title: '${pct.toStringAsFixed(0)}%',
                            radius: 76,
                            titleStyle: TextStyle(
                                color: context.palette.text,
                                fontWeight: FontWeight.bold,
                                fontSize: 10),
                            titlePositionPercentageOffset: 0.6,
                          );
                        }),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(entries.length, (i) {
                      final e = entries[i];
                      final pct = total > 0 ? (e.value / total * 100) : 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                color: colors[i % colors.length],
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                e.key,
                                style: TextStyle(
                                    color: context.palette.text,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${pct.toStringAsFixed(0)}%',
                              style:
                                  TextStyle(color: context.palette.textSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
