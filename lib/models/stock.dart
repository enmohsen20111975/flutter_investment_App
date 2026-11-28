// ============================================================================
// مساعد الاستثمار Flutter - Stock Types
// ============================================================================

import 'json_helpers.dart';

// Stock
class Stock {
  final String ticker;
  final String? name;
  final String? nameAr;
  final String? sector;
  final String? industry;
  final String? iconUrl;
  final double? currentPrice;
  final double? previousClose;
  final double? openPrice;
  final double? highPrice;
  final double? lowPrice;
  final double? priceChange;
  final double? changePercent;
  final int? volume;
  final double? marketCap;
  final double? peRatio;
  final double? pbRatio;
  final double? dividendYield;
  final double? rsi;
  final double? ma50;
  final double? ma200;
  final double? supportLevel;
  final double? resistanceLevel;
  final bool? egx30Member;
  final bool? egx70Member;
  final bool? egx100Member;
  final String? lastUpdate;

  Stock({
    required this.ticker,
    this.name, this.nameAr, this.sector, this.industry,
    this.iconUrl,
    this.currentPrice, this.previousClose, this.openPrice,
    this.highPrice, this.lowPrice, this.priceChange,
    this.changePercent, this.volume, this.marketCap,
    this.peRatio, this.pbRatio, this.dividendYield,
    this.rsi, this.ma50, this.ma200,
    this.supportLevel, this.resistanceLevel,
    this.egx30Member, this.egx70Member, this.egx100Member,
    this.lastUpdate,
  });

  factory Stock.fromJson(Map<String, dynamic> json) => Stock(
        ticker: json['ticker'] ?? json['symbol'] ?? '',
        name: json['name'],
        nameAr: json['name_ar'],
        sector: json['sector'],
        industry: json['industry'],
        iconUrl: json['icon_url'] ?? json['logo_url'] ?? json['icon'],
        currentPrice: parseDouble(json['current_price'] ?? json['price']),
        previousClose: parseDouble(json['previous_close']),
        openPrice: parseDouble(json['open_price'] ?? json['open']),
        highPrice: parseDouble(json['high_price'] ?? json['high']),
        lowPrice: parseDouble(json['low_price'] ?? json['low']),
        priceChange: parseDouble(json['price_change'] ?? json['change']),
        changePercent: parseDouble(json['change_percent'] ?? json['change_percent']),
        volume: parseInt(json['volume']),
        marketCap: parseDouble(json['market_cap']),
        peRatio: parseDouble(json['pe_ratio']),
        pbRatio: parseDouble(json['pb_ratio']),
        dividendYield: parseDouble(json['dividend_yield']),
        rsi: parseDouble(json['rsi']),
        ma50: parseDouble(json['ma_50']),
        ma200: parseDouble(json['ma_200']),
        supportLevel: parseDouble(json['support_level']),
        resistanceLevel: parseDouble(json['resistance_level']),
        egx30Member: parseBool(json['egx30_member']),
        egx70Member: parseBool(json['egx70_member']),
        egx100Member: parseBool(json['egx100_member']),
        lastUpdate: json['last_update'] ?? json['last_updated'],
      );
}

// Stock History
class StockHistory {
  final String date;
  final double? open;
  final double? high;
  final double? low;
  final double? close;
  final int? volume;
  final double? rsi;
  
  StockHistory({required this.date, this.open, this.high, this.low, this.close, this.volume, this.rsi});
  
  factory StockHistory.fromJson(Map<String, dynamic> json) => StockHistory(
        date: json['date'] ?? '',
        open: parseDouble(json['open']),
        high: parseDouble(json['high']),
        low: parseDouble(json['low']),
        close: parseDouble(json['close']),
        volume: parseInt(json['volume']),
        rsi: parseDouble(json['rsi']),
      );
}

class StockHistorySummary {
  final double? highest;
  final double? lowest;
  final double? avgPrice;
  final double? changePercent;
  final int? totalVolume;
  final double? startPrice;
  final double? endPrice;
  
  StockHistorySummary({this.highest, this.lowest, this.avgPrice, this.changePercent, this.totalVolume, this.startPrice, this.endPrice});
  
  factory StockHistorySummary.fromJson(Map<String, dynamic> json) => StockHistorySummary(
        highest: parseDouble(json['highest']),
        lowest: parseDouble(json['lowest']),
        avgPrice: parseDouble(json['avg_price']),
        changePercent: parseDouble(json['change_percent']),
        totalVolume: parseInt(json['total_volume']),
        startPrice: parseDouble(json['start_price']),
        endPrice: parseDouble(json['end_price']),
      );
}

class StockHistoryResponse {
  final bool success;
  final String ticker;
  final List<StockHistory> data;
  final StockHistorySummary? summary;
  
  StockHistoryResponse({this.success = true, this.ticker = '', this.data = const [], this.summary});
  
  factory StockHistoryResponse.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    final listData = rawData is List ? rawData : [];
    final historyList = listData
        .map((e) => e is Map ? StockHistory.fromJson(Map<String, dynamic>.from(e)) : null)
        .where((e) => e != null)
        .cast<StockHistory>()
        .toList();

    final rawSummary = json['summary'];
    final summary = rawSummary is Map ? StockHistorySummary.fromJson(Map<String, dynamic>.from(rawSummary)) : null;

    return StockHistoryResponse(
      success: parseBool(json['success']) ?? true,
      ticker: parseString(json['ticker']) ?? '',
      data: historyList,
      summary: summary,
    );
  }
}