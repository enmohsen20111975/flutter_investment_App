// ============================================================================
// مساعد الاستثمار Flutter - Portfolio Types
// ============================================================================

import 'json_helpers.dart';

class PortfolioPosition {
  final String id;
  final String? type; // stock, gold, certificate, fund
  final String stockSymbol;
  final String? stockName;
  final int shares;
  final double avgCost;
  final double? currentPrice;
  final String priceStatus; // 'real' | 'stale' | 'unavailable'
  final String? priceUpdatedAt;
  final double? marketValue;
  final double costBasis;
  final double? unrealizedPnl;
  final double? unrealizedPnlPercent;
  final String? sector;
  final String? status;
  final String? statusAr;
  final String? notes;
  final String? addedAt;
  final double? targetPrice;
  final double? target2;
  final double? target3;
  final double? stopLoss;

  PortfolioPosition({
    required this.id,
    this.type,
    required this.stockSymbol,
    this.stockName,
    required this.shares,
    required this.avgCost,
    this.currentPrice,
    this.priceStatus = 'unavailable',
    this.priceUpdatedAt,
    this.marketValue,
    required this.costBasis,
    this.unrealizedPnl,
    this.unrealizedPnlPercent,
    this.sector,
    this.status,
    this.statusAr,
    this.notes,
    this.addedAt,
    this.targetPrice,
    this.target2,
    this.target3,
    this.stopLoss,
  });

  String get ticker => stockSymbol;
  double get avgPrice => avgCost;
  int get quantity => shares;
  bool get hasValidPrice => currentPrice != null && currentPrice! > 0;

  factory PortfolioPosition.fromJson(Map<String, dynamic> json) {
    final ticker =
        (json['stock_ticker'] ?? json['stock_symbol'] ?? json['ticker'] ?? json['symbol'] ?? '')
            .toString();
    final quantity =
        parseInt(json['quantity'] ?? json['shares'] ?? json['weight_grams']) ?? 0;
    final avgBuyPrice =
        parseDouble(json['avg_buy_price'] ?? json['avg_cost'] ?? json['avg_price'] ?? json['purchase_price'] ?? json['purchase_price_per_gram']) ??
            0;
    final rawCurrentPrice = parseDouble(json['current_price']);
    final currentPrice = (rawCurrentPrice != null && rawCurrentPrice > 0) ? rawCurrentPrice : null;

    final rawStatus = json['price_status']?.toString();
    final priceStatus = rawStatus ??
        (currentPrice != null ? 'real' : 'unavailable');

    final costBasis = parseDouble(json['cost_basis'] ?? json['cost']) ?? (quantity * avgBuyPrice);
    final rawMarketValue = parseDouble(json['market_value'] ?? json['value']);
    final marketValue = currentPrice != null
        ? (rawMarketValue ?? (quantity * currentPrice))
        : null;
    final rawPnl = parseDouble(json['unrealized_pnl'] ?? json['pnl']);
    final unrealizedPnl = currentPrice != null
        ? (rawPnl ?? (marketValue! - costBasis))
        : null;
    final rawPnlPct = parseDouble(json['unrealized_pnl_percent'] ?? json['pnl_percent']);
    final unrealizedPnlPercent = (currentPrice != null && costBasis > 0)
        ? (rawPnlPct ?? ((unrealizedPnl! / costBasis) * 100))
        : null;

    return PortfolioPosition(
      id: json['id']?.toString() ?? '',
      type: (json['type'] ?? json['asset_type'])?.toString() ?? 'stock',
      stockSymbol: ticker,
      stockName: (json['stock_name'] ?? json['name'])?.toString() ?? ticker,
      shares: quantity,
      avgCost: avgBuyPrice,
      currentPrice: currentPrice,
      priceStatus: priceStatus,
      priceUpdatedAt: json['price_updated_at']?.toString(),
      marketValue: marketValue,
      costBasis: costBasis,
      unrealizedPnl: unrealizedPnl,
      unrealizedPnlPercent: unrealizedPnlPercent,
      sector: json['sector']?.toString(),
      status: json['status']?.toString(),
      statusAr: json['status_ar']?.toString(),
      notes: json['notes']?.toString(),
      addedAt: (json['added_at'] ?? json['created_at'])?.toString(),
      targetPrice: parseDouble(json['target_price']),
      target2: parseDouble(json['target2']),
      target3: parseDouble(json['target3']),
      stopLoss: parseDouble(json['stop_loss']),
    );
  }
}

class PortfolioSummary {
  final int totalPositions;
  final double totalCostBasis;
  final double? totalMarketValue;
  final double? knownMarketValue;
  final double? totalUnrealizedPnl;
  final double? totalUnrealizedPnlPercent;
  final bool hasIncompletePrices;
  final int? pricedCount;
  final int? stocksCount;
  final int? goldItems;
  final int? certificatesCount;
  final int? fundsCount;
  final int? winningPositions;
  final int? losingPositions;

