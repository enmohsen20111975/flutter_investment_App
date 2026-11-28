// ============================================================================
// مساعد الاستثمار Flutter - Investor Flows Parser
// Parses GET /api/public/daily-investor-flows `data.market` payloads.
//
// The backend returns a `flows` array where each row carries nationality,
// investor type and instrument/asset class separately. This parser keeps those
// dimensions strictly separated so the UI never sums stocks + bonds + T-bills
// (or individuals + institutions) into one misleading number.
//
// Rule 27: a missing/null value stays null and is rendered as "—", never 0.
// ============================================================================

/// Nationality bucket of an investor flow row.
enum InvestorNationality { egyptians, arabs, foreigners, unknown }

/// Investor type bucket (retail vs institutions).
enum InvestorType { individuals, institutions, total, unspecified }

/// Instrument / asset class bucket (equities vs bonds vs T-bills).
enum InvestorInstrument { equities, bonds, tBills, other, unspecified }

extension InvestorNationalityLabel on InvestorNationality {
  String get labelAr => switch (this) {
        InvestorNationality.egyptians => 'المصريون',
        InvestorNationality.arabs => 'العرب',
        InvestorNationality.foreigners => 'الأجانب',
        InvestorNationality.unknown => 'غير محدد',
      };
}

extension InvestorTypeLabel on InvestorType {
  String get labelAr => switch (this) {
        InvestorType.individuals => 'الأفراد',
        InvestorType.institutions => 'المؤسسات',
        InvestorType.total => 'الإجمالي',
        InvestorType.unspecified => 'غير محدد',
      };
}

extension InvestorInstrumentLabel on InvestorInstrument {
  String get labelAr => switch (this) {
        InvestorInstrument.equities => 'الأسهم',
        InvestorInstrument.bonds => 'السندات',
        InvestorInstrument.tBills => 'أذون الخزانة',
        InvestorInstrument.other => 'أدوات أخرى',
        InvestorInstrument.unspecified => 'غير محدد',
      };
}

/// Net/buy/sell aggregation for one nationality inside one investor type of
/// one instrument class.
class NationalityFlows {
  const NationalityFlows({
    required this.nationality,
    this.buyValue,
    this.sellValue,
    this.netValue,
  });

  final InvestorNationality nationality;
  final double? buyValue;
  final double? sellValue;
  final double? netValue;

  String get labelAr => nationality.labelAr;
}

/// All nationalities that belong to one investor type (individuals /
/// institutions / total) within one instrument class.
class InvestorGroupFlows {
  const InvestorGroupFlows({
    required this.investorType,
    required this.nationalities,
  });

  final InvestorType investorType;
  final List<NationalityFlows> nationalities;

  String get labelAr => investorType.labelAr;

  /// Sum of the present nationality nets. Returns null when every net is null.
  double? get net => _sumPresent(nationalities.map((e) => e.netValue));
}

/// All investor groups for a single instrument class (equities/bonds/T-bills).
class InstrumentFlows {
  const InstrumentFlows({
    required this.instrument,
    required this.groups,
  });

  final InvestorInstrument instrument;
  final List<InvestorGroupFlows> groups;

  String get labelAr => instrument.labelAr;

  /// Explicit total row when present; otherwise the sum of the non-total
  /// groups. Distinct instrument classes are never added together here.
  double? get totalNet {
    final explicit = _sumPresent(groups
        .where((g) => g.investorType == InvestorType.total)
        .map((g) => g.net));
    if (explicit != null) return explicit;
    return _sumPresent(groups
        .where((g) => g.investorType != InvestorType.total)
        .map((g) => g.net));
  }
}

/// Parsed representation of a `data.market` investor-flows payload.
class InvestorFlowsReport {
  const InvestorFlowsReport({
    required this.sessionDate,
    required this.instruments,
    required this.isLegacy,
  });

  /// Resolved session date (prefers `data_as_of`).
  final String? sessionDate;

  /// Instrument classes, each keeping its own investor/nationality breakdown.
  final List<InstrumentFlows> instruments;

