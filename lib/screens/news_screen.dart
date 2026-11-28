// ============================================================================
// مساعد الاستثمار Flutter - Quantum News & Disclosures Screen
// Economic News & Company Disclosures with Filters & Offline Support
// ============================================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/official_links.dart';
import '../core/news_utils.dart';
import '../theme/colors.dart';
import '../theme/app_palette.dart';
import '../api/client.dart';
import '../models/types.dart';
import '../models/disclosure.dart';
import 'stock_history_screen.dart';

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Future<List<dynamic>> _newsFuture;
  late Future<List<CompanyDisclosure>> _disclosuresFuture;
  String _selectedCategory = 'الكل';
  String _activeMarket = 'EGX';

  final List<String> _categories = ['الكل', 'البورصة المصرية', 'الاقتصاد الكلي', 'الذهب والعملات'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    // Assign futures synchronously so the first build never hits a
    // LateInitializationError while we wait for SharedPreferences.
    _newsFuture = GLMApiClient.instance.getLatestNews(market: _activeMarket);
    _disclosuresFuture = GLMApiClient.instance.getCompanyDisclosures(_activeMarket);
    _loadActiveMarket();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadActiveMarket() async {
    final prefs = await SharedPreferences.getInstance();
    final market = prefs.getString('active_market') ?? 'EGX';
    if (!mounted || market == _activeMarket) return;
    setState(() {
      _activeMarket = market;
      _newsFuture = GLMApiClient.instance.getLatestNews(market: _activeMarket);
      _disclosuresFuture = GLMApiClient.instance.getCompanyDisclosures(_activeMarket);
    });
  }

  void _refreshData() {
    setState(() {
      _newsFuture = GLMApiClient.instance.getLatestNews(market: _activeMarket);
      _disclosuresFuture = GLMApiClient.instance.getCompanyDisclosures(_activeMarket);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        title: Text('الأخبار والإفصاحات', style: TextStyle(color: context.palette.text, fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.quantumEmerald,
          labelColor: AppColors.quantumEmerald,
          unselectedLabelColor: context.palette.textMuted,
          labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          tabs: const [
            Tab(text: 'الأخبار الاقتصادية 📰'),
            Tab(text: 'إفصاحات الشركات 📜'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildNewsTab(),
          _buildDisclosuresTab(),
        ],
      ),
    );
  }

  Widget _buildNewsTab() {
    return FutureBuilder<List<dynamic>>(
      future: _newsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: AppColors.quantumEmerald));
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 48, color: AppColors.quantumCrimson),
                SizedBox(height: 12),
                Text('حدث خطأ في جلب الأخبار', style: TextStyle(color: context.palette.textSecondary)),
                SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.quantumEmerald, foregroundColor: Colors.black),
                  onPressed: _refreshData,
                  child: Text('إعادة المحاولة'),
                ),
              ],
            ),
          );
        }

        final rawNewsList = snapshot.data ?? [];
        final filteredNews = _selectedCategory == 'الكل'
            ? rawNewsList
            : rawNewsList.where((item) => newsMatchesCategory(item, _selectedCategory)).toList();

        return RefreshIndicator(
          color: AppColors.quantumEmerald,
          backgroundColor: context.palette.surfaceMuted,
          onRefresh: () async => _refreshData(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Filter chips
              SizedBox(
                height: 38,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final isSelected = cat == _selectedCategory;
                    return Padding(
                      padding: const EdgeInsets.only(left: 8.0),
                      child: FilterChip(
                        label: Text(cat),
                        selected: isSelected,
                        onSelected: (val) {
                          setState(() => _selectedCategory = cat);
                        },
                        selectedColor: AppColors.quantumEmerald,
                        backgroundColor: context.palette.surfaceMuted,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.black : context.palette.textSecondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: isSelected ? AppColors.quantumEmerald : context.palette.border,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              SizedBox(height: 16),

              if (filteredNews.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(40),
                    child: Text('لا توجد أخبار حديثة حالياً', style: TextStyle(color: context.palette.text.withValues(alpha: 0.5))),
                  ),
                )
              else
                ...filteredNews.map((item) {
                  final title = item['title'] ?? item['headline'] ?? 'خبر اقتصادي عاجل';
                  final source = item['source'] ?? 'البورصة المصرية';
                  final rawTime = item['published_at'] ?? item['time'] ?? item['created_at'] ?? item['date'] ?? '';
                  final time = formatRelativeTimeArabic(rawTime);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: context.palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.quantumEmerald.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(source, style: TextStyle(color: AppColors.quantumEmerald, fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                            Text(time, style: TextStyle(color: context.palette.textMuted, fontSize: 11)),
                            IconButton(
                              icon: Icon(Icons.share_rounded, size: 18),
                              color: context.palette.textSecondary,
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: 'مشاركة',
                              onPressed: () {
                                final summary = (item['summary'] ??
                                        item['description'] ??
                                        item['content'] ??
                                        '')
                                    .toString();
                                OfficialLinks.showQuickShareModal(
                                  context,
                                  title: title.toString(),
                                  body: summary.isNotEmpty
                                      ? summary
                                      : 'خبر اقتصادي عاجل',
                                );
                              },
                            ),
                          ],
                        ),
                        SizedBox(height: 10),
                        Text(title, style: TextStyle(color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14, height: 1.4)),
                      ],
                    ),
                  );
                }).toList(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDisclosuresTab() {
    return FutureBuilder<List<CompanyDisclosure>>(
      future: _disclosuresFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: AppColors.quantumEmerald));
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 48, color: AppColors.quantumCrimson),
                SizedBox(height: 12),
                Text('حدث خطأ في جلب الإفصاحات', style: TextStyle(color: context.palette.textSecondary)),
                SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.quantumEmerald, foregroundColor: Colors.black),
                  onPressed: _refreshData,
                  child: Text('إعادة المحاولة'),
                ),
              ],
            ),
          );
        }

        final rawDisclosures = snapshot.data ?? [];
        final disclosures = deduplicateDisclosures(rawDisclosures);

        return RefreshIndicator(
          color: AppColors.quantumEmerald,
          backgroundColor: context.palette.surfaceMuted,
          onRefresh: () async => _refreshData(),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: disclosures.isEmpty ? 1 : disclosures.length,
            itemBuilder: (context, index) {
              if (disclosures.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(40),
                    child: Text('لا توجد إفصاحات شركات مسجلة', style: TextStyle(color: context.palette.text.withValues(alpha: 0.5))),
                  ),
                );
              }
              final item = disclosures[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.palette.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => StockHistoryScreen(ticker: item.symbol),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.quantumGold.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.quantumGold.withValues(alpha: 0.4)),
                            ),
                            child: Text(
                              item.symbol,
                              style: TextStyle(color: AppColors.quantumGold, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                        ),
                        Text(
                          '${item.date.day}/${item.date.month}/${item.date.year}',
                          style: TextStyle(color: context.palette.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                    SizedBox(height: 10),
                    Text(item.title, style: TextStyle(color: context.palette.text, fontWeight: FontWeight.bold, fontSize: 14)),
                    if (item.summary != null) ...[
                      SizedBox(height: 6),
                      Text(item.summary!, style: TextStyle(color: context.palette.textSecondary, fontSize: 12, height: 1.3)),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}