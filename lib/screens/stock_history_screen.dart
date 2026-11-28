// ============================================================================
// مساعد الاستثمار Flutter - Stock Details & TradingView Live Chart Screen
// Quantum Luxury Dark Theme with Live Chart, Orderbook, Disclosures,
// Deep Fundamentals, Flow Scores, Maestro Personas & Marketing Share System
// ============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../theme/app_palette.dart';
import '../api/client.dart';
import '../api/cache_manager.dart';
import '../api/local_database.dart';
import '../models/types.dart';
import '../models/radar_models.dart';
import '../widgets/tradingview_chart.dart';
import '../widgets/tradingview_advanced_chart.dart';
import '../widgets/stock_logo.dart';
import '../widgets/upgrade_modal.dart';
import '../services/subscription_service.dart';
import '../core/official_links.dart';
import '../core/price_level_utils.dart';
import '../core/news_utils.dart';

class StockHistoryScreen extends StatefulWidget {
  final String ticker;
  const StockHistoryScreen({super.key, required this.ticker});

  @override
  State<StockHistoryScreen> createState() => _StockHistoryScreenState();
}

class _StockHistoryScreenState extends State<StockHistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Future<Map<String, dynamic>> _detailsFuture = _loadStockDetailsData();
  bool _isInWatchlist = false;
  bool _useAdvancedTradingView = true;

  Map<String, dynamic>? _stockQuote;
  OrderBook? _orderBook;
  List<CompanyDisclosure> _disclosures = [];
  Map<String, dynamic>? _fundamentals;
  Map<String, dynamic>? _recommendation;
  Map<String, dynamic>? _comprehensive;
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _flow;
  Map<String, dynamic>? _explosive;
  List<Map<String, dynamic>> _candles = [];
  List<Map<String, dynamic>> _volumes = [];
  Future<dynamic>? _newsFuture;
  StreamSubscription<String>? _cacheSubscription;
  Timer? _cacheDebounce;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
    _tabController.addListener(_onTabChanged);
    _refreshDetails();
    _cacheSubscription = ApiCacheManager.instance.updates.where((key) {
      return key == 'stock_news_${widget.ticker}' ||
          key.startsWith('stock_detail_${widget.ticker}') ||
          key.startsWith('stock_orderbook_${widget.ticker}') ||
          key.startsWith('stock_disclosures_${widget.ticker}') ||
          key.startsWith('stock_fundamentals_${widget.ticker}') ||
          key.startsWith('stock_recommendation_${widget.ticker}') ||
          key.startsWith('stock_comprehensive_${widget.ticker}') ||
          key.startsWith('stock_profile_${widget.ticker}') ||
          key.startsWith('stock_flow_${widget.ticker}');
    }).listen((key) {
      if (mounted) {
        if (key == 'stock_news_${widget.ticker}' && _newsFuture != null) {
          setState(() {
            _newsFuture = GLMApiClient.instance.getStockNews(widget.ticker);
          });
        } else {
          _cacheDebounce?.cancel();
          _cacheDebounce = Timer(const Duration(milliseconds: 500), () {
            if (mounted) _refreshDetails();
          });
        }
      }
    });
  }

  void _onTabChanged() {
    if (_tabController.index == 5 && _newsFuture == null && mounted) {
      setState(() {
        _newsFuture = GLMApiClient.instance.getStockNews(widget.ticker);
      });
    }
  }

  @override
  void dispose() {
    _cacheDebounce?.cancel();
    _cacheSubscription?.cancel();
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _refreshDetails() {
    setState(() {
      _detailsFuture = _loadStockDetailsData();
    });
  }

  Future<Map<String, dynamic>> _loadStockDetailsData() async {
    try {
      final results = await Future.wait([
        GLMApiClient.instance
            .getStockDetail(widget.ticker)
            .catchError((_) => <String, dynamic>{}),
        GLMApiClient.instance.getStockOrderBook(widget.ticker).catchError(
            (_) => OrderBook(symbol: widget.ticker, bids: [], asks: [])),
        GLMApiClient.instance
            .getCompanyDisclosures(widget.ticker)
            .catchError((_) => <CompanyDisclosure>[]),
        GLMApiClient.instance
            .getStockFundamentals(widget.ticker)
            .catchError((_) => <String, dynamic>{}),
        GLMApiClient.instance
            .getStockRecommendation(widget.ticker)
            .catchError((_) => <String, dynamic>{}),
        GLMApiClient.instance
            .getStockHistory(widget.ticker, days: 90)
            .catchError((_) => StockHistoryResponse(data: [], summary: null)),
        GLMApiClient.instance
            .getStockComprehensive(widget.ticker)
            .catchError((_) => <String, dynamic>{}),
        GLMApiClient.instance
            .getStockProfile(widget.ticker)
            .catchError((_) => <String, dynamic>{}),
        GLMApiClient.instance
            .getStockFlow(widget.ticker)
            .catchError((_) => <String, dynamic>{}),
        GLMApiClient.instance
            .getStockExplosive(widget.ticker)
            .catchError((_) => <String, dynamic>{}),
      ]).timeout(const Duration(seconds: 25));

      final quote = results[0] is Map
          ? results[0] as Map<String, dynamic>
          : <String, dynamic>{};
      final orderbook = results[1] as OrderBook;
      final disclosures = results[2] is List
          ? results[2] as List<CompanyDisclosure>
          : <CompanyDisclosure>[];
      final fundamentals = results[3] is Map
          ? results[3] as Map<String, dynamic>
          : <String, dynamic>{};
      final rec = results[4] is Map
          ? results[4] as Map<String, dynamic>
          : <String, dynamic>{};
      final historyRes = results[5] as StockHistoryResponse;
      final comprehensive = results[6] is Map
          ? results[6] as Map<String, dynamic>
          : <String, dynamic>{};
      final profile = results[7] is Map
          ? results[7] as Map<String, dynamic>
          : <String, dynamic>{};
      final flow = results[8] is Map
          ? results[8] as Map<String, dynamic>
          : <String, dynamic>{};
      final explosive = results[9] is Map
          ? results[9] as Map<String, dynamic>
          : <String, dynamic>{};

      final candles = <Map<String, dynamic>>[];
      final volumes = <Map<String, dynamic>>[];
      for (final item in historyRes.data) {
        if (item.date.isNotEmpty && item.close != null) {
          final d = item.date.split('T').first;
          candles.add({
            'time': d,
            'open': item.open ?? item.close,
            'high': item.high ?? item.close,
            'low': item.low ?? item.close,
            'close': item.close,
          });
          if (item.volume != null && item.volume! > 0) {
            volumes.add({
              'time': d,
              'value': item.volume,
              'color': (item.close ?? 0) >= (item.open ?? item.close ?? 0)
                  ? 'rgba(38, 166, 154, 0.5)'
                  : 'rgba(239, 83, 80, 0.5)',
            });
          }
        }
      }

      // If online history was empty, try local DB cache
      if (candles.isEmpty) {
        try {
          final localHistory =
              await LocalDatabase.instance.getStockHistory(widget.ticker);
          for (final row in localHistory) {
            final d = (row['date'] ?? row['time'] ?? '').toString().split('T').first;
            final c = (row['close'] as num?)?.toDouble();
            if (d.isNotEmpty && c != null) {
              final o = (row['open'] as num?)?.toDouble() ?? c;
              candles.add({
                'time': d,
                'open': o,
                'high': (row['high'] as num?)?.toDouble() ?? c,
                'low': (row['low'] as num?)?.toDouble() ?? c,
                'close': c,
              });
              final v = (row['volume'] as num?)?.toInt();
              if (v != null && v > 0) {
                volumes.add({
                  'time': d,
                  'value': v,
                  'color': c >= o
                      ? 'rgba(38, 166, 154, 0.5)'
                      : 'rgba(239, 83, 80, 0.5)',
                });
              }
            }
          }
        } catch (_) {}
      } else {
        // Cache to local database in background safely
        LocalDatabase.instance.insertStockHistory(widget.ticker, candles).catchError((e) {
          debugPrint('[StockHistoryScreen] cache error: $e');
        });
      }

      _stockQuote = quote;
      _orderBook = orderbook;
      _disclosures = disclosures;
      _fundamentals = fundamentals;
      _recommendation = rec;
      _comprehensive = comprehensive;
      _profile = profile;
      _flow = flow;
      _explosive = explosive;
      _candles = candles;
      _volumes = volumes;

      return {
        'quote': quote,
        'orderbook': orderbook,
        'disclosures': disclosures,
        'fundamentals': fundamentals,
        'recommendation': rec,
        'comprehensive': comprehensive,
        'profile': profile,
        'flow': flow,
        'explosive': explosive,
        'candles': candles,
        'volumes': volumes,
      };
    } catch (e) {
      debugPrint('[StockDetail] Error loading details: $e');
      return {};
    }
  }

  Future<void> _toggleWatchlist() async {
    final canAdd = SubscriptionService.instance.canAddToWatchlist(1);
    if (!canAdd) {
      UpgradeModal.show(context,
          feature: 'watchlist_unlimited',
          reason: 'إضافة أكثر من 3 أسهم لمتابعة المحفظة');
      return;
    }
    setState(() => _isInWatchlist = !_isInWatchlist);
    try {
      if (_isInWatchlist) {
        await GLMApiClient.instance.addToWatchlist({'symbol': widget.ticker});
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تمت إضافة ${widget.ticker} لقائمة المتابعة'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[Watchlist] Toggle failed: $e');
    }
  }

  void _openShareModal() {
    final numPrice = (_stockQuote?['current_price'] ??
        _stockQuote?['last_price'] ??
        _stockQuote?['price'] ??
        _comprehensive?['price']?['current_price'] ??
        (_candles.isNotEmpty ? _candles.last['close'] : 0.0)) as num;
    final double priceVal = numPrice.toDouble();

    final change = _stockQuote?['change_percent'] ??
        _stockQuote?['change_pct'] ??
        _stockQuote?['price_change'] ??
        _stockQuote?['change'] ??
        _comprehensive?['price']?['change_percent'];
    final double? changeVal = change is num
        ? change.toDouble()
        : (change != null ? double.tryParse(change.toString()) : null);

    final name = _stockQuote?['name_ar'] ??
        _stockQuote?['name'] ??
        _comprehensive?['basic']?['name_ar'] ??
        _comprehensive?['basic']?['name'] ??
        widget.ticker;

    final sector = _stockQuote?['sector'] ??
        _comprehensive?['basic']?['sector'] ??
        '';

    final rec = _recommendation?['action'] ??
        _recommendation?['recommendation'] ??
        _comprehensive?['maestro']?['action'] ??
        _comprehensive?['professional']?['signal'];

    final conf = _recommendation?['confidence'] ??
        _comprehensive?['maestro']?['overall_score'] ??
        _comprehensive?['professional']?['score'];

    final buyPrice = (_comprehensive?['technical']?['support'] as num?)?.toDouble() ??
        (_comprehensive?['hunter']?['entry'] as num?)?.toDouble();

    final targetPrice = (_recommendation?['target_price'] as num?)?.toDouble() ??
        (_comprehensive?['hunter']?['target'] as num?)?.toDouble() ??
        (_flow?['target'] != null
            ? priceVal * (1 + ((_flow!['target'] as num).toDouble() / 100))
            : null);

    // Absolute stop-loss sources (already price values)
    final rawAbsoluteStopLoss =
        _recommendation?['stop_loss'] ?? _comprehensive?['hunter']?['stop_loss'];
    // _flow['stop_loss'] is a percentage distance (e.g. 5 => 5% below entry)
    final rawFlowStopLossPct = _flow?['stop_loss'];

    final double? stopLoss = rawAbsoluteStopLoss != null
        ? resolveStopLossPrice(
            rawStopLoss: rawAbsoluteStopLoss,
            referencePrice: priceVal > 0 ? priceVal : null,
            action: rec?.toString(),
          )
        : (rawFlowStopLossPct != null && priceVal > 0
            ? resolveStopLossPrice(
                rawStopLoss: rawFlowStopLossPct,
                referencePrice: priceVal,
                action: rec?.toString(),
                isPercent: true,
              )
            : null);

    final fairValue = (_stockQuote?['fair_value'] as num?)?.toDouble();

    final pe = (_fundamentals?['pe_ratio'] as num?)?.toDouble() ??
        (_comprehensive?['keyMetrics']?['pe_ratio'] as num?)?.toDouble() ??
        (_profile?['valuation']?['pe_ratio'] as num?)?.toDouble();

    final pb = (_fundamentals?['pb_ratio'] as num?)?.toDouble() ??
        (_comprehensive?['keyMetrics']?['pb_ratio'] as num?)?.toDouble() ??
        (_profile?['valuation']?['pb_ratio'] as num?)?.toDouble();

    final roe = (_fundamentals?['roe'] as num?)?.toDouble() ??
        (_comprehensive?['keyMetrics']?['roe'] as num?)?.toDouble() ??
        (_profile?['profitability']?['roe'] as num?)?.toDouble();

    final divYield = (_fundamentals?['dividend_yield'] as num?)?.toDouble() ??
        (_comprehensive?['keyMetrics']?['dividend_yield'] as num?)?.toDouble() ??
        (_profile?['dividends']?['dividend_yield'] as num?)?.toDouble();

    OfficialLinks.showShareModal(
      context,
      ticker: widget.ticker,
      name: name.toString(),
      price: priceVal,
      changePercent: changeVal,
      recommendation: rec?.toString(),
      confidence: conf is num ? conf : null,
      buyPrice: buyPrice,
      targetPrice: targetPrice,
      stopLoss: stopLoss,
      fairValue: fairValue,
      pe: pe,
      pb: pb,
      roe: roe,
      dividendYield: divYield,
      sector: sector.toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _detailsFuture,
      builder: (context, snapshot) {
        final name = _stockQuote?['name_ar'] ??
            _stockQuote?['name'] ??
            _comprehensive?['basic']?['name_ar'] ??
            _comprehensive?['basic']?['name'] ??
            widget.ticker;

        final numPrice = (_stockQuote?['current_price'] ??
            _stockQuote?['last_price'] ??
            _stockQuote?['price'] ??
            _comprehensive?['price']?['current_price'] ??
            (_candles.isNotEmpty ? _candles.last['close'] : 0.0)) as num;
        final price = numPrice > 0 ? numPrice.toStringAsFixed(2) : '0.00';

        final change = _stockQuote?['change_percent'] ??
            _stockQuote?['change_pct'] ??
            _stockQuote?['price_change'] ??
            _stockQuote?['change'] ??
            _comprehensive?['price']?['change_percent'] ??
            0.0;
        final double changeNum = change is num
            ? change.toDouble()
            : double.tryParse(change.toString()) ?? 0.0;
        final bool isUp = changeNum >= 0;

        final rawHigh = _stockQuote?['high_price'] ??
            _stockQuote?['high'] ??
            _comprehensive?['price']?['high_price'];
        final num? highNum = rawHigh is num
            ? rawHigh
            : (rawHigh != null ? num.tryParse(rawHigh.toString()) : null);
        final highVal = (highNum != null && highNum > 0)
            ? highNum
            : (_candles.isNotEmpty
                ? _candles
                    .map((c) => (c['high'] as num?) ?? 0)
                    .reduce((a, b) => a > b ? a : b)
                : null);

        final rawLow = _stockQuote?['low_price'] ??
            _stockQuote?['low'] ??
            _comprehensive?['price']?['low_price'];
        final num? lowNum = rawLow is num
            ? rawLow
            : (rawLow != null ? num.tryParse(rawLow.toString()) : null);
        final lowVal = (lowNum != null && lowNum > 0)
            ? lowNum
            : (_candles.isNotEmpty
                ? _candles
                    .map((c) => (c['low'] as num?) ?? 999999)
                    .reduce((a, b) => a < b ? a : b)
                : null);

        final volVal = _stockQuote?['volume'] ??
            _comprehensive?['price']?['volume'] ??
            (_candles.isNotEmpty ? _candles.last['value'] : null);

        final highText = (highVal != null && highVal > 0)
            ? (highVal.toStringAsFixed(2))
            : '-';
        final lowText = (lowVal != null && lowVal > 0 && lowVal != 999999)
            ? (lowVal.toStringAsFixed(2))
            : '-';
        final volText = volVal != null
            ? (volVal is num && volVal >= 1000000
                ? '${(volVal / 1000000).toStringAsFixed(1)}M'
                : (volVal is num && volVal >= 1000
                    ? '${(volVal / 1000).toStringAsFixed(1)}K'
                    : '$volVal'))
            : '-';

        final iconUrl = (_stockQuote?['icon_url'] ??
                _stockQuote?['logo_url'] ??
                _stockQuote?['icon'])
            ?.toString();
        final headerSector =
            (_stockQuote?['sector'] ?? _comprehensive?['basic']?['sector'])
                ?.toString();

        return Scaffold(
          backgroundColor: context.palette.background,
          appBar: AppBar(
            backgroundColor: context.palette.surface,
            elevation: 0,
            leading: IconButton(
              icon: Icon(Icons.arrow_back_ios, color: context.palette.text),
              onPressed: () => Navigator.pop(context),
            ),
            title: Row(
              children: [
                StockLogoWidget(
                  ticker: widget.ticker,
                  iconUrl: iconUrl,
                  sector: headerSector,
                  size: 34,
                  borderRadius: 8,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.palette.text,
                            fontSize: 16,
                            fontWeight: FontWeight.bold),
                      ),
                      Text(
                        widget.ticker,
                        style: TextStyle(
                            color: AppColors.warning,
                            fontSize: 12,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              // زر المشاركة الدعائي مع الروابط الرسمية
              IconButton(
                icon: Icon(Icons.share_rounded, color: AppColors.primaryLight),
                tooltip: 'مشاركة التحليل والروابط الرسمية',
                onPressed: _openShareModal,
              ),
              IconButton(
                icon: Icon(
                  _isInWatchlist ? Icons.star : Icons.star_border,
                  color: _isInWatchlist ? AppColors.warning : context.palette.textSecondary,
                ),
                onPressed: _toggleWatchlist,
              ),
            ],
          ),
          body: () {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(
                  child: CircularProgressIndicator(color: AppColors.primaryLight));
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, size: 48, color: AppColors.danger),
                    SizedBox(height: 12),
                    Text('حدث خطأ في تحميل تفاصيل السهم',
                        style: TextStyle(color: context.palette.textSecondary)),
                    SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: context.palette.text),
                      onPressed: _refreshDetails,
                      child: Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              );
            }

            return NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // شارات المؤشرات والامتثال الشرعي
                      _buildIdentityBadges(),

                      // بطاقة نقاط التدفق المالي الذكي (Flow Score Card)
                      if (_flow != null && _flow!['flow_score'] != null)
                        _buildFlowScoreBanner(),

                      // بطاقة الفرصة الانفجارية (Explosive Scanner Card)
                      if (_explosive != null && _explosive!['explosive_score'] != null)
                        _buildExplosiveBanner(),

                      // Top Quote Summary Header
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: context.palette.surface,
                          border: Border(
                              bottom: BorderSide(color: AppColors.cardBorder.withValues(alpha: 0.5))),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$price ج.م',
                                  style: TextStyle(
                                    color: context.palette.text,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: (isUp ? AppColors.success : AppColors.danger)
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isUp ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                                        color: isUp ? AppColors.success : AppColors.danger,
                                      ),
                                      Text(
                                        '${isUp ? '+' : ''}${changeNum.toStringAsFixed(2)}%',
                                        style: TextStyle(
                                          color: isUp ? AppColors.success : AppColors.danger,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            // Quick metrics
                            Row(
                              children: [
                                _buildQuickMetric('الأعلى', highText),
                                SizedBox(width: 12),
                                _buildQuickMetric('الأدنى', lowText),
                                SizedBox(width: 12),
                                _buildQuickMetric('الحجم', volText),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Chart Switcher & Container
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        child: Row(
                          children: [
                            InkWell(
                              onTap: () => setState(() => _useAdvancedTradingView = true),
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _useAdvancedTradingView ? AppColors.primary : context.palette.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: _useAdvancedTradingView ? AppColors.primary : context.palette.border,
                                  ),
                                ),
                                child: Text(
                                  'TradingView الأصلي 📊',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: _useAdvancedTradingView ? context.palette.text : context.palette.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 8),
                            InkWell(
                              onTap: () => setState(() => _useAdvancedTradingView = false),
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: !_useAdvancedTradingView ? AppColors.primary : context.palette.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: !_useAdvancedTradingView ? AppColors.primary : context.palette.border,
                                  ),
                                ),
                                child: Text(
                                  'الشارت الخفيف 📈',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: !_useAdvancedTradingView ? context.palette.text : context.palette.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_useAdvancedTradingView)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: TradingViewAdvancedChart(
                            ticker: widget.ticker,
                            height: 380,
                            darkTheme: context.isDark,
                            showHeader: false,
                            showTimeframes: true,
                            allowFullscreen: true,
                          ),
                        )
                      else
                        SizedBox(
                          height: 260,
                          child: TradingViewChartWithControls(
                            darkTheme: context.isDark,
                            candleData: _candles.isNotEmpty ? _candles : null,
                            volumeData: _volumes.isNotEmpty ? _volumes : null,
                            onReloadData: (interval) async {
                              final days = interval.days > 0 ? interval.days : 365;
                              try {
                                final res = await GLMApiClient.instance
                                    .getStockHistory(widget.ticker, days: days);
                                if (mounted && res.data.isNotEmpty) {
                                  final newCandles = <Map<String, dynamic>>[];
                                  final newVolumes = <Map<String, dynamic>>[];
                                  for (final item in res.data) {
                                    if (item.date.isNotEmpty && item.close != null) {
                                      final d = item.date.split('T').first;
                                      newCandles.add({
                                        'time': d,
                                        'open': item.open ?? item.close,
                                        'high': item.high ?? item.close,
                                        'low': item.low ?? item.close,
                                        'close': item.close,
                                      });
                                      if (item.volume != null && item.volume! > 0) {
                                        newVolumes.add({
                                          'time': d,
                                          'value': item.volume,
                                          'color': (item.close ?? 0) >=
                                                  (item.open ?? item.close ?? 0)
                                              ? 'rgba(38, 166, 154, 0.5)'
                                              : 'rgba(239, 83, 80, 0.5)',
                                        });
                                      }
                                    }
                                  }
                                  setState(() {
                                    _candles = newCandles;
                                    _volumes = newVolumes;
                                  });
                                }
                              } catch (_) {}
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _SliverTabBarDelegate(
                    TabBar(
                      controller: _tabController,
                      indicatorColor: AppColors.primaryLight,
                      indicatorWeight: 3,
                      labelColor: AppColors.primaryLight,
                      unselectedLabelColor: context.palette.textMuted,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      labelStyle: TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                      tabs: const [
                        Tab(text: 'نظرة عامة والـ AI'),
                        Tab(text: 'دورة الفرصة والخطة'),
                        Tab(text: 'التحليل الفني'),
                        Tab(text: 'البيانات والقوائم'),
                        Tab(text: 'عمق السوق'),
                        Tab(text: 'الإفصاحات'),
                        Tab(text: 'الأخبار'),
                      ],
                    ),
                  ),
                ),
              ],
              body: TabBarView(
                controller: _tabController,
                children: [
                  _buildOverviewAndAiTab(),
                  _buildLifecycleAndPlanTab(),
                  _buildTechnicalTab(),
                  _buildFinancialsTab(),
                  _buildOrderBookTab(),
                  _buildDisclosuresTab(),
                  _buildStockNewsTab(),
                ],
              ),
            );
          }(),
        );
      },
    );
  }

  // ─── Header Badges (Index & Shariah & Health) ──────────────────────────────

  Widget _buildIdentityBadges() {
    final basic = _comprehensive?['basic'] ?? {};
    final isEgx30 = basic['is_egx30'] == true || _stockQuote?['egx30_member'] == true;
    final isEgx70 = basic['is_egx70'] == true || _stockQuote?['egx70_member'] == true;
    final isEgx100 = basic['is_egx100'] == true || _stockQuote?['egx100_member'] == true;
    final sector = basic['sector'] ?? _stockQuote?['sector'];
    final compliance = _stockQuote?['compliance_status'] ?? basic['compliance_status'];
    final hs = _profile?['health_score'];

    return Container(
      color: context.palette.surface,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (isEgx30)
            _buildBadge('EGX 30', AppColors.success.withValues(alpha: 0.15), AppColors.success),
          if (isEgx70)
            _buildBadge('EGX 70', AppColors.warning.withValues(alpha: 0.15), AppColors.warning),
          if (isEgx100)
            _buildBadge('EGX 100', Colors.white12, context.palette.textSecondary),
          if (sector != null && sector.toString().isNotEmpty)
            _buildBadge(sector.toString(), AppColors.card, context.palette.textSecondary),
          if (compliance == 'halal')
            _buildBadge('متوافق شرعاً', AppColors.success.withValues(alpha: 0.15), AppColors.success,
                icon: Icons.verified_user_outlined),
          if (compliance == 'doubtful')
            _buildBadge('غير مؤكد', AppColors.warning.withValues(alpha: 0.15), AppColors.warning,
                icon: Icons.help_outline),
          if (hs is Map && hs['score'] != null)
            _buildBadge('صحة مالية: ${hs['score']}/100 (${hs['label'] ?? ''})',
                AppColors.primaryLight.withValues(alpha: 0.15), AppColors.primaryLight,
                icon: Icons.favorite_border),
        ],
      ),
    );
  }

  Widget _buildBadge(String label, Color bg, Color textColor, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: textColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Flow Score Card Banner ────────────────────────────────────────────────

  Widget _buildFlowScoreBanner() {
    final flow = _flow!;
    final score = flow['flow_score'] ?? 0;
    final label = flow['label'] ?? '';
    final action = flow['action'] ?? '';
    final macro = flow['macro_flow'] ?? 0;
    final sectorFlow = flow['sector_flow'] ?? 0;
    final stockFlow = flow['stock_flow'] ?? 0;
    final target = flow['target'];
    final stopLossPct = flow['stop_loss'];

    // Get current price for stop-loss price calculation
    final num? currentPriceNum = (_stockQuote?['current_price'] ??
        _stockQuote?['last_price'] ??
        _stockQuote?['price'] ??
        _comprehensive?['price']?['current_price'] ??
        (_candles.isNotEmpty ? _candles.last['close'] : null)) as num?;
    final double? currentPrice = currentPriceNum?.toDouble();

    final double? stopLossPrice = (stopLossPct != null && currentPrice != null && currentPrice > 0)
        ? resolveStopLossPrice(
            rawStopLoss: stopLossPct,
            referencePrice: currentPrice,
            action: action,
            isPercent: true,
          )
        : null;

    final Color statusColor = score >= 75
        ? AppColors.success
        : (score >= 50 ? AppColors.warning : AppColors.danger);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            statusColor.withValues(alpha: 0.15),
            AppColors.card,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text('نقاط التدفق',
                    style: TextStyle(color: context.palette.textMuted, fontSize: 10)),
                Text(
                  '$score',
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '$label ($action)',
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    if (target != null)
                      Text(
                        'هدف: +$target%',
                        style: TextStyle(
                            color: AppColors.success,
                            fontSize: 11,
                            fontWeight: FontWeight.bold),
                      ),
                  ],
                ),
                SizedBox(height: 4),
                Text(
                  'سيولة عامة: $macro | قطاع: $sectorFlow | سهم: $stockFlow' +
                      (stopLossPrice != null
                          ? ' | وقف: ${stopLossPrice.toStringAsFixed(2)} ج.م'
                          : (stopLossPct != null ? ' | وقف: $stopLossPct%' : '')),
                  style: TextStyle(color: context.palette.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Explosive Opportunity Banner ──────────────────────────────────────────

  Widget _buildExplosiveBanner() {
    final exp = _explosive!;
    final score = exp['explosive_score'] ?? 0;
    final label = exp['label'] ?? '';
    final pattern = exp['pattern'] ?? '';
    final volRatio = exp['volume_ratio'];

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.bolt, color: AppColors.warning, size: 20),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'رادار الانفجار ($score/100) — $label : $pattern' +
                  (volRatio != null ? ' (حجم ${volRatio}x)' : ''),
              style: TextStyle(
                color: AppColors.warning,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(label,
            style: TextStyle(color: context.palette.textMuted, fontSize: 11)),
        SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                color: context.palette.text,
                fontWeight: FontWeight.bold,
                fontSize: 13)),
      ],
    );
  }

  // ─── Tab 1: Overview & AI Maestro ──────────────────────────────────────────

  Widget _buildOverviewAndAiTab() {
    final maestro = _comprehensive?['maestro'] ?? {};
    final hunter = _comprehensive?['hunter'] ?? {};
    final board = _comprehensive?['board'] ?? {};
    final prof = _comprehensive?['professional'] ?? {};

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // زر مشاركة التحليل السريع
        InkWell(
          onTap: _openShareModal,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF4F46E5), Color(0xFF0EA5E9)],
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.share_rounded, color: context.palette.text, size: 20),
                SizedBox(width: 8),
                Text(
                  'مشاركة تقرير السهم وروابط المنصة الرسمية',
                  style: TextStyle(
                    color: context.palette.text,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 16),

        // تقييم المايسترو الشامل ومراحل التحليل (Maestro Orchestrator)
        _buildMaestroOrchestratorSection(maestro),

        SizedBox(height: 16),

        // مستويات التداول المستهدفة
        _buildTradingLevelsCard(hunter),

        SizedBox(height: 16),

        // تدفقات المستثمرين والمؤسسات (Board of Analysts)
        if (board.isNotEmpty) _buildInvestorFlowCard(board),

        SizedBox(height: 16),

        // التقرير الذكي والملخص الاستراتيجي (AI Executive Report)
        _buildAiSummarySection(prof),
      ],
    );
  }

  Widget _buildMaestroOrchestratorSection(Map maestroData) {
    final m = maestroData['maestroAnalysis'] is Map
        ? maestroData['maestroAnalysis'] as Map
        : maestroData;

    final score = (m['maestroScore'] as num?)?.toDouble() ??
        (m['overall_score'] as num?)?.toDouble() ??
        (m['score'] as num?)?.toDouble() ??
        50.0;
    final rec = (m['recommendationAr'] ?? m['recommendation'] ?? m['action'] ?? 'حياد').toString();
    final confidence = (m['confidence'] as num?)?.toDouble() ?? 65.0;
    final riskReward = (m['riskReward'] as num?)?.toDouble();
    final strategy = m['entry'] is Map ? m['entry']['strategyAr']?.toString() : null;
    final warnings = (m['warningsAr'] is List)
        ? (m['warningsAr'] as List).map((w) => w.toString()).toList()
        : <String>[];
    final phases = m['phases'] is Map ? m['phases'] as Map : null;

    final isBuy = rec.contains('شراء') || rec.toLowerCase().contains('buy');
    final isSell = rec.contains('بيع') || rec.toLowerCase().contains('sell');
    final badgeColor = isBuy ? AppColors.success : (isSell ? AppColors.danger : AppColors.warning);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology_rounded, color: AppColors.primaryLight, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تقييم المايسترو الشامل (Maestro Engine)',
                  style: TextStyle(
                      color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  rec,
                  style: TextStyle(
                    color: badgeColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),

          // Score and Confidence
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: context.palette.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    Text(
                      '${score.toInt()}/100',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: score >= 70
                            ? AppColors.success
                            : (score >= 50 ? AppColors.warning : AppColors.danger),
                      ),
                    ),
                    Text('درجة التقييم',
                        style: TextStyle(fontSize: 10, color: context.palette.textMuted)),
                  ],
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('نسبة الثقة في التحليل',
                            style: TextStyle(fontSize: 11, color: context.palette.textSecondary)),
                        Text('${confidence.toInt()}%',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: context.palette.text)),
                      ],
                    ),
                    SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (confidence / 100).clamp(0.0, 1.0),
                        backgroundColor: context.palette.surfaceMuted,
                        color: AppColors.primaryLight,
                        minHeight: 6,
                      ),
                    ),
                    if (riskReward != null && riskReward > 0) ...[
                      SizedBox(height: 6),
                      Text(
                        'معدل العائد إلى المخاطرة (R/R): ${riskReward.toStringAsFixed(2)}:1',
                        style: TextStyle(fontSize: 11, color: context.palette.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          // Analysis Phases if present
          if (phases != null && phases.isNotEmpty) ...[
            SizedBox(height: 12),
            Divider(color: AppColors.cardBorder, height: 1),
            SizedBox(height: 8),
            Text(
              'مراحل التحليل الأربعة (Analysis Phases):',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: context.palette.textMuted),
            ),
            SizedBox(height: 8),
            Row(
              children: [
                _buildPhaseChip('النظام', phases['regime']),
                SizedBox(width: 6),
                _buildPhaseChip('الإطار الزمني', phases['timeframe']),
                SizedBox(width: 6),
                _buildPhaseChip('السيولة', phases['volume']),
                SizedBox(width: 6),
                _buildPhaseChip('الأخبار', phases['news']),
              ],
            ),
          ],

          // Strategy text
          if (strategy != null && strategy.isNotEmpty) ...[
            SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: context.palette.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'استراتيجية الدخول: $strategy',
                style: TextStyle(fontSize: 11, color: context.palette.textSecondary, height: 1.3),
              ),
            ),
          ],

          // Warnings
          if (warnings.isNotEmpty) ...[
            SizedBox(height: 8),
            ...warnings.map((w) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 13, color: AppColors.warning),
                      SizedBox(width: 4),
                      Expanded(
                        child: Text(w,
                            style: TextStyle(fontSize: 11, color: AppColors.warning)),
                      ),
                    ],
                  ),
                )),
          ],
        ],
      ),
    );
  }

  Widget _buildPhaseChip(String title, dynamic phaseData) {
    num score = 50;
    String status = '';
    if (phaseData is Map) {
      score = (phaseData['score'] as num?) ?? 50;
      status = (phaseData['phase'] ?? phaseData['status'] ?? '').toString();
    } else if (phaseData is num) {
      score = phaseData;
    }

    final color = score >= 65
        ? AppColors.success
        : (score >= 45 ? AppColors.primaryLight : AppColors.warning);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 9, color: context.palette.textMuted)),
            SizedBox(height: 2),
            Text(
              '${score.toInt()}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
            ),
            if (status.isNotEmpty)
              Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 8, color: context.palette.textSecondary),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTradingLevelsCard(Map hunter) {
    // Get reference price for validation
    final num? currentPriceNum = (_stockQuote?['current_price'] ??
        _stockQuote?['last_price'] ??
        _stockQuote?['price'] ??
        _comprehensive?['price']?['current_price'] ??
        (_candles.isNotEmpty ? _candles.last['close'] : null)) as num?;
    final double? currentPrice = currentPriceNum?.toDouble();

    // Get action for BUY/SELL validation
    final String? action = _recommendation?['action'] ??
        _recommendation?['recommendation'] ??
        _comprehensive?['maestro']?['action'] ??
        _comprehensive?['professional']?['signal'];

    // Collect all possible stop-loss sources
    final stopLossRaw = _recommendation?['stop_loss'] ??
        _recommendation?['stop_loss_price'] ??
        _comprehensive?['hunter']?['stop_loss'] ??
        _comprehensive?['hunter']?['stop_loss_price'] ??
        _comprehensive?['maestro']?['stop_loss'] ??
        _comprehensive?['maestro']?['maestroAnalysis']?['stopLoss'] ??
        _comprehensive?['tradePlan']?['stop_loss'] ??
        _comprehensive?['trade_plan']?['stop_loss'];

    // Collect all possible target sources
    final targetRaw = _recommendation?['target_price'] ??
        _comprehensive?['hunter']?['target'] ??
        _comprehensive?['maestro']?['target'] ??
        _comprehensive?['maestro']?['maestroAnalysis']?['targetPrice'] ??
        _comprehensive?['tradePlan']?['target_1'] ??
        _comprehensive?['trade_plan']?['target_1'];

    final entry = (hunter['entry'] as num?)?.toDouble() ??
        (_comprehensive?['technical']?['support'] as num?)?.toDouble();
    final stopLoss = resolveStopLossPrice(
      rawStopLoss: stopLossRaw,
      referencePrice: currentPrice,
      action: action,
    );
    final targetPrice = resolveTargetPrice(
      rawTarget: targetRaw,
      referencePrice: currentPrice,
      action: action,
    );
    final fairValue = (_stockQuote?['fair_value'] as num?)?.toDouble();
    // Fix 3: Paywall Gate 1 — backend nullifies fair_value + sets
    // fair_value_locked=true for free users (route.ts:1 fair_value_locked).
    // Previously we silently rendered nothing — now show upgrade CTA.
    final fairValueLocked = _stockQuote?['fair_value_locked'] == true;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.crisis_alert_rounded, color: AppColors.primaryLight, size: 18),
              SizedBox(width: 8),
              Text(
                'أسعار ومستويات التداول المقترحة',
                style: TextStyle(
                    color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          Divider(color: AppColors.cardBorder, height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildLevelItem('سعر الدخول/الدعم',
                  entry != null ? '${entry.toStringAsFixed(2)} ج.م' : '-', AppColors.primaryLight),
              _buildLevelItem('السعر المستهدف',
                  targetPrice != null
                      ? formatTargetPrice(targetPrice: targetPrice, referencePrice: currentPrice) ?? '${targetPrice.toStringAsFixed(2)} ج.م'
                      : '-', AppColors.success),
              _buildLevelItem('وقف الخسارة',
                  stopLoss != null
                      ? formatStopLoss(stopLoss: stopLoss, referencePrice: currentPrice) ?? '${stopLoss.toStringAsFixed(2)} ج.م'
                      : '-', AppColors.danger),
              if (fairValue != null)
                _buildLevelItem('القيمة العادلة', '${fairValue.toStringAsFixed(2)} ج.م', AppColors.warning)
              else if (fairValueLocked)
                _buildLockedLevelItem('القيمة العادلة', AppColors.warning, 'fair_value'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLevelItem(String label, String val, Color color) {
    return Column(
      children: [
        Text(label, style: TextStyle(color: context.palette.textMuted, fontSize: 10)),
        SizedBox(height: 4),
        Text(val,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }

  // Fix 3: locked-level item — when backend nullifies a value AND sets
  // the matching `*_locked` flag (Gate 1 fair_value_locked; Gate 3
  // details_locked; Gate 4 trades_locked), show a tappable lock CTA
  // that opens UpgradeModal. Replaces silent '—' / missing item.
  Widget _buildLockedLevelItem(String label, Color color, String feature) {
    return GestureDetector(
      onTap: () => UpgradeModal.show(
        context,
        feature: feature,
        reason: 'هذه القيمة محجوبة للمشتركين بلس/بريميوم — ترقية لمشاهدة القيمة العادلة للسهم',
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(color: context.palette.textMuted, fontSize: 10)),
          SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, color: color, size: 13),
              SizedBox(width: 3),
              Text('للبلاس+',
                  style: TextStyle(
                      color: color, fontWeight: FontWeight.bold, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInvestorFlowCard(Map board) {
    final instFlow = board['institutional_flow'] ?? board['institutions'];
    final retailFlow = board['retail_flow'] ?? board['retail'];
    final egFlow = board['egyptian_flow'];
    final arabFlow = board['arab_flow'];
    final foreignFlow = board['foreign_flow'];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.pie_chart_outline, color: AppColors.primaryLight, size: 18),
              SizedBox(width: 8),
              Text(
                'تدفقات المستثمرين والمؤسسات (Board of Analysts)',
                style: TextStyle(
                    color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          SizedBox(height: 12),
          if (instFlow != null || retailFlow != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('المؤسسات: ${instFlow ?? '-'}%',
                    style: TextStyle(color: AppColors.primaryLight, fontSize: 12)),
                Text('الأفراد: ${retailFlow ?? '-'}%',
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 12)),
              ],
            ),
          if (egFlow != null || arabFlow != null || foreignFlow != null) ...[
            SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('مصر: $egFlow', style: TextStyle(color: context.palette.textMuted, fontSize: 11)),
                Text('عرب: $arabFlow', style: TextStyle(color: context.palette.textMuted, fontSize: 11)),
                Text('أجانب: $foreignFlow', style: TextStyle(color: context.palette.textMuted, fontSize: 11)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAiSummarySection(Map prof) {
    final summary = prof['summary'] ?? prof['executive_summary'] ?? _recommendation?['reason'];
    final strengths = prof['strengths'] as List? ?? [];
    final weaknesses = prof['weaknesses'] as List? ?? [];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology_rounded, color: AppColors.primaryLight, size: 20),
              SizedBox(width: 8),
              Text(
                'التقرير والملخص الذكي (AI Analysis)',
                style: TextStyle(
                    color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          if (summary != null) ...[
            SizedBox(height: 10),
            Text(
              summary.toString(),
              style: TextStyle(color: context.palette.textSecondary, fontSize: 12, height: 1.5),
            ),
          ],
          if (strengths.isNotEmpty) ...[
            SizedBox(height: 12),
            Text('نقاط القوة:',
                style: TextStyle(color: AppColors.success, fontWeight: FontWeight.bold, fontSize: 12)),
            SizedBox(height: 4),
            ...strengths.map((s) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(Icons.check, size: 14, color: AppColors.success),
                      SizedBox(width: 6),
                      Expanded(
                          child: Text(s.toString(),
                              style: TextStyle(color: context.palette.text, fontSize: 11))),
                    ],
                  ),
                )),
          ],
          if (weaknesses.isNotEmpty) ...[
            SizedBox(height: 10),
            Text('نقاط الحذر:',
                style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.bold, fontSize: 12)),
            SizedBox(height: 4),
            ...weaknesses.map((w) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.danger),
                      SizedBox(width: 6),
                      Expanded(
                          child: Text(w.toString(),
                              style: TextStyle(color: context.palette.text, fontSize: 11))),
                    ],
                  ),
                )),
          ],
        ],
      ),
    );
  }

  // ─── Tab 2: Technical Indicators ───────────────────────────────────────────

  Widget _buildTechnicalTab() {
    final tech = _comprehensive?['technical'] ?? _profile?['technical'] ?? {};
    final rsi = tech['rsi'] ?? tech['rsi_14'] ?? _stockQuote?['rsi'];
    final ma50 = tech['ma_50'] ?? tech['sma_50'] ?? _stockQuote?['ma_50'];
    final ma200 = tech['ma_200'] ?? tech['sma_200'] ?? _stockQuote?['ma_200'];
    final trend = tech['trend'] ?? 'neutral';
    final signal = tech['signal'] ?? tech['action'] ?? 'HOLD';
    final support = tech['support'] ?? _stockQuote?['support_level'];
    final resistance = tech['resistance'] ?? _stockQuote?['resistance_level'];
    final high52 = tech['high_52w'] ?? _fundamentals?['high_52w'] ?? _stockQuote?['high_52w'];
    final low52 = tech['low_52w'] ?? _fundamentals?['low_52w'] ?? _stockQuote?['low_52w'];

    final rsiVal = rsi is num ? rsi.toDouble() : (rsi != null ? double.tryParse(rsi.toString()) : null);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // مؤشر RSI
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('مؤشر القوة النسبية (RSI 14)',
                      style: TextStyle(color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 13)),
                  Text(
                    rsiVal != null ? rsiVal.toStringAsFixed(1) : '-',
                    style: TextStyle(
                      color: rsiVal != null && (rsiVal > 70 || rsiVal < 30)
                          ? AppColors.warning
                          : AppColors.primaryLight,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8),
              LinearProgressIndicator(
                value: rsiVal != null ? (rsiVal / 100).clamp(0.0, 1.0) : 0.5,
                backgroundColor: Colors.white12,
                color: rsiVal != null && rsiVal > 70
                    ? AppColors.danger
                    : (rsiVal != null && rsiVal < 30 ? AppColors.success : AppColors.primaryLight),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('تشبع بيعي (30)', style: TextStyle(color: context.palette.textMuted, fontSize: 10)),
                  Text(
                    rsiVal != null && rsiVal > 70
                        ? 'منطقة تشبع شرائي (Overbought)'
                        : (rsiVal != null && rsiVal < 30
                            ? 'منطقة تشبع بيعي (Oversold)'
                            : 'منطقة معتدلة'),
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 10),
                  ),
                  Text('تشبع شرائي (70)', style: TextStyle(color: context.palette.textMuted, fontSize: 10)),
                ],
              ),
            ],
          ),
        ),

        SizedBox(height: 12),

        // بطاقات المؤشرات الفنية المنسقة
        _buildDataRow('الاتجاه الفني العام (Trend)', trend == 'bullish' ? 'صاعد ↗️' : (trend == 'bearish' ? 'هابط ↘️' : 'محايد ➡️')),
        _buildDataRow('إشارة التحليل الفني (Signal)', signal.toString()),
        _buildDataRow('المتوسط المتحرك 50 يوم (SMA 50)', ma50 != null ? '${(ma50 is num ? ma50.toStringAsFixed(2) : ma50)} ج.م' : '-'),
        _buildDataRow('المتوسط المتحرك 200 يوم (SMA 200)', ma200 != null ? '${(ma200 is num ? ma200.toStringAsFixed(2) : ma200)} ج.م' : '-'),
        _buildDataRow('مستوى الدعم الرئيسي (Support)', support != null ? '${(support is num ? support.toStringAsFixed(2) : support)} ج.م' : '-'),
        _buildDataRow('مستوى المقاومة الرئيسي (Resistance)', resistance != null ? '${(resistance is num ? resistance.toStringAsFixed(2) : resistance)} ج.م' : '-'),
        _buildDataRow('أعلى سعر خلال 52 أسبوع', high52 != null ? '$high52 ج.م' : '-'),
        _buildDataRow('أدنى سعر خلال 52 أسبوع', low52 != null ? '$low52 ج.م' : '-'),
      ],
    );
  }

  // ─── Tab 3: Deep Financials & Statements ───────────────────────────────────

  Widget _buildFinancialsTab() {
    final val = _profile?['valuation'] ?? _comprehensive?['keyMetrics'] ?? {};
    final prof = _profile?['profitability'] ?? {};
    final bs = _profile?['balance_sheet'] ?? {};
    final inc = _profile?['income_statement'] ?? {};
    final cf = _profile?['cash_flow'] ?? {};
    final div = _profile?['dividends'] ?? {};

    final pe = val['pe_ratio'] ?? _fundamentals?['pe_ratio'] ?? _stockQuote?['pe_ratio'];
    final pb = val['pb_ratio'] ?? _fundamentals?['pb_ratio'] ?? _stockQuote?['pb_ratio'];
    final ps = val['ps_ratio'];
    final eps = inc['eps'] ?? _fundamentals?['eps'] ?? _stockQuote?['eps'];
    final mcap = _stockQuote?['market_cap'] ?? _comprehensive?['keyMetrics']?['market_cap'];
    final divYield = div['dividend_yield'] ?? _fundamentals?['dividend_yield'] ?? _stockQuote?['dividend_yield'];

    final roe = prof['roe'] ?? _fundamentals?['roe'];
    final roa = prof['roa'];
    final grossMargin = prof['gross_margin'];
    final netMargin = prof['net_profit_margin'];

    final totalAssets = bs['total_assets'];
    final totalLiabilities = bs['total_liabilities'];
    final totalEquity = bs['total_equity'];
    final cash = bs['cash_and_equivalents'];
    final revenue = inc['revenue'];
    final netIncome = inc['net_income'];
    final opCashFlow = cf['operating_cash_flow'];
    final freeCashFlow = cf['free_cash_flow'];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. مؤشرات التقييم
        Text('مؤشرات التقييم (Valuation Multiples)',
            style: TextStyle(color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14)),
        SizedBox(height: 8),
        _buildDataRow('مضاعف الربحية (P/E Ratio)', pe != null ? '${_safeNum(pe).toStringAsFixed(1)}' : '-'),
        _buildDataRow('مضاعف القيمة الدفترية (P/B Ratio)', pb != null ? '${_safeNum(pb).toStringAsFixed(1)}' : '-'),
        if (ps != null)
          _buildDataRow('مضاعف المبيعات (P/S Ratio)', '${_safeNum(ps).toStringAsFixed(1)}'),
        _buildDataRow('ربحية السهم (EPS)', eps != null ? '${_safeNum(eps).toStringAsFixed(2)} ج.م' : '-'),
        _buildDataRow('عائد التوزيعات السنوي', divYield != null ? '${_safeNum(divYield).toStringAsFixed(1)}%' : '-'),
        _buildDataRow('القيمة السوقية للشركة', _formatLargeNumber(mcap)),

        SizedBox(height: 16),

        // 2. مؤشرات الربحية
        Text('مؤشرات الربحية والتشغيل (Profitability)',
            style: TextStyle(color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14)),
        SizedBox(height: 8),
        _buildDataRow('العائد على حقوق المساهمين (ROE)', roe != null ? '${_safeNum(roe).toStringAsFixed(1)}%' : '-'),
        if (roa != null)
          _buildDataRow('العائد على الأصول (ROA)', '${_safeNum(roa).toStringAsFixed(1)}%'),
        if (grossMargin != null)
          _buildDataRow('هامش مجمل الربح (Gross Margin)', '${_safeNum(grossMargin).toStringAsFixed(1)}%'),
        if (netMargin != null)
          _buildDataRow('هامش صافي الربح (Net Margin)', '${_safeNum(netMargin).toStringAsFixed(1)}%'),

        SizedBox(height: 16),

        // 3. القوائم المالية الهيكلية
        Text('القوائم المالية الهيكلية (Financial Statements)',
            style: TextStyle(color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14)),
        SizedBox(height: 8),
        if (revenue != null) _buildDataRow('الإيرادات (Revenue)', _formatLargeNumber(revenue)),
        if (netIncome != null) _buildDataRow('صافي الدخل (Net Income)', _formatLargeNumber(netIncome)),
        if (totalAssets != null) _buildDataRow('إجمالي الأصول (Assets)', _formatLargeNumber(totalAssets)),
        if (totalLiabilities != null) _buildDataRow('إجمالي الالتزامات (Liabilities)', _formatLargeNumber(totalLiabilities)),
        if (totalEquity != null) _buildDataRow('حقوق المساهمين (Equity)', _formatLargeNumber(totalEquity)),
        if (cash != null) _buildDataRow('النقد وما يعادله (Cash)', _formatLargeNumber(cash)),
        if (opCashFlow != null) _buildDataRow('التدفق النقدي التشغيلي', _formatLargeNumber(opCashFlow)),
        if (freeCashFlow != null) _buildDataRow('التدفق النقدي الحر (FCF)', _formatLargeNumber(freeCashFlow)),
      ],
    );
  }

  double _safeNum(dynamic v) {
    if (v is num) return v.toDouble();
    if (v != null) return double.tryParse(v.toString()) ?? 0.0;
    return 0.0;
  }

  String _formatLargeNumber(dynamic v) {
    if (v == null) return '-';
    final n = _safeNum(v);
    if (n >= 1e12) return '${(n / 1e12).toStringAsFixed(2)} تريليون ج.م';
    if (n >= 1e9) return '${(n / 1e9).toStringAsFixed(2)} مليار ج.م';
    if (n >= 1e6) return '${(n / 1e6).toStringAsFixed(2)} مليون ج.م';
    if (n > 0) return '${n.toStringAsFixed(0)} ج.م';
    return '-';
  }

  // ─── Tab 4: Orderbook ──────────────────────────────────────────────────────

  Widget _buildOrderBookTab() {
    if (_orderBook == null ||
        (_orderBook!.bids.isEmpty && _orderBook!.asks.isEmpty)) {
      return Center(
          child: Text('لا توجد بيانات لدفتر الأوامر حالياً',
              style: TextStyle(color: context.palette.textMuted)));
    }

    final bids = _orderBook!.bids;
    final asks = _orderBook!.asks;

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Bids (طلبات الشراء - أخضر)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text('طلبات الشراء (Bids)',
                      style: TextStyle(
                          color: AppColors.success,
                          fontWeight: FontWeight.bold)),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: bids.length,
                    itemBuilder: (context, index) {
                      final item = bids[index];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${item.price} ج.م',
                                style: TextStyle(
                                    color: AppColors.success,
                                    fontWeight: FontWeight.bold)),
                            Text('${item.volume}',
                                style: TextStyle(color: context.palette.textSecondary)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8),
          // Asks (عروض البيع - أحمر)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text('عروض البيع (Asks)',
                      style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.bold)),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: asks.length,
                    itemBuilder: (context, index) {
                      final item = asks[index];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${item.price} ج.م',
                                style: TextStyle(
                                    color: AppColors.danger,
                                    fontWeight: FontWeight.bold)),
                            Text('${item.volume}',
                                style: TextStyle(color: context.palette.textSecondary)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Tab 5: Disclosures ────────────────────────────────────────────────────

  Widget _buildDisclosuresTab() {
    final disclosures = deduplicateDisclosures(_disclosures);
    if (disclosures.isEmpty) {
      return Center(
          child: Text('لا توجد إفصاحات مسجلة',
              style: TextStyle(color: context.palette.textMuted)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: disclosures.length,
      itemBuilder: (context, index) {
        final d = disclosures[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(d.category,
                        style: TextStyle(
                            color: AppColors.warning,
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  ),
                  Text(
                    '${d.date.day}/${d.date.month}/${d.date.year}',
                    style: TextStyle(color: context.palette.textMuted, fontSize: 11),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Text(d.title,
                  style: TextStyle(
                      color: context.palette.text,
                      fontWeight: FontWeight.bold,
                      fontSize: 14)),
              if (d.summary != null) ...[
                SizedBox(height: 4),
                Text(d.summary!,
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 12)),
              ],
            ],
          ),
        );
      },
    );
  }

  // ─── Tab 6: News ───────────────────────────────────────────────────────────

  Widget _buildStockNewsTab() {
    if (_newsFuture == null) {
      return Center(child: Text('اضغط على تبويب الأخبار لتحميلها'));
    }
    return FutureBuilder<dynamic>(
      future: _newsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: AppColors.primaryLight));
        }
        if (snapshot.hasError) {
          return Center(child: Text('خطأ: ${snapshot.error}', style: TextStyle(color: AppColors.danger)));
        }
        final raw = snapshot.data;
        List<dynamic> news = [];
        if (raw is List) {
          news = raw;
        } else if (raw is Map) {
          final listCandidate =
              raw['news'] ?? raw['data'] ?? raw['articles'] ?? raw['items'];
          if (listCandidate is List) {
            news = listCandidate;
          }
        }
        // Apply deduplication
        news = deduplicateNews(news);

        if (news.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.newspaper_outlined, size: 64, color: context.palette.textMuted),
                SizedBox(height: 16),
                Text('لا توجد أخبار متاحة لهذا السهم حالياً',
                    style: TextStyle(color: context.palette.textMuted)),
              ],
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: news.length,
          separatorBuilder: (_, __) => SizedBox(height: 8),
          itemBuilder: (context, index) {
            final item = news[index] is Map
                ? Map<String, dynamic>.from(news[index] as Map)
                : <String, dynamic>{};
            final title = item['title']?.toString() ??
                item['headline']?.toString() ??
                'خبر';
            final source = item['source']?.toString() ?? '';
            final rawDate = item['published_at']?.toString() ??
                item['date']?.toString() ??
                item['created_at']?.toString() ??
                '';
            final date = formatRelativeTimeArabic(rawDate);
            final summary = item['summary']?.toString() ??
                item['description']?.toString() ??
                '';

            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          color: context.palette.text,
                          fontSize: 13,
                          fontWeight: FontWeight.bold)),
                  if (summary.isNotEmpty) ...[
                    SizedBox(height: 4),
                    Text(summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: context.palette.textSecondary, fontSize: 11)),
                  ],
                  if (source.isNotEmpty || date.isNotEmpty) ...[
                    SizedBox(height: 6),
                    Row(
                      children: [
                        if (source.isNotEmpty)
                          Text(source,
                              style: TextStyle(fontSize: 10, color: AppColors.primaryLight)),
                        if (source.isNotEmpty && date.isNotEmpty)
                          Text(' • ', style: TextStyle(fontSize: 10, color: context.palette.textMuted)),
                        if (date.isNotEmpty)
                          Text(date,
                              style: TextStyle(fontSize: 10, color: context.palette.textMuted)),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLifecycleAndPlanTab() {
    return FutureBuilder<List<dynamic>>(
      future: Future.wait([
        api.getOpportunityLifecycle(widget.ticker),
        api.getLiquidityRadarTradePlan(ticker: widget.ticker),
      ]),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(color: AppColors.quantumEmerald),
          );
        }
        final lifecycle = snap.data != null
            ? snap.data![0] as OpportunityLifecycle
            : OpportunityLifecycle(
                available: false,
                ticker: widget.ticker,
                eventsTimeline: const [],
              );
        final tradePlan = snap.data != null
            ? snap.data![1] as Map<String, dynamic>
            : <String, dynamic>{};

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.palette.surfaceMuted,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'خطة التداول الرسمية (من المحرك)',
                    style: TextStyle(
                        color: context.palette.text,
                        fontWeight: FontWeight.bold,
                        fontSize: 15),
                  ),
                  SizedBox(height: 8),
                  if (tradePlan['reference_entry_price'] == null &&
                      tradePlan['target_1'] == null)
                    Text(
                      tradePlan['message']?.toString() ??
                          'لا توجد خطة تداول رسمية مفعلة حالياً لهذا السهم.',
                      style: TextStyle(color: context.palette.textMuted, fontSize: 12),
                    )
                  else ...[
                    _buildDataRow(
                      'الإشارة',
                      tradePlan['signal']?.toString() ?? '—',
                    ),
                    _buildDataRow(
                      'سعر الدخول المرجعي',
                      '${tradePlan['reference_entry_price'] ?? '—'}',
                    ),
                    _buildDataRow(
                      'الهدف الأول',
                      '${tradePlan['target_1'] ?? '—'}',
                    ),
                    _buildDataRow(
                      'الهدف الثاني',
                      '${tradePlan['target_2'] ?? '—'}',
                    ),
                    _buildDataRow(
                      'وقف الخسارة',
                      _formatStopLossWithValidation(
                        tradePlan['stop_loss'],
                        tradePlan['reference_entry_price'],
                        tradePlan['signal'],
                      ),
                    ),
                    _buildDataRow(
                      'العائد / المخاطرة',
                      '${tradePlan['risk_reward_to_target_1'] ?? '—'}',
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.palette.surfaceMuted,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'دورة حياة الفرصة',
                    style: TextStyle(
                        color: context.palette.text,
                        fontWeight: FontWeight.bold,
                        fontSize: 15),
                  ),
                  SizedBox(height: 8),
                  if (!lifecycle.available)
                    Text(
                      'لا تتوفر بيانات دورة حياة مسجلة لهذا السهم حالياً.',
                      style: TextStyle(color: context.palette.textMuted, fontSize: 12),
                    )
                  else ...[
                    _buildDataRow(
                      'مرحلة الاكتشاف',
                      lifecycle.discoveryState ?? '—',
                    ),
                    _buildDataRow(
                      'حالة الإشارة',
                      lifecycle.signalState ?? '—',
                    ),
                    if (lifecycle.eventsTimeline.isNotEmpty) ...[
                      SizedBox(height: 10),
                      Text(
                        'الخط الزمني للأحداث (Timeline)',
                        style: TextStyle(
                            color: AppColors.quantumGold,
                            fontWeight: FontWeight.bold,
                            fontSize: 13),
                      ),
                      SizedBox(height: 6),
                      ...lifecycle.eventsTimeline.take(15).map((ev) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.circle,
                                    size: 7, color: AppColors.quantumEmerald),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${ev['event_type'] ?? ev['to_state'] ?? ev['state'] ?? 'حدث'}'
                                    '${ev['created_at'] != null ? ' • ${ev['created_at']}' : ''}',
                                    style: TextStyle(
                                        color: context.palette.textSecondary, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          )),
                    ],
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatStopLossWithValidation(dynamic rawStopLoss, dynamic refPrice, dynamic action) {
    final double? referencePrice = _safeToDouble(refPrice);
    final double? stopLoss = resolveStopLossPrice(
      rawStopLoss: rawStopLoss,
      referencePrice: referencePrice,
      action: action?.toString(),
    );
    if (stopLoss == null) return '— (غير صالح)';
    return formatStopLoss(stopLoss: stopLoss, referencePrice: referencePrice) ?? '${stopLoss.toStringAsFixed(2)} ج.م';
  }

  double? _safeToDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v != null) return double.tryParse(v.toString());
    return null;
  }

  Widget _buildDataRow(String title, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title,
              style: TextStyle(color: context.palette.textSecondary, fontSize: 13)),
          Text(value,
              style: TextStyle(
                  color: context.palette.text,
                  fontWeight: FontWeight.bold,
                  fontSize: 13)),
        ],
      ),
    );
  }
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  _SliverTabBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: context.palette.surface,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) {
    return false;
  }
}
