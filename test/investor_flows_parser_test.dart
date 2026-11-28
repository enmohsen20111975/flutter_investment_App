import 'package:flutter_test/flutter_test.dart';
import 'package:investment_assistant/core/investor_flows_parser.dart';

Map<String, dynamic> _row({
  String? nationality,
  String? investorType,
  String? instrument,
  num? buy,
  num? sell,
  num? net,
}) =>
    {
      if (nationality != null) 'nationality': nationality,
      if (investorType != null) 'investor_type': investorType,
      if (instrument != null) 'asset_class': instrument,
      'buy_value': buy,
      'sell_value': sell,
      'net_value': net,
    };

void main() {
  group('InvestorFlowsParser — flows array', () {
    test('splits Egyptians/Arabs/Foreigners across individuals & institutions',
        () {
      final report = InvestorFlowsParser.parse({
        'data_as_of': '2026-11-27',
        'flows': [
          _row(
            nationality: 'Egyptians',
            investorType: 'Individuals',
            instrument: 'Equities',
            buy: 100,
            sell: 40,
            net: 60,
          ),
          _row(
            nationality: 'Arabs',
            investorType: 'Individuals',
            instrument: 'Equities',
            buy: 50,
            sell: 20,
            net: 30,
          ),
          _row(
            nationality: 'Foreigners',
            investorType: 'Institutions',
            instrument: 'Equities',
            buy: 80,
            sell: 120,
            net: -40,
          ),
          _row(
            nationality: 'المصريون',
            investorType: 'المؤسسات',
            instrument: 'الأسهم',
            buy: 200,
            sell: 150,
            net: 50,
          ),
        ],
      });

      expect(report.isLegacy, isFalse);
      expect(report.sessionDate, '2026-11-27');
      expect(report.instruments, hasLength(1));

      final equities = report.instruments.single;
      expect(equities.instrument, InvestorInstrument.equities);
      expect(equities.groups, hasLength(2));

      final individuals = equities.groups
          .firstWhere((g) => g.investorType == InvestorType.individuals);
      expect(individuals.nationalities, hasLength(2));
      expect(
        individuals.nationalities
            .firstWhere((n) => n.nationality == InvestorNationality.egyptians)
            .netValue,
        60.0,
      );
      expect(
        individuals.nationalities
            .firstWhere((n) => n.nationality == InvestorNationality.arabs)
            .netValue,
        30.0,
      );
      expect(individuals.net, 90.0);

      final institutions = equities.groups
          .firstWhere((g) => g.investorType == InvestorType.institutions);
      expect(
        institutions.nationalities
            .firstWhere((n) => n.nationality == InvestorNationality.foreigners)
            .netValue,
        -40.0,
      );
      expect(
        institutions.nationalities
            .firstWhere((n) => n.nationality == InvestorNationality.egyptians)
            .netValue,
        50.0,
      );
      expect(institutions.net, 10.0);
      expect(equities.totalNet, 100.0);
    });

    test('keeps stocks, bonds and T-bills strictly separated', () {
      final report = InvestorFlowsParser.parse({
        'flows': [
          _row(
            nationality: 'Egyptians',
            investorType: 'Individuals',
            instrument: 'stocks',
            net: 10,
          ),
          _row(
            nationality: 'Egyptians',
            investorType: 'Individuals',
            instrument: 'bonds',
            net: 20,
          ),
          _row(
            nationality: 'Egyptians',
            investorType: 'Individuals',
            instrument: 't_bills',
            net: 30,
          ),
        ],
      });

      expect(report.instruments, hasLength(3));

      final byInstrument = {
        for (final i in report.instruments) i.instrument: i,
      };
      expect(byInstrument[InvestorInstrument.equities]!.totalNet, 10.0);
      expect(byInstrument[InvestorInstrument.bonds]!.totalNet, 20.0);
      expect(byInstrument[InvestorInstrument.tBills]!.totalNet, 30.0);

      // No instrument combined the three values into a single misleading total.
      expect(
        report.instruments.map((i) => i.totalNet),
        isNot(contains(60.0)),
      );
    });

    test('Arabic instrument names map to the same buckets', () {
      final report = InvestorFlowsParser.parse({
        'flows': [
          _row(nationality: 'المصريون', instrument: 'الأسهم', net: 1),
          _row(nationality: 'المصريون', instrument: 'السندات', net: 2),
          _row(nationality: 'المصريون', instrument: 'أذون الخزانة', net: 3),
        ],
      });

      expect(
        report.instruments.map((i) => i.instrument).toSet(),
        {
          InvestorInstrument.equities,
          InvestorInstrument.bonds,
          InvestorInstrument.tBills,
        },
      );
    });
  });

  group('InvestorFlowsParser — null & empty handling', () {
    test('missing values stay null, never fabricated as 0', () {
      final report = InvestorFlowsParser.parse({
        'flows': [
          _row(
            nationality: 'Egyptians',
            investorType: 'Individuals',
            instrument: 'equities',
            buy: null,
            sell: null,
            net: null,
          ),
          _row(
            nationality: 'Arabs',
            investorType: 'Individuals',
            instrument: 'equities',
            buy: null,
            sell: null,
            net: 5,
          ),
        ],
      });

      final group = report.instruments.single.groups.single;
      final egyptians = group.nationalities
          .firstWhere((n) => n.nationality == InvestorNationality.egyptians);
      expect(egyptians.buyValue, isNull);
      expect(egyptians.sellValue, isNull);
      expect(egyptians.netValue, isNull);

      final arabs = group.nationalities
          .firstWhere((n) => n.nationality == InvestorNationality.arabs);
      expect(arabs.netValue, 5.0);
    });

    test('empty flows array with no flat keys yields no data', () {
      final report = InvestorFlowsParser.parse({
        'data_as_of': '2026-11-20',
        'flows': <dynamic>[],
      });

      expect(report.hasData, isFalse);
      expect(report.instruments, isEmpty);
      expect(report.sessionDate, '2026-11-20');
    });

    test('null-only flows fall back to legacy flat keys', () {
      final report = InvestorFlowsParser.parse({
        'flows': [
          _row(
            nationality: null,
            investorType: null,
            instrument: null,
            buy: null,
            sell: null,
            net: null,
          ),
        ],
        'egyptians_net': 12,
        'arabs_net': -3,
        'foreigners_net': 7,
      });

      expect(report.isLegacy, isTrue);
      expect(report.hasData, isTrue);
    });
  });

  group('InvestorFlowsParser — legacy flat keys', () {
    test('falls back to flat *_net keys when flows is absent', () {
      final report = InvestorFlowsParser.parse({
        'session_date': '2026-11-26',
        'egyptians_net': 100,
        'arabs_net': -25,
        'foreigners_net': 50,
      });

      expect(report.isLegacy, isTrue);
      expect(report.sessionDate, '2026-11-26');
      expect(report.instruments, hasLength(1));

      final instrument = report.instruments.single;
      expect(instrument.instrument, InvestorInstrument.unspecified);
      final group = instrument.groups.single;
      expect(group.investorType, InvestorType.unspecified);
      expect(group.nationalities, hasLength(3));
      expect(
        group.nationalities
            .firstWhere((n) => n.nationality == InvestorNationality.egyptians)
            .netValue,
        100.0,
      );
      expect(
        group.nationalities
            .firstWhere((n) => n.nationality == InvestorNationality.arabs)
            .netValue,
        -25.0,
      );
      expect(
        group.nationalities
            .firstWhere((n) => n.nationality == InvestorNationality.foreigners)
            .netValue,
        50.0,
      );
      expect(instrument.totalNet, 125.0);
    });

    test('uses data_as_of before date and falls back to requested date', () {
      final withDataAsOf = InvestorFlowsParser.parse({
        'data_as_of': '2026-11-25',
        'date': '2026-11-24',
        'egyptians_net': 1,
      });
      expect(withDataAsOf.sessionDate, '2026-11-25');

      final withFallback = InvestorFlowsParser.parse(
        {'egyptians_net': 1},
        fallbackDate: '2026-11-23',
      );
      expect(withFallback.sessionDate, '2026-11-23');
    });
  });
}