  /// True when the report was built from legacy flat `*_net` keys.
  final bool isLegacy;

  bool get hasData => instruments.isNotEmpty;
}

/// Pure-Dart parser for the investor flows payload.
class InvestorFlowsParser {
  const InvestorFlowsParser._();

  static InvestorFlowsReport parse(
    Map<String, dynamic> mm, {
    String? fallbackDate,
  }) {
    final sessionDate = _resolveSessionDate(mm, fallbackDate);
    final rows = <_ParsedRow>[];

    for (final raw in _flowRows(mm['flows'])) {
      final row = _parseRow(raw);
      if (row != null) rows.add(row);
    }

    if (rows.isEmpty) {
      return _legacyReport(mm, sessionDate);
    }

    final grouped = <InvestorInstrument,
        Map<InvestorType, Map<InvestorNationality, _Agg>>>{};
    for (final row in rows) {
      grouped
          .putIfAbsent(row.instrument, () => {})
          .putIfAbsent(row.investorType, () => {})
          .putIfAbsent(row.nationality, () => _Agg())
          .add(row);
    }

    final instruments = <InstrumentFlows>[];
    for (final instrument in _instrumentOrder) {
      final byType = grouped[instrument];
      if (byType == null || byType.isEmpty) continue;
      final groups = <InvestorGroupFlows>[];
      for (final type in _investorTypeOrder) {
        final byNationality = byType[type];
        if (byNationality == null || byNationality.isEmpty) continue;
        final nationalities = <NationalityFlows>[];
        for (final nationality in _nationalityOrder) {
          final agg = byNationality[nationality];
          if (agg == null) continue;
          nationalities.add(NationalityFlows(
            nationality: nationality,
            buyValue: agg.buy,
            sellValue: agg.sell,
            netValue: agg.net,
          ));
        }
        if (nationalities.isEmpty) continue;
        groups.add(InvestorGroupFlows(
          investorType: type,
          nationalities: nationalities,
        ));
      }
      if (groups.isEmpty) continue;
      instruments.add(InstrumentFlows(instrument: instrument, groups: groups));
    }

    return InvestorFlowsReport(
      sessionDate: sessionDate,
      instruments: instruments,
      isLegacy: false,
    );
  }

  // ── Row parsing ────────────────────────────────────────────────────────

  static _ParsedRow? _parseRow(Map<String, dynamic> raw) {
    final nationality = _parseNationality(_pick(raw, const [
      'nationality',
      'nationality_ar',
      'nationality_en',
      'investor_nationality',
      'investor',
      'origin',
    ]));
    final investorType = _parseInvestorType(_pick(raw, const [
      'investor_type',
      'investorType',
      'investor_category',
      'investorTypeAr',
    ]));
    final instrument = _parseInstrument(raw);
    final buy = _asNum(_pick(raw, const [
      'buy_value',
      'buyValue',
      'buy',
      'purchases',
      'purchase_value',
      'total_buy',
      'buy_amount',
    ]));
    final sell = _asNum(_pick(raw, const [
      'sell_value',
      'sellValue',
      'sell',
      'sales',
      'sale_value',
      'total_sell',
      'sell_amount',
    ]));
    var net = _asNum(_pick(raw, const [
      'net_value',
      'netValue',
      'net',
      'net_amount',
      'net_flow',
      'netflow',
    ]));
    if (net == null && buy != null && sell != null) {
      net = buy - sell;
    }

    if (nationality == InvestorNationality.unknown &&
        investorType == InvestorType.unspecified &&
        instrument == InvestorInstrument.unspecified &&
        buy == null &&
        sell == null &&
        net == null) {
      return null;
    }

    return _ParsedRow(
      nationality: nationality,
      investorType: investorType,
      instrument: instrument,
      buy: buy,
      sell: sell,
      net: net,
    );
  }

