// ============================================================================
// مساعد الاستثمار Flutter - Intelligence Models
// Models matching the actual JSON from web API endpoints
// ============================================================================

import 'json_helpers.dart';

/// Response for GET /api/public/daily-market-intelligence
class DailyMarketIntelligence {
  final bool success;
  final DailyMarketIntelligenceData? data;
  final List<String> availableDates;
  final String? requestedDate;
  final String dataSource;
  final Map<String, dynamic>? dbProbe;

  DailyMarketIntelligence({
    required this.success,
    this.data,
    required this.availableDates,
    this.requestedDate,
    required this.dataSource,
    this.dbProbe,
  });

  factory DailyMarketIntelligence.fromJson(Map<String, dynamic> json) {
    return DailyMarketIntelligence(
      success: parseBool(json['success']) ?? false,
      data: json['data'] is Map
          ? DailyMarketIntelligenceData.fromJson(
              Map<String, dynamic>.from(json['data'] as Map))
          : null,
      availableDates: (json['available_dates'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      requestedDate: json['requested_date']?.toString(),
      dataSource: (json['data_source'] ?? 'unknown').toString(),
      dbProbe: json['db_probe'] is Map
          ? Map<String, dynamic>.from(json['db_probe'] as Map)
          : null,
    );
  }

  factory DailyMarketIntelligence.unavailable() {
    return DailyMarketIntelligence(
      success: false,
      data: null,
      availableDates: [],
      requestedDate: null,
      dataSource: 'unavailable',
      dbProbe: null,
    );
  }
}

class DailyMarketIntelligenceData {
  final Map<String, dynamic>? meta;
  final List<CorporateAction> corporateActions;
  final List<Rumor> rumors;

  DailyMarketIntelligenceData({
    this.meta,
    required this.corporateActions,
    required this.rumors,
  });

  factory DailyMarketIntelligenceData.fromJson(Map<String, dynamic> json) {
    final rawActions = json['corporate_actions'] as List?;
    final rawRumors = json['rumors'] as List?;

    return DailyMarketIntelligenceData(
      meta: json['meta'] is Map
          ? Map<String, dynamic>.from(json['meta'] as Map)
          : null,
      corporateActions: rawActions?.whereType<Map>().map((e) =>
          CorporateAction.fromJson(Map<String, dynamic>.from(e))).toList() ?? [],
      rumors: rawRumors?.whereType<Map>().map((e) =>
          Rumor.fromJson(Map<String, dynamic>.from(e))).toList() ?? [],
    );
  }
}

class CorporateAction {
  final String? ticker;
  final String? symbol;
  final String? actionType;
  final String? companyNameAr;
  final String? companyNameEn;
  final String? detailsAr;
  final String? detailsEn;
  final String? date;
  final String? market;
  final Map<String, dynamic>? raw;

  CorporateAction({
    this.ticker,
    this.symbol,
    this.actionType,
    this.companyNameAr,
    this.companyNameEn,
    this.detailsAr,
    this.detailsEn,
    this.date,
    this.market,
    this.raw,
  });

  factory CorporateAction.fromJson(Map<String, dynamic> json) {
    final rawMap = Map<String, dynamic>.from(json);
    return CorporateAction(
      ticker: json['ticker']?.toString(),
      symbol: json['symbol']?.toString(),
      actionType: json['action_type']?.toString(),
      companyNameAr: json['company_name_ar']?.toString(),
      companyNameEn: json['company_name_en']?.toString(),
      detailsAr: json['details_ar']?.toString(),
      detailsEn: json['details_en']?.toString(),
      date: json['date']?.toString(),
      market: json['market']?.toString(),
      raw: rawMap,
    );
  }
}

class Rumor {
  final String? rumorType;
  final String? rumorStrength;
  final String? entity;
  final String? rumorTextAr;
  final String? rumorTextEn;
  final String? source;
  final String? date;
  final String? market;
  final Map<String, dynamic>? raw;

  Rumor({
    this.rumorType,
    this.rumorStrength,
    this.entity,
    this.rumorTextAr,
    this.rumorTextEn,
    this.source,
    this.date,
    this.market,
    this.raw,
  });

  factory Rumor.fromJson(Map<String, dynamic> json) {
    final rawMap = Map<String, dynamic>.from(json);
    return Rumor(
      rumorType: json['rumor_type']?.toString(),
      rumorStrength: json['rumor_strength']?.toString(),
      entity: json['entity']?.toString(),
      rumorTextAr: json['rumor_text_ar']?.toString(),
      rumorTextEn: json['rumor_text_en']?.toString(),
      source: json['source']?.toString(),
      date: json['date']?.toString(),
      market: json['market']?.toString(),
      raw: rawMap,
    );
  }
}

/// Response for GET /api/public/daily-global-intelligence
class DailyGlobalIntelligence {
  final bool success;
  final DailyGlobalIntelligenceData? data;
  final List<String> availableDates;
  final String? requestedDate;
  final String dataSource;
  final Map<String, dynamic>? dbProbe;

  DailyGlobalIntelligence({
    required this.success,
    this.data,
    required this.availableDates,
    this.requestedDate,
    required this.dataSource,
    this.dbProbe,
  });

  factory DailyGlobalIntelligence.fromJson(Map<String, dynamic> json) {
    return DailyGlobalIntelligence(
      success: parseBool(json['success']) ?? false,
      data: json['data'] is Map
          ? DailyGlobalIntelligenceData.fromJson(
              Map<String, dynamic>.from(json['data'] as Map))
          : null,
      availableDates: (json['available_dates'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      requestedDate: json['requested_date']?.toString(),
      dataSource: (json['data_source'] ?? 'unknown').toString(),
      dbProbe: json['db_probe'] is Map
          ? Map<String, dynamic>.from(json['db_probe'] as Map)
          : null,
    );
  }

  factory DailyGlobalIntelligence.unavailable() {
    return DailyGlobalIntelligence(
      success: false,
      data: null,
      availableDates: [],
      requestedDate: null,
      dataSource: 'unavailable',
      dbProbe: null,
    );
  }
}

class DailyGlobalIntelligenceData {
  final Map<String, dynamic>? meta;
  final Map<String, dynamic>? globalIndicators;
  final List<dynamic> commodities;
  final Map<String, dynamic>? crossMarketRelationships;
  final List<dynamic> commoditySectorLinks;
  final Map<String, dynamic>? globalRiskAssessment;
  final Map<String, dynamic>? dataQuality;
  final Map<String, dynamic>? selectedMarket;
  final String? selectedMarketCode;

  DailyGlobalIntelligenceData({
    this.meta,
    this.globalIndicators,
    required this.commodities,
    this.crossMarketRelationships,
    required this.commoditySectorLinks,
    this.globalRiskAssessment,
    this.dataQuality,
    this.selectedMarket,
    this.selectedMarketCode,
  });

  factory DailyGlobalIntelligenceData.fromJson(Map<String, dynamic> json) {
    return DailyGlobalIntelligenceData(
      meta: json['meta'] is Map
          ? Map<String, dynamic>.from(json['meta'] as Map)
          : null,
      globalIndicators: json['global_indicators'] is Map
          ? Map<String, dynamic>.from(json['global_indicators'] as Map)
          : null,
      commodities: (json['commodities'] as List?) ?? [],
      crossMarketRelationships: json['cross_market_relationships'] is Map
          ? Map<String, dynamic>.from(json['cross_market_relationships'] as Map)
          : null,
      commoditySectorLinks: (json['commodity_sector_links'] as List?) ?? [],
      globalRiskAssessment: json['global_risk_assessment'] is Map
          ? Map<String, dynamic>.from(json['global_risk_assessment'] as Map)
          : null,
      dataQuality: json['data_quality'] is Map
          ? Map<String, dynamic>.from(json['data_quality'] as Map)
          : null,
      selectedMarket: json['selected_market'] is Map
          ? Map<String, dynamic>.from(json['selected_market'] as Map)
          : null,
      selectedMarketCode: json['selected_market_code']?.toString(),
    );
  }
}

/// Response for GET /api/public/daily-investor-flows
class DailyInvestorFlows {
  final bool success;
  final DailyInvestorFlowsData? data;
  final List<String> availableDates;
  final String? requestedDate;
  final String dataSource;
  final Map<String, dynamic>? dbProbe;

  DailyInvestorFlows({
    required this.success,
    this.data,
    required this.availableDates,
    this.requestedDate,
    required this.dataSource,
    this.dbProbe,
  });

  factory DailyInvestorFlows.fromJson(Map<String, dynamic> json) {
    return DailyInvestorFlows(
      success: parseBool(json['success']) ?? false,
      data: json['data'] is Map
          ? DailyInvestorFlowsData.fromJson(
              Map<String, dynamic>.from(json['data'] as Map))
          : null,
      availableDates: (json['available_dates'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      requestedDate: json['requested_date']?.toString(),
      dataSource: (json['data_source'] ?? 'unknown').toString(),
      dbProbe: json['db_probe'] is Map
          ? Map<String, dynamic>.from(json['db_probe'] as Map)
          : null,
    );
  }

  factory DailyInvestorFlows.unavailable() {
    return DailyInvestorFlows(
      success: false,
      data: null,
      availableDates: [],
      requestedDate: null,
      dataSource: 'unavailable',
      dbProbe: null,
    );
  }
}

class DailyInvestorFlowsData {
  final Map<String, dynamic>? meta;
  final Map<String, dynamic>? markets;
  final Map<String, dynamic>? market;
  final String? marketCode;

  DailyInvestorFlowsData({
    this.meta,
    this.markets,
    this.market,
    this.marketCode,
  });

  factory DailyInvestorFlowsData.fromJson(Map<String, dynamic> json) {
    return DailyInvestorFlowsData(
      meta: json['meta'] is Map
          ? Map<String, dynamic>.from(json['meta'] as Map)
          : null,
      markets: json['markets'] is Map
          ? Map<String, dynamic>.from(json['markets'] as Map)
          : null,
      market: json['market'] is Map
          ? Map<String, dynamic>.from(json['market'] as Map)
          : null,
      marketCode: json['market_code']?.toString(),
    );
  }
}

/// Response for GET /api/market/cross-asset-macro (proxies to Python backend)
class CrossAssetMacro {
  final bool success;
  final String? market;
  final String? indexSymbol;
  final String? currency;
  final int? days;
  final String? dateFrom;
  final String? dateTo;
  final List<CrossAssetSeriesPoint> series;
  final Map<String, dynamic>? realPurchasingPower;
  final Map<String, dynamic>? goldFairValueGap;
  final Map<String, dynamic>? measuredCorrelations;
  final Map<String, dynamic>? raw;

  CrossAssetMacro({
    required this.success,
    this.market,
    this.indexSymbol,
    this.currency,
    this.days,
    this.dateFrom,
    this.dateTo,
    required this.series,
    this.realPurchasingPower,
    this.goldFairValueGap,
    this.measuredCorrelations,
    this.raw,
  });

  factory CrossAssetMacro.fromJson(Map<String, dynamic> json) {
    final rawMap = Map<String, dynamic>.from(json);
    final rawSeries = json['series'] as List?;
    return CrossAssetMacro(
      success: parseBool(json['success']) ?? true,
      market: json['market']?.toString(),
      indexSymbol: json['index_symbol']?.toString(),
      currency: json['currency']?.toString(),
      days: parseInt(json['days']),
      dateFrom: json['date_from']?.toString(),
      dateTo: json['date_to']?.toString(),
      series: rawSeries?.whereType<Map>().map((e) =>
          CrossAssetSeriesPoint.fromJson(Map<String, dynamic>.from(e))).toList() ?? [],
      realPurchasingPower: json['real_purchasing_power'] is Map
          ? Map<String, dynamic>.from(json['real_purchasing_power'] as Map)
          : null,
      goldFairValueGap: json['gold_fair_value_gap'] is Map
          ? Map<String, dynamic>.from(json['gold_fair_value_gap'] as Map)
          : null,
      measuredCorrelations: json['measured_correlations'] is Map
          ? Map<String, dynamic>.from(json['measured_correlations'] as Map)
          : null,
      raw: rawMap,
    );
  }

  factory CrossAssetMacro.unavailable() {
    return CrossAssetMacro(
      success: false,
      market: null,
      indexSymbol: null,
      currency: null,
      days: null,
      dateFrom: null,
      dateTo: null,
      series: [],
      realPurchasingPower: null,
      goldFairValueGap: null,
      measuredCorrelations: null,
      raw: null,
    );
  }
}

class CrossAssetSeriesPoint {
  final String? date;
  final double? indexValue;
  final double? currencyValue;
  final double? goldPrice;
  final double? pppRatio;
  final Map<String, dynamic>? raw;

  CrossAssetSeriesPoint({
    this.date,
    this.indexValue,
    this.currencyValue,
    this.goldPrice,
    this.pppRatio,
    this.raw,
  });

  factory CrossAssetSeriesPoint.fromJson(Map<String, dynamic> json) {
    final rawMap = Map<String, dynamic>.from(json);
    return CrossAssetSeriesPoint(
      date: json['date']?.toString(),
      indexValue: parseDouble(json['index_value'] ?? json['index']),
      currencyValue: parseDouble(json['currency_value'] ?? json['currency']),
      goldPrice: parseDouble(json['gold_price'] ?? json['gold']),
      pppRatio: parseDouble(json['ppp_ratio'] ?? json['real_purchasing_power']),
      raw: rawMap,
    );
  }
}