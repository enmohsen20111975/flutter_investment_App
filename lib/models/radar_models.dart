// ============================================================================
// مساعد الاستثمار Flutter - Radar, Speculative Live & Lifecycle Models
// ============================================================================

import 'json_helpers.dart';

class SpeculativeLiveOpportunity {
  final String? id;
  final String ticker;
  final String market;
  final String persona;
  final String track;
  final String signal;
  final double? entryPrice;
  final double? targetPrice;
  final double? targetPrice2;
  final double? preferredEntryPrice;
  final String? entryGuidance;
  final double? stopLoss;
  final double? riskReward;
  final double? confidence;
  final String status;
  final String? detectedAt;

  SpeculativeLiveOpportunity({
    this.id,
    required this.ticker,
    required this.market,
    required this.persona,
    required this.track,
    required this.signal,
    this.entryPrice,
    this.targetPrice,
    this.targetPrice2,
    this.preferredEntryPrice,
    this.entryGuidance,
    this.stopLoss,
    this.riskReward,
    this.confidence,
    required this.status,
    this.detectedAt,
  });

  factory SpeculativeLiveOpportunity.fromJson(Map<String, dynamic> json) {
    return SpeculativeLiveOpportunity(
      id: json['id']?.toString(),
      ticker: (json['ticker'] ?? json['symbol'] ?? '').toString(),
      market: (json['market'] ?? 'EGX').toString(),
      persona: (json['persona'] ?? 'gambler').toString(),
      track: (json['track'] ?? 'speculative_live').toString(),
      signal: (json['signal'] ?? json['signal_type'] ?? 'BUY').toString(),
      entryPrice: parseDouble(json['entry_price']),
      targetPrice: parseDouble(json['target_price']),
      targetPrice2: parseDouble(json['target_price_2'] ?? json['tp2_price']),
      preferredEntryPrice: parseDouble(json['preferred_entry_price']),
      entryGuidance: json['entry_guidance']?.toString(),
      stopLoss: parseDouble(json['stop_loss']),
      riskReward: parseDouble(json['risk_reward']),
      confidence: parseDouble(json['confidence'] ?? json['master_score']),
      status: (json['status'] ?? 'PENDING').toString(),
      detectedAt: (json['created_at'] ?? json['prediction_date'])?.toString(),
    );
  }
}

class RadarOpportunity {
  final String ticker;
  final String market;
  final String discoveryState;
  final String? signalState;
  final String? scenarioType;
  final String? createdAt;
  final String? updatedAt;
  final String? scenarioVersionId;

  RadarOpportunity({
    required this.ticker,
    required this.market,
    required this.discoveryState,
    this.signalState,
    this.scenarioType,
    this.createdAt,
    this.updatedAt,
    this.scenarioVersionId,
  });

  factory RadarOpportunity.fromJson(Map<String, dynamic> json) {
    return RadarOpportunity(
      ticker: (json['ticker'] ?? '').toString(),
      market: (json['market'] ?? 'EGX').toString(),
      discoveryState: (json['discovery_state'] ?? 'EARLY_DISCOVERY').toString(),
      signalState: json['signal_state']?.toString(),
      scenarioType: json['scenario_type']?.toString(),
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
      scenarioVersionId: json['scenario_version_id']?.toString(),
    );
  }
}

class OpportunityRadarResponse {
  final bool success;
  final bool available;
  final String? reason;
  final Map<String, int> counts;
  final List<RadarOpportunity> items;

  /// Data provenance: `'lifecycle_api'` (real Opportunity Lifecycle record),
  /// `'derived_from_radar'` (Maker Radar estimate) or `'unavailable'`.
  final String source;

  /// True ONLY when the data came from the real Opportunity Lifecycle API.
  final bool lifecycleAvailable;

  bool get isDerived => source == 'derived_from_radar';

  OpportunityRadarResponse({
    required this.success,
    required this.available,
    this.reason,
    required this.counts,
    required this.items,
    this.source = 'unavailable',
    this.lifecycleAvailable = false,
  });

  factory OpportunityRadarResponse.fromJson(Map<String, dynamic> json) {
    final countsMap = <String, int>{};
    if (json['counts'] is Map) {
      for (final e in (json['counts'] as Map).entries) {
        countsMap[e.key.toString()] = parseInt(e.value) ?? 0;
      }
    }
    final rawItems = json['items'];
    final itemsList = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => RadarOpportunity.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <RadarOpportunity>[];
    final available = parseBool(json['available']) ?? itemsList.isNotEmpty;
    final rawSource = json['source']?.toString().trim();
    final source = (rawSource != null && rawSource.isNotEmpty)
        ? rawSource
        : (available ? 'lifecycle_api' : 'unavailable');
    final lifecycleAvailable = parseBool(json['lifecycle_available']) ??
        (source == 'lifecycle_api');
    return OpportunityRadarResponse(
      success: parseBool(json['success']) ?? true,
      available: available,
      reason: json['reason']?.toString(),
      counts: countsMap,
      items: itemsList,
      source: source,
      lifecycleAvailable: lifecycleAvailable,
    );
  }
}

class OpportunityLifecycle {
  final bool available;
  final String ticker;
  final String? discoveryState;
  final String? signalState;
  final Map<String, dynamic>? scenarios;
  final Map<String, dynamic>? dossier;
  final List<Map<String, dynamic>> eventsTimeline;

  OpportunityLifecycle({
    required this.available,
    required this.ticker,
    this.discoveryState,
    this.signalState,
    this.scenarios,
    this.dossier,
    required this.eventsTimeline,
  });

  factory OpportunityLifecycle.fromJson(Map<String, dynamic> json, {String ticker = ''}) {
    final layers = json['layers'] is Map ? json['layers'] as Map : const {};
    final rawEvents = json['events_timeline'];
    final events = rawEvents is List
        ? rawEvents.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    return OpportunityLifecycle(
      available: parseBool(json['available']) ??
          (layers.isNotEmpty || events.isNotEmpty),
      ticker: (json['ticker'] ?? ticker).toString(),
      discoveryState: layers['discovery_state']?.toString(),
      signalState: layers['signal_state']?.toString(),
      scenarios: json['scenarios'] is Map
          ? Map<String, dynamic>.from(json['scenarios'] as Map)
          : null,
      dossier: json['dossier'] is Map
          ? Map<String, dynamic>.from(json['dossier'] as Map)
          : null,
      eventsTimeline: events,
    );
  }
}