  static InvestorNationality _parseNationality(dynamic raw) {
    final s = _norm(raw);
    if (s.isEmpty) return InvestorNationality.unknown;
    if (s.contains('مصري') ||
        s.contains('محلي') ||
        s.contains('egypt') ||
        s.contains('local') ||
        s.contains('domestic')) {
      return InvestorNationality.egyptians;
    }
    if (s.contains('عرب') || s.contains('arab')) {
      return InvestorNationality.arabs;
    }
    if (s.contains('أجنب') ||
        s.contains('اجنب') ||
        s.contains('foreign') ||
        s.contains('non arab') ||
        s.contains('nonarab') ||
        s.contains('expat')) {
      return InvestorNationality.foreigners;
    }
    return InvestorNationality.unknown;
  }

  static InvestorType _parseInvestorType(dynamic raw) {
    final s = _norm(raw);
    if (s.isEmpty) return InvestorType.unspecified;
    if (s.contains('فرد') ||
        s.contains('أفراد') ||
        s.contains('افراد') ||
        s.contains('retail') ||
        s.contains('individual')) {
      return InvestorType.individuals;
    }
    if (s.contains('مؤسس') ||
        s.contains('institution') ||
        s.contains('corporate') ||
        s.contains('company') ||
        s.contains('entity') ||
        s.contains('organization')) {
      return InvestorType.institutions;
    }
    if (s.contains('إجمال') ||
        s.contains('اجمال') ||
        s.contains('total') ||
        s.contains('all investor')) {
      return InvestorType.total;
    }
    return InvestorType.unspecified;
  }

  static InvestorInstrument _parseInstrument(Map<String, dynamic> raw) {
    final rawValue = _pick(raw, const [
      'instrument_type',
      'instrumentType',
      'asset_class',
      'assetClass',
      'security_type',
      'securityType',
      'market_type',
      'marketType',
      'category',
      'instrument',
      'asset_type',
      'asset',
    ]);
    final s = _norm(rawValue);
    if (s.isEmpty) return InvestorInstrument.unspecified;
    if (s.contains('أذون') ||
        s.contains('اذون') ||
        s.contains('t bill') ||
        s.contains('tbills') ||
        s.contains('tbill') ||
        s.contains('treasury bill') ||
        s.contains('bill')) {
      return InvestorInstrument.tBills;
    }
    if (s.contains('سهم') ||
        s.contains('أسهم') ||
        s.contains('اسهم') ||
        s.contains('stock') ||
        s.contains('equit') ||
        s.contains('share')) {
      return InvestorInstrument.equities;
    }
    if (s.contains('سند') ||
        s.contains('bond') ||
        s.contains('fixed income') ||
        s.contains('debt')) {
      return InvestorInstrument.bonds;
    }
    return InvestorInstrument.other;
  }

  // ── Legacy flat-key fallback ───────────────────────────────────────────

  static InvestorFlowsReport _legacyReport(
    Map<String, dynamic> mm,
    String? sessionDate,
  ) {
    final sources = <Map<String, dynamic>>[
      mm,
      if (mm['market_summary'] is Map)
        Map<String, dynamic>.from(mm['market_summary'] as Map),
      if (mm['summary'] is Map) Map<String, dynamic>.from(mm['summary'] as Map),
    ];

    double? legacy(List<String> keys) {
      for (final source in sources) {
        final value = _asNum(_pick(source, keys));
        if (value != null) return value;
      }
      return null;
    }

    final egyptians = legacy(const [
      'egyptians_net',
      'egyptiansNet',
      'egyptians',
      'local_net',
      'local',
    ]);
    final arabs = legacy(const [
      'arabs_net',
      'arabsNet',
      'arabs',
      'arab_net',
      'arab',
    ]);
    final foreigners = legacy(const [
      'foreigners_net',
      'foreignersNet',
      'foreigners',
      'foreign_net',
      'foreign',
    ]);

    final nationalities = <NationalityFlows>[
      if (egyptians != null)
        NationalityFlows(
            nationality: InvestorNationality.egyptians, netValue: egyptians),
      if (arabs != null)
        NationalityFlows(
            nationality: InvestorNationality.arabs, netValue: arabs),
      if (foreigners != null)
        NationalityFlows(
            nationality: InvestorNationality.foreigners, netValue: foreigners),
    ];

    if (nationalities.isEmpty) {
      return InvestorFlowsReport(
        sessionDate: sessionDate,
        instruments: const [],
        isLegacy: true,
      );
    }

    return InvestorFlowsReport(
      sessionDate: sessionDate,
      isLegacy: true,
      instruments: [
        InstrumentFlows(
          instrument: InvestorInstrument.unspecified,
          groups: [
            InvestorGroupFlows(
              investorType: InvestorType.unspecified,
              nationalities: nationalities,
            ),
          ],
        ),
      ],
    );
  }

