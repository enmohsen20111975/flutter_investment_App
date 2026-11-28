// ============================================================================
// مساعد الاستثمار Flutter - Stocks Screen
// FutureBuilder Powered Data Fetching & Market Classification
// ============================================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import '../theme/colors.dart';
import '../theme/app_palette.dart';
import '../api/client.dart';
import '../api/cache_manager.dart';
import '../models/types.dart';
import '../widgets/stock_logo.dart';
import '../widgets/market_badge.dart';
import 'stock_history_screen.dart';

class StocksScreen extends StatefulWidget {
  const StocksScreen({super.key, this.marketVersion = 0});

  final int marketVersion;

  @override
  State<StocksScreen> createState() => _StocksScreenState();
}

class _StocksScreenState extends State<StocksScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  Future<List<Stock>>? _stocksFuture;
  Future<Map<String, dynamic>?>? _movementFuture;

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _debouncedQuery = '';
  Timer? _debounceTimer;
  Timer? _cacheDebounce;
  StreamSubscription<String>? _cacheSubscription;
  bool _showMovers = true;
  String _activeMarket = 'EGX';
  String _movementFilter = 'gainers';

  @override
  void initState() {
    super.initState();
    _refreshData();
    _loadActiveMarketAndData();
    _cacheSubscription = ApiCacheManager.instance.updates.where((key) {
      return key.startsWith('stocks_') || key.startsWith('stock_movement_');
    }).listen((_) {
      _cacheDebounce?.cancel();
      _cacheDebounce = Timer(const Duration(milliseconds: 500), () {
        if (mounted) _refreshData();
      });
    });
  }

  @override
  void didUpdateWidget(covariant StocksScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.marketVersion != widget.marketVersion) {
      _loadActiveMarketAndData();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _debounceTimer?.cancel();
    _cacheDebounce?.cancel();
    _cacheSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadActiveMarketAndData() async {
    final prefs = await SharedPreferences.getInstance();
    final market = prefs.getString('active_market') ?? 'EGX';
    if (mounted && market != _activeMarket) {
      setState(() {
        _activeMarket = market;
        _refreshData();
      });
    }
  }

  void _refreshData() {
    setState(() {
      _stocksFuture = _fetchStocks(_debouncedQuery, _activeMarket);
      _movementFuture = _fetchMovement(_activeMarket);
    });
  }

  Future<List<Stock>> _fetchStocks([String? search, String? market]) async {
    final targetMarket = market ?? _activeMarket;
    final response =
        await api.getStocks(search: search ?? '', market: targetMarket);
    final rawStocks = response['stocks'];
    final list = (rawStocks is List)
        ? rawStocks
            .whereType<Map>()
            .map((e) => Stock.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <Stock>[];
    if (targetMarket == 'ALL') return list;
    return list.where((s) {
      final isNumeric = RegExp(r'^\d{4}$').hasMatch(s.ticker);
      if (targetMarket == 'EGX') {
        if (isNumeric) return false;
      } else if (targetMarket == 'TADAWUL') {
        if (!isNumeric) return false;
      }
      return true;
    }).toList();
  }

  Future<Map<String, dynamic>?> _fetchMovement([String? market]) async {
    try {
      final data = await api.getStockMovementClassification(market: market);
      final payload = Map<String, dynamic>.from(data as Map);
      final rawWrapper = payload['data'];
      final wrapper =
          rawWrapper is Map ? Map<String, dynamic>.from(rawWrapper) : null;
      if (wrapper != null && wrapper.isNotEmpty) return wrapper;
      if (payload.isNotEmpty) return payload;
      return await _fetchMovementFallback(market ?? 'EGX');
    } catch (e) {
      debugPrint('[Stocks] Movement classification error: $e');
      return await _fetchMovementFallback(market ?? 'EGX');
    }
  }

  Future<Map<String, dynamic>> _fetchMovementFallback(String market) async {
    try {
      final overview = await api.getMarketOverview(market);
      return {
        'gainers': (overview.topGainers ?? [])
            .map((s) => <String, dynamic>{
                  'ticker': s.ticker,
                  'price': s.currentPrice,
                  'change_percent': s.changePercent,
                })
            .toList(),
        'losers': (overview.topLosers ?? [])
            .map((s) => <String, dynamic>{
                  'ticker': s.ticker,
                  'price': s.currentPrice,
                  'change_percent': s.changePercent,
                })
            .toList(),
        'most_active': (overview.mostActive ?? [])
            .map((s) => <String, dynamic>{
                  'ticker': s.ticker,
                  'price': s.currentPrice,
                  'change_percent': s.changePercent,
                })
            .toList(),
      };
    } catch (e) {
      debugPrint('[Stocks] Movement fallback failed: $e');
      return {};
    }
  }

  String get _marketTitle {
    switch (_activeMarket) {
      case 'TADAWUL':
        return 'أسهم السعودية';
      case 'KSE':
        return 'أسهم الكويت';
      case 'QSE':
        return 'أسهم قطر';
      case 'DFM':
        return 'أسهم دبي';
      case 'ADX':
        return 'أسهم أبوظبي';
      case 'BSE':
        return 'أسهم البحرين';
      default:
        return 'الأسهم المصرية';
    }
  }

  void _onSearchChanged(String value) {
    _query = value;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _debouncedQuery = _query;
        _stocksFuture = _fetchStocks(_debouncedQuery, _activeMarket);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          backgroundColor: context.palette.surface,
          elevation: 0,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_marketTitle,
                  style: TextStyle(fontWeight: FontWeight.w800, color: context.palette.text)),
              SizedBox(width: 8),
              MarketBadgeWidget(marketCode: _activeMarket, height: 22, showCode: true),
            ],
          ),
          leading: IconButton(
              icon: Icon(Icons.arrow_back, color: context.palette.text),
              onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Search bar
            Container(
              padding: const EdgeInsets.all(12),
              color: context.palette.surface,
              child: TextField(
                controller: _searchCtrl,
                style: TextStyle(color: context.palette.text),
                decoration: InputDecoration(
                  hintText: 'ابحث عن سهم...',
                  hintStyle: TextStyle(color: context.palette.textMuted),
                  prefixIcon: Icon(Icons.search, size: 20, color: context.palette.textMuted),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, color: context.palette.textMuted),
                          onPressed: () {
                            _searchCtrl.clear();
                            _onSearchChanged('');
                          })
                      : null,
                  filled: true,
                  fillColor: context.palette.surfaceMuted,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: context.palette.border)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: context.palette.border)),
                ),
                onChanged: _onSearchChanged,
              ),
            ),
            // Movement toggle + filter
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: context.palette.surface,
              child: Row(children: [
                Expanded(
                  child: SegmentedButton<String>(
                    style: ButtonStyle(
                      backgroundColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.selected)) {
                          if (_movementFilter == 'gainers') return AppColors.success.withValues(alpha: 0.2);
                          if (_movementFilter == 'losers') return AppColors.danger.withValues(alpha: 0.2);
                          return AppColors.primary.withValues(alpha: 0.25);
                        }
                        return context.palette.surfaceMuted;
                      }),
                      foregroundColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.selected)) {
                          if (_movementFilter == 'gainers') return AppColors.success;
                          if (_movementFilter == 'losers') return AppColors.danger;
                          return AppColors.primaryLight;
                        }
                        return context.palette.textSecondary;
                      }),
                      side: WidgetStateProperty.all(
                        BorderSide(color: context.palette.border),
                      ),
                    ),
                    segments: const [
                      ButtonSegment(value: 'gainers', label: Text('المرتفعة', style: TextStyle(fontWeight: FontWeight.w600))),
                      ButtonSegment(value: 'losers', label: Text('المنخفضة', style: TextStyle(fontWeight: FontWeight.w600))),
                      ButtonSegment(
                          value: 'active', label: Text('الأكثر نشاطاً', style: TextStyle(fontWeight: FontWeight.w600))),
                    ],
                    selected: {_movementFilter},
                    onSelectionChanged: (val) {
                      setState(() => _movementFilter = val.first);
                    },
                  ),
                ),
                IconButton(
                  icon: Icon(
                      _showMovers ? Icons.visibility_off : Icons.visibility,
                      color: context.palette.textMuted),
                  onPressed: () => setState(() => _showMovers = !_showMovers),
                ),
              ]),
            ),
            // Content FutureBuilder
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () async => _refreshData(),
                child: CustomScrollView(
                  slivers: [
                    if (_showMovers) _buildMoversSliver(),
                    _buildStocksListSliver(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoversSliver() {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _movementFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: CircularProgressIndicator(
                    color: AppColors.primary, strokeWidth: 2),
              ),
            ),
          );
        }

        final data = snapshot.data ?? {};
        final gainers = (data['gainers'] as List?) ?? [];
        final losers = (data['losers'] as List?) ?? [];
        final active = (data['most_active'] as List?) ?? [];

        final movers = _movementFilter == 'gainers'
            ? gainers
            : _movementFilter == 'losers'
                ? losers
                : active;

        if (movers.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                _movementFilter == 'gainers'
                    ? 'لا توجد أسهم مرتفعة حالياً'
                    : _movementFilter == 'losers'
                        ? 'لا توجد أسهم منخفضة حالياً'
                        : 'لا توجد بيانات نشاط حالياً',
                style:
                    TextStyle(color: context.palette.textMuted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        return SliverToBoxAdapter(
          child: SizedBox(
            height: 140,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: movers.length,
              separatorBuilder: (_, __) => SizedBox(width: 8),
              itemBuilder: (_, i) {
                final m = movers[i] is Map ? movers[i] as Map : {};
                final ticker =
                    m['ticker']?.toString() ?? m['symbol']?.toString() ?? '';
                final price = double.tryParse(
                        (m['price'] ?? m['last'] ?? '0').toString()) ??
                    0;
                final change =
                    double.tryParse((m['change_percent'] ?? '0').toString()) ??
                        0;
                final isUp = change >= 0;
                return Container(
                  width: 120,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: context.palette.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      StockLogoWidget(ticker: ticker, size: 32, borderRadius: 8),
                      SizedBox(height: 6),
                      Text(ticker,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13, color: context.palette.text),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1),
                      SizedBox(height: 4),
                      Text(price.toStringAsFixed(2),
                          style: TextStyle(fontSize: 12, color: context.palette.textSecondary)),
                      SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: (isUp ? AppColors.success : AppColors.danger)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isUp ? Icons.arrow_upward : Icons.arrow_downward,
                              size: 10,
                              color: isUp ? AppColors.success : AppColors.danger,
                            ),
                            SizedBox(width: 4),
                            Text(
                              '${isUp ? '+' : ''}${change.toStringAsFixed(2)}%',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isUp ? AppColors.success : AppColors.danger),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildStocksListSliver() {
    return FutureBuilder<List<Stock>>(
      future: _stocksFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    Icon(Icons.error_outline,
                        size: 48, color: AppColors.danger),
                    SizedBox(height: 12),
                    Text('حدث خطأ في جلب بيانات الأسهم',
                        style: TextStyle(color: context.palette.textMuted)),
                    SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _refreshData,
                      child: Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final stocks = snapshot.data ?? [];
        if (stocks.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  _query.isEmpty
                      ? 'لا توجد أسهم متاحة'
                      : 'لا توجد نتائج لـ "$_query"',
                  style: TextStyle(color: context.palette.textMuted),
                ),
              ),
            ),
          );
        }

        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => _StockCard(stock: stocks[index]),
            childCount: stocks.length,
          ),
        );
      },
    );
  }
}

