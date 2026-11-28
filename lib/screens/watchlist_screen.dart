// ============================================================================
// مساعد الاستثمار Flutter - Quantum Watchlist Screen
// Optimistic UI Updates, SQLite Caching & Tier Limit Enforcement
// ============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../theme/app_palette.dart';
import '../api/client.dart';
import '../api/cache_manager.dart';
import '../models/types.dart';
import '../services/subscription_service.dart';
import '../widgets/upgrade_modal.dart';
import '../widgets/stock_logo.dart';
import 'stock_history_screen.dart';

class WatchlistScreen extends StatefulWidget {
  const WatchlistScreen({super.key});

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  late Future<WatchlistResponse> _watchlistFuture =
      GLMApiClient.instance.getWatchlistEnhanced();
  final TextEditingController _searchController = TextEditingController();
  StreamSubscription<String>? _cacheSubscription;
  Timer? _cacheDebounce;

  @override
  void initState() {
    super.initState();
    _refreshWatchlist();
    _cacheSubscription = ApiCacheManager.instance.updates.where((key) {
      return key == 'watchlist_enhanced' || key == 'user_watchlist_data';
    }).listen((_) {
      _cacheDebounce?.cancel();
      _cacheDebounce = Timer(const Duration(milliseconds: 500), () {
        if (mounted) _refreshWatchlist();
      });
    });
  }

  @override
  void dispose() {
    _cacheDebounce?.cancel();
    _cacheSubscription?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _refreshWatchlist() {
    setState(() {
      _watchlistFuture = GLMApiClient.instance.getWatchlistEnhanced();
    });
  }

  Future<void> _addItem(String ticker, int currentCount) async {
    if (ticker.trim().isEmpty) return;
    final canAdd = SubscriptionService.instance.canAddToWatchlist(currentCount);
    if (!canAdd) {
      UpgradeModal.show(
        context,
        feature: 'watchlist_unlimited',
        reason: 'إضافة أكثر من 3 أسهم في قائمة المتابعة الفردية',
      );
      return;
    }

    try {
      await GLMApiClient.instance
          .addToWatchlist({'ticker': ticker.toUpperCase()});
      _refreshWatchlist();
    } catch (e) {
      debugPrint('[Watchlist] Add failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('فشل إضافة السهم: $e'),
              backgroundColor: AppColors.quantumCrimson),
        );
      }
    }
  }

  Future<void> _removeItem(String id, String ticker) async {
    try {
      await GLMApiClient.instance.removeFromWatchlist(id);
      _refreshWatchlist();
    } catch (e) {
      debugPrint('[Watchlist] Remove failed: $e');
    }
  }

  void _showAddDialog(int currentCount) {
    _searchController.clear();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.palette.surfaceMuted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.palette.border),
        ),
        title: Text('إضافة سهم للمتابعة',
            style: TextStyle(color: context.palette.text)),
        content: TextField(
          controller: _searchController,
          style: TextStyle(color: context.palette.text),
          decoration: InputDecoration(
            hintText: 'رمز السهم (مثال: COMI, GBCO)',
            hintStyle: TextStyle(color: context.palette.textMuted),
            filled: true,
            fillColor: context.palette.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: context.palette.border),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء',
                style: TextStyle(color: context.palette.text.withValues(alpha: 0.5))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.quantumEmerald,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              final ticker = _searchController.text.trim();
              Navigator.pop(context);
              if (ticker.isNotEmpty) {
                _addItem(ticker, currentCount);
              }
            },
            child: Text('إضافة'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // i18n helper
    return FutureBuilder<WatchlistResponse>(
      future: _watchlistFuture,
      builder: (context, snapshot) {
        final items = snapshot.data?.items ?? [];

        return Scaffold(
          backgroundColor: context.palette.background,
          appBar: AppBar(
            backgroundColor: context.palette.surface,
            elevation: 0,
            title: Text('قائمة المتابعة',
                style: TextStyle(
                    color: context.palette.text, fontWeight: FontWeight.bold)),
            actions: [
              IconButton(
                icon: Icon(Icons.add_circle_outline,
                    color: AppColors.quantumEmerald, size: 28),
                onPressed: () => _showAddDialog(items.length),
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
                    Text('حدث خطأ في تحميل قائمة المتابعة',
                        style: TextStyle(color: context.palette.textSecondary)),
                    SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.quantumEmerald,
                          foregroundColor: Colors.black),
                      onPressed: _refreshWatchlist,
                      child: Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              color: AppColors.quantumEmerald,
              backgroundColor: context.palette.surfaceMuted,
              onRefresh: () async => _refreshWatchlist(),
              child: items.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.star_border_purple500_outlined,
                              size: 64,
                              color: AppColors.quantumGold.withValues(alpha: 0.5)),
                          SizedBox(height: 16),
                          Text('قائمة المتابعة فارغة حالياً',
                              style: TextStyle(
                                  color: context.palette.textSecondary, fontSize: 16)),
                          SizedBox(height: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.quantumEmerald,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20)),
                            ),
                            icon: Icon(Icons.add),
                            label: Text('إضافة أسهم قائمة المتابعة'),
                            onPressed: () => _showAddDialog(0),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final ticker = item.ticker;
                        final name = item.nameAr ?? item.name ?? ticker;
                        final price = item.currentPrice ?? 0.0;
                        final change =
                            item.changePercent ?? item.priceChange ?? 0.0;
                        final bool isUp = change >= 0;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10.0),
                          child: Dismissible(
                            key: Key(item.id),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.only(left: 20),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.quantumCrimson.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child:
                                  Icon(Icons.delete, color: context.palette.text),
                            ),
                            onDismissed: (_) => _removeItem(item.id, ticker),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          StockHistoryScreen(ticker: ticker),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: context.palette.surfaceMuted,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: context.palette.border),
                                  ),
                                  child: Row(
                                    children: [
                                      StockLogoWidget(
                                        ticker: ticker,
                                        sector: item.sector,
                                        iconUrl: item.iconUrl,
                                        size: 44,
                                        borderRadius: 10,
                                      ),
                                      SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(name,
                                                style: TextStyle(
                                                    color: context.palette.text,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14)),
                                            SizedBox(height: 2),
                                            Text(ticker,
                                                style: TextStyle(
                                                    color: context.palette.text
                                                        .withValues(alpha: 0.5),
                                                    fontSize: 11)),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text('$price ج.م',
                                              style: TextStyle(
                                                  color: context.palette.text,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14)),
                                          SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: (isUp
                                                      ? AppColors.quantumEmerald
                                                      : AppColors
                                                          .quantumCrimson)
                                                  .withValues(alpha: 0.2),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '${isUp ? '+' : ''}${change.toStringAsFixed(2)}%',
                                              style: TextStyle(
                                                color: isUp
                                                    ? AppColors.quantumEmerald
                                                    : AppColors.quantumCrimson,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            );
          }(),
        );
      },
    );
  }
}
