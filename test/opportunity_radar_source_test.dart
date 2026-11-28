import 'package:flutter_test/flutter_test.dart';
import 'package:investment_assistant/models/radar_models.dart';

void main() {
  group('OpportunityRadarResponse source provenance', () {
    test('real lifecycle API response parses as lifecycle source', () {
      final resp = OpportunityRadarResponse.fromJson({
        'success': true,
        'available': true,
        'source': 'lifecycle_api',
        'lifecycle_available': true,
        'counts': {'ARMED': 2},
        'items': [
          {
            'ticker': 'COMI',
            'market': 'EGX',
            'discovery_state': 'ARMED',
          },
        ],
      });

      expect(resp.source, 'lifecycle_api');
      expect(resp.lifecycleAvailable, isTrue);
      expect(resp.isDerived, isFalse);
      expect(resp.available, isTrue);
      expect(resp.items.single.ticker, 'COMI');
    });

    test('real lifecycle API response without explicit source defaults to '
        'lifecycle_api', () {
      final resp = OpportunityRadarResponse.fromJson({
        'success': true,
        'available': true,
        'counts': <String, dynamic>{},
        'items': <dynamic>[],
      });

      expect(resp.source, 'lifecycle_api');
      expect(resp.lifecycleAvailable, isTrue);
      expect(resp.isDerived, isFalse);
    });

    test('derived-from-radar response parses as derived and not lifecycle', () {
      final resp = OpportunityRadarResponse.fromJson({
        'success': true,
        'available': true,
        'source': 'derived_from_radar',
        'lifecycle_available': false,
        'reason':
            'سجل دورة الفرصة غير متاح حالياً — يتم عرض تصنيف تقديري مستنتج من رادار السيولة',
        'counts': {'TRIGGERED': 1},
        'items': [
          {
            'ticker': 'HRHO',
            'market': 'EGX',
            'discovery_state': 'TRIGGERED',
            'signal_state': 'LIQUIDITY_SWEEP',
          },
        ],
      });

      expect(resp.source, 'derived_from_radar');
      expect(resp.lifecycleAvailable, isFalse);
      expect(resp.isDerived, isTrue);
      expect(resp.available, isTrue);
      expect(resp.reason, contains('تقديري'));
    });

    test('unavailable response reports unavailable source and not lifecycle',
        () {
      final resp = OpportunityRadarResponse.fromJson({
        'success': false,
        'available': false,
        'source': 'unavailable',
        'lifecycle_available': false,
        'reason': 'no data',
        'counts': <String, dynamic>{},
        'items': <dynamic>[],
      });

      expect(resp.source, 'unavailable');
      expect(resp.lifecycleAvailable, isFalse);
      expect(resp.isDerived, isFalse);
      expect(resp.available, isFalse);
    });

    test('constructor defaults to unavailable and not lifecycle', () {
      final resp = OpportunityRadarResponse(
        success: false,
        available: false,
        counts: const {},
        items: const [],
      );

      expect(resp.source, 'unavailable');
      expect(resp.lifecycleAvailable, isFalse);
      expect(resp.isDerived, isFalse);
    });
  });
}