class _StockCard extends StatelessWidget {
  final Stock stock;
  const _StockCard({required this.stock});

  @override
  Widget build(BuildContext context) {
    final change = stock.priceChange ?? 0;
    final changePercent = stock.changePercent ?? 0;
    final isUp = change >= 0;
    final price = stock.currentPrice?.toStringAsFixed(2) ?? '0';
    return Container(
      margin: const EdgeInsets.only(bottom: 8, left: 12, right: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.palette.border),
      ),
      child: InkWell(
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => StockHistoryScreen(ticker: stock.ticker))),
        child: Row(children: [
          StockLogoWidget(
            ticker: stock.ticker,
            iconUrl: stock.iconUrl,
            sector: stock.sector,
            size: 40,
            borderRadius: 10,
          ),
          SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(stock.nameAr ?? stock.name ?? stock.ticker,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14, color: context.palette.text)),
                SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(stock.ticker,
                        style: TextStyle(
                            fontSize: 11, color: context.palette.textMuted)),
                    if (stock.sector != null && stock.sector!.isNotEmpty) ...[
                      SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primaryMuted,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.45),
                              width: 1),
                        ),
                        child: Text(
                          stock.sector!,
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryLight),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(price,
                style:
                    TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: context.palette.text)),
            if (changePercent != 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: (isUp ? AppColors.success : AppColors.danger)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                      color: (isUp ? AppColors.success : AppColors.danger)
                          .withValues(alpha: 0.45),
                      width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isUp ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 10,
                      color: isUp ? AppColors.success : AppColors.danger,
                    ),
                    SizedBox(width: 4),
                    Text(
                      '${isUp ? '+' : ''}${changePercent.toStringAsFixed(2)}%',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isUp ? AppColors.success : AppColors.danger),
                    ),
                  ],
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}