  PortfolioSummary({
    required this.totalPositions,
    required this.totalCostBasis,
    this.totalMarketValue,
    this.knownMarketValue,
    this.totalUnrealizedPnl,
    this.totalUnrealizedPnlPercent,
    this.hasIncompletePrices = false,
    this.pricedCount,
    this.stocksCount,
    this.goldItems,
    this.certificatesCount,
    this.fundsCount,
    this.winningPositions,
    this.losingPositions,
  });

  factory PortfolioSummary.fromJson(Map<String, dynamic> json) {
    final hasIncomplete = parseBool(json['has_incomplete_prices']) ?? false;
    final rawTotalValue = parseDouble(json['total_market_value'] ?? json['total_value']);
    final rawPnl = parseDouble(json['total_unrealized_pnl'] ?? json['total_pnl']);
    final rawPnlPct = parseDouble(json['total_unrealized_pnl_percent'] ?? json['total_pnl_percent']);

    return PortfolioSummary(
      totalPositions: parseInt(json['total_positions'] ?? json['total_items'] ?? json['items_count']) ?? 0,
      totalCostBasis: parseDouble(json['total_cost_basis'] ?? json['total_invested'] ?? json['total_cost']) ?? 0,
      totalMarketValue: hasIncomplete ? null : rawTotalValue,
      knownMarketValue: parseDouble(json['known_market_value']) ?? rawTotalValue,
      totalUnrealizedPnl: hasIncomplete ? null : rawPnl,
      totalUnrealizedPnlPercent: hasIncomplete ? null : rawPnlPct,
      hasIncompletePrices: hasIncomplete,
      pricedCount: parseInt(json['priced_count']),
      stocksCount: parseInt(json['stocks_count']),
      goldItems: parseInt(json['gold_items']),
      certificatesCount: parseInt(json['certificates_count']),
      fundsCount: parseInt(json['funds_count']),
      winningPositions: parseInt(json['winning_positions']),
      losingPositions: parseInt(json['losing_positions']),
    );
  }
}

class PortfolioResponse {
  final bool success;
  final List<PortfolioPosition> positions;
  final List<PortfolioPosition>? items; // All assets including gold, certificates
  final PortfolioSummary? summary;
  final Map<String, List<PortfolioPosition>>? byType;

  PortfolioResponse({
    this.success = true,
    required this.positions,
    this.items,
    this.summary,
    this.byType,
  });

  factory PortfolioResponse.fromJson(Map<String, dynamic> json) {
    List<PortfolioPosition> positionsList = [];
    List<PortfolioPosition> allItemsList = [];

    final rawDataWrapper = json['data'];
    final dataWrapper = rawDataWrapper is Map ? Map<String, dynamic>.from(rawDataWrapper) : null;
    final Map<String, dynamic> actualData = dataWrapper ?? json;

    // FIX: API returns data.portfolio.items, not data.items directly
    // Check portfolio sub-object first, then fall back to direct keys
    final portfolioObj = actualData['portfolio'];
    final Map<String, dynamic> portfolioData = portfolioObj is Map
        ? Map<String, dynamic>.from(portfolioObj)
        : actualData;

    // Parse positions (stocks only — supports positions or holdings)
    final rawPositions = portfolioData['positions'] ?? portfolioData['holdings'] ?? actualData['positions'];
    if (rawPositions is List) {
      positionsList = rawPositions
          .map((e) => e is Map ? PortfolioPosition.fromJson(Map<String, dynamic>.from(e)) : null)
          .where((e) => e != null)
          .cast<PortfolioPosition>()
          .toList();
    }

    // Parse items (all assets) — check portfolio.items / portfolio.holdings first, then data.items
    final rawItems = portfolioData['items'] ?? portfolioData['holdings'] ?? actualData['items'];
    if (rawItems is List) {
      allItemsList = rawItems
          .map((e) => e is Map ? PortfolioPosition.fromJson(Map<String, dynamic>.from(e)) : null)
          .where((e) => e != null)
          .cast<PortfolioPosition>()
          .toList();
    }

    // If positions is empty but items has stocks, use items
    if (positionsList.isEmpty && allItemsList.isNotEmpty) {
      positionsList = allItemsList.where((p) => p.type == 'stock' || p.type == null).toList();
    }

    // Parse by_type if available
    Map<String, List<PortfolioPosition>>? byType;
    final rawByType = actualData['by_type'];
    if (rawByType is Map) {
      byType = {};
      for (final entry in rawByType.entries) {
        final val = entry.value;
        if (val is List) {
          byType[entry.key.toString()] = val
              .map((e) => e is Map ? PortfolioPosition.fromJson(Map<String, dynamic>.from(e)) : null)
              .where((e) => e != null)
              .cast<PortfolioPosition>()
              .toList();
        }
      }
    }

    final rawSummary = actualData['summary'] ??
        ((portfolioData['total_cost'] != null || portfolioData['items_count'] != null)
            ? portfolioData
            : null);
    return PortfolioResponse(
      success: parseBool(json['success']) ?? true,
      positions: positionsList,
      items: allItemsList.isNotEmpty ? allItemsList : null,
      summary: rawSummary is Map ? PortfolioSummary.fromJson(Map<String, dynamic>.from(rawSummary)) : null,
      byType: byType,
    );
  }
}