  // ── Generic helpers ────────────────────────────────────────────────────

  static List<Map<String, dynamic>> _flowRows(dynamic flows) {
    if (flows is List) {
      return flows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (flows is Map) {
      final map = Map<String, dynamic>.from(flows);
      if (_looksLikeRow(map)) return [map];
      final rows = <Map<String, dynamic>>[];
      for (final value in map.values) {
        if (value is Map) {
          rows.add(Map<String, dynamic>.from(value));
        } else if (value is List) {
          rows.addAll(
              value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)));
        }
      }
      return rows;
    }
    return const [];
  }

  static bool _looksLikeRow(Map<String, dynamic> map) {
    for (final key in const [
      'nationality',
      'investor_type',
      'buy_value',
      'sell_value',
      'net_value',
      'net',
    ]) {
      if (map.containsKey(key)) return true;
    }
    return false;
  }

  static String? _resolveSessionDate(
    Map<String, dynamic> mm,
    String? fallback,
  ) {
    for (final key in const [
      'data_as_of',
      'dataAsOf',
      'as_of',
      'asOf',
      'session_date',
      'sessionDate',
      'trade_date',
      'date',
    ]) {
      final value = mm[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty) return text;
    }
    if (fallback != null && fallback.trim().isNotEmpty) {
      return fallback.trim();
    }
    return null;
  }

  static dynamic _pick(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      if (!map.containsKey(key)) continue;
      final value = map[key];
      if (value != null) return value;
    }
    return null;
  }

  static String _norm(dynamic value) {
    if (value == null) return '';
    return value
        .toString()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static double? _asNum(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) {
      final text = value.trim().replaceAll(',', '').replaceAll('٬', '');
      if (text.isEmpty) return null;
      return double.tryParse(text);
    }
    if (value is Map) {
      return _asNum(_pick(Map<String, dynamic>.from(value), const [
        'net',
        'value',
        'amount',
        'total',
        'net_value',
        'netValue',
      ]));
    }
    return null;
  }
}

double? _sumPresent(Iterable<double?> values) {
  double? total;
  for (final value in values) {
    if (value == null) continue;
    total = (total ?? 0) + value;
  }
  return total;
}

const _instrumentOrder = [
  InvestorInstrument.equities,
  InvestorInstrument.bonds,
  InvestorInstrument.tBills,
  InvestorInstrument.other,
  InvestorInstrument.unspecified,
];

const _investorTypeOrder = [
  InvestorType.individuals,
  InvestorType.institutions,
  InvestorType.total,
  InvestorType.unspecified,
];

const _nationalityOrder = [
  InvestorNationality.egyptians,
  InvestorNationality.arabs,
  InvestorNationality.foreigners,
  InvestorNationality.unknown,
];

class _ParsedRow {
  const _ParsedRow({
    required this.nationality,
    required this.investorType,
    required this.instrument,
    this.buy,
    this.sell,
    this.net,
  });

  final InvestorNationality nationality;
  final InvestorType investorType;
  final InvestorInstrument instrument;
  final double? buy;
  final double? sell;
  final double? net;
}

class _Agg {
  double? buy;
  double? sell;
  double? net;

  void add(_ParsedRow row) {
    if (row.buy != null) buy = (buy ?? 0) + row.buy!;
    if (row.sell != null) sell = (sell ?? 0) + row.sell!;
    if (row.net != null) net = (net ?? 0) + row.net!;
  }
}
