// ============================================================================
// مساعد الاستثمار Flutter - Portfolio Types
// ============================================================================

import 'json_helpers.dart';

/// Removes duplicate [PortfolioPosition] entries that share the same non-empty
/// `id`, preserving the first occurrence and original ordering.
List<PortfolioPosition> dedupePositionsById(
    List<PortfolioPosition> positions) {
  final seen = <String>{};
  final result = <PortfolioPosition>[];
  for (final p in positions) {
    if (p.id.isNotEmpty) {
      if (!seen.add(p.id)) continue;
    }
    result.add(p);
  }
  return result;
}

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

  /// Weighted cost basis per share derived from [costBasis] and [shares].
  double get effectiveAvgCost => shares > 0 ? costBasis / shares : avgCost;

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

/// Aggregates multiple purchase lots of the same stock symbol into a single
/// logical position while preserving the individual [lots] so users can still
/// inspect or delete each entry.
class AggregatedPortfolioPosition {
  final String stockSymbol;
  final String? stockName;
  final String? sector;
  final int totalShares;
  final double totalCost;
  final double weightedAvgCost;
  final double? currentPrice;
  final String priceStatus;
  final double? marketValue;
  final double? unrealizedPnl;
  final double? unrealizedPnlPercent;
  final double? stopLoss;
  final double? targetPrice;
  final List<PortfolioPosition> lots;

  AggregatedPortfolioPosition({
    required this.stockSymbol,
    this.stockName,
    this.sector,
    required this.totalShares,
    required this.totalCost,
    required this.weightedAvgCost,
    this.currentPrice,
    this.priceStatus = 'unavailable',
    this.marketValue,
    this.unrealizedPnl,
    this.unrealizedPnlPercent,
    this.stopLoss,
    this.targetPrice,
    required this.lots,
  });

  int get lotCount => lots.length;
  bool get hasValidPrice => currentPrice != null && currentPrice! > 0;
}

/// Groups [positions] by `stockSymbol.toUpperCase()` and computes weighted
/// averages across all lots of the same symbol.
List<AggregatedPortfolioPosition> aggregateBySymbol(
    List<PortfolioPosition> positions) {
  final Map<String, List<PortfolioPosition>> grouped = {};
  for (final p in positions) {
    final key = p.stockSymbol.toUpperCase();
    grouped.putIfAbsent(key, () => []).add(p);
  }

  final result = <AggregatedPortfolioPosition>[];
  for (final entry in grouped.entries) {
    final lots = entry.value;
    final totalShares =
        lots.fold<int>(0, (sum, p) => sum + (p.shares > 0 ? p.shares : 0));
    final totalCost = lots.fold<double>(
        0, (sum, p) => sum + (p.costBasis > 0 ? p.costBasis : 0));
    final weightedAvgCost = totalShares > 0 ? totalCost / totalShares : 0.0;

    // Derive a representative current price (prefer real, then stale).
    double? currentPrice;
    String priceStatus = 'unavailable';
    for (final p in lots) {
      if (p.currentPrice != null && p.currentPrice! > 0) {
        if (p.priceStatus == 'real') {
          currentPrice = p.currentPrice;
          priceStatus = 'real';
          break;
        }
        if (currentPrice == null) {
          currentPrice = p.currentPrice;
          priceStatus = p.priceStatus;
        }
      }
    }

    final knownMarketValue = lots.fold<double?>(
      null,
      (prev, p) =>
          (p.marketValue != null) ? (prev ?? 0) + p.marketValue! : prev,
    );
    final marketValue = (currentPrice != null && totalShares > 0)
        ? (knownMarketValue ?? totalShares * currentPrice)
        : knownMarketValue;

    double? unrealizedPnl;
    double? unrealizedPnlPercent;
    if (currentPrice != null) {
      unrealizedPnl = (marketValue ?? 0) - totalCost;
      unrealizedPnlPercent =
          totalCost > 0 ? (unrealizedPnl / totalCost) * 100 : null;
    }

    final first = lots.first;
    final named = lots.firstWhere((p) => (p.stockName ?? '').isNotEmpty,
        orElse: () => first);
    final withSector = lots.firstWhere((p) => (p.sector ?? '').isNotEmpty,
        orElse: () => first);
    // Representative stop-loss / target: prefer a lot with a positive value.
    double? stopLoss;
    for (final p in lots) {
      if (p.stopLoss != null && p.stopLoss! > 0) {
        stopLoss = p.stopLoss;
        break;
      }
    }
    double? targetPrice;
    for (final p in lots) {
      if (p.targetPrice != null && p.targetPrice! > 0) {
        targetPrice = p.targetPrice;
        break;
      }
    }
    result.add(AggregatedPortfolioPosition(
      stockSymbol: first.stockSymbol,
      stockName: named.stockName,
      sector: withSector.sector,
      totalShares: totalShares,
      totalCost: totalCost,
      weightedAvgCost: weightedAvgCost,
      currentPrice: currentPrice,
      priceStatus: priceStatus,
      marketValue: marketValue,
      unrealizedPnl: unrealizedPnl,
      unrealizedPnlPercent: unrealizedPnlPercent,
      stopLoss: stopLoss,
      targetPrice: targetPrice,
      lots: lots,
    ));
  }
  return result;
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

    // Deduplicate by id so identical records can never appear twice.
    positionsList = dedupePositionsById(positionsList);
    allItemsList = dedupePositionsById(allItemsList);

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
