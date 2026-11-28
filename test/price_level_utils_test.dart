import 'package:flutter_test/flutter_test.dart';
import 'package:investment_assistant/core/price_level_utils.dart';

void main() {
  group('resolveStopLossPrice — absolute price values', () {
    test('accepts a valid absolute stop-loss below entry for BUY', () {
      expect(
        resolveStopLossPrice(
          rawStopLoss: 95.0,
          referencePrice: 100.0,
          action: 'BUY',
        ),
        95.0,
      );
    });

    test('accepts a valid absolute stop-loss below entry when action is null',
        () {
      expect(
        resolveStopLossPrice(
          rawStopLoss: 90,
          referencePrice: 100,
        ),
        90.0,
      );
    });

    test('rejects stop-loss >= entry price for BUY (invalid setup)', () {
      expect(
        resolveStopLossPrice(
          rawStopLoss: 100.0,
          referencePrice: 100.0,
          action: 'BUY',
        ),
        isNull,
      );
      expect(
        resolveStopLossPrice(
          rawStopLoss: 105.0,
          referencePrice: 100.0,
          action: 'BUY',
        ),
        isNull,
      );
    });

    test('accepts a valid absolute stop-loss above entry for SELL', () {
      expect(
        resolveStopLossPrice(
          rawStopLoss: 105.0,
          referencePrice: 100.0,
          action: 'SELL',
        ),
        105.0,
      );
    });

    test('rejects stop-loss <= entry price for SELL (invalid setup)', () {
      expect(
        resolveStopLossPrice(
          rawStopLoss: 95.0,
          referencePrice: 100.0,
          action: 'SHORT',
        ),
        isNull,
      );
    });

    test('accepts stop-loss when reference price is unknown', () {
      expect(
        resolveStopLossPrice(
          rawStopLoss: 42.5,
          referencePrice: null,
        ),
        42.5,
      );
    });

    test('parses numeric strings for absolute prices', () {
      expect(
        resolveStopLossPrice(
          rawStopLoss: '88.25',
          referencePrice: 100.0,
          action: 'BUY',
        ),
        88.25,
      );
    });
  });

  group('resolveStopLossPrice — percentage values', () {
    test('positive percentage for BUY means below entry', () {
      final result = resolveStopLossPrice(
        rawStopLoss: 5.0,
        referencePrice: 100.0,
        action: 'BUY',
        isPercent: true,
      );
      expect(result, closeTo(95.0, 1e-9));
    });

    test('negative percentage for BUY means below entry', () {
      final result = resolveStopLossPrice(
        rawStopLoss: -5.0,
        referencePrice: 100.0,
        action: 'BUY',
        isPercent: true,
      );
      expect(result, closeTo(95.0, 1e-9));
    });

    test('positive percentage for SELL means above entry', () {
      final result = resolveStopLossPrice(
        rawStopLoss: 5.0,
        referencePrice: 100.0,
        action: 'SELL',
        isPercent: true,
      );
      expect(result, closeTo(105.0, 1e-9));
    });

    test('percentage without reference price returns null', () {
      expect(
        resolveStopLossPrice(
          rawStopLoss: 5.0,
          referencePrice: null,
          action: 'BUY',
          isPercent: true,
        ),
        isNull,
      );
    });

    test('zero percentage returns null', () {
      expect(
        resolveStopLossPrice(
          rawStopLoss: 0.0,
          referencePrice: 100.0,
          action: 'BUY',
          isPercent: true,
        ),
        isNull,
      );
    });

    test('SELL positive percentage produces a value above entry', () {
      final result = resolveStopLossPrice(
        rawStopLoss: 5.0,
        referencePrice: 100.0,
        action: 'SELL',
        isPercent: true,
      );
      expect(result, greaterThan(100.0));
    });
  });

  group('resolveStopLossPrice — null / zero / negative absolute inputs', () {
    test('null input returns null', () {
      expect(
        resolveStopLossPrice(rawStopLoss: null, referencePrice: 100.0),
        isNull,
      );
    });

    test('zero absolute price returns null', () {
      expect(
        resolveStopLossPrice(rawStopLoss: 0, referencePrice: 100.0),
        isNull,
      );
    });

    test('negative absolute price returns null', () {
      expect(
        resolveStopLossPrice(rawStopLoss: -10, referencePrice: 100.0),
        isNull,
      );
    });

    test('non-numeric string returns null', () {
      expect(
        resolveStopLossPrice(rawStopLoss: 'abc', referencePrice: 100.0),
        isNull,
      );
    });
  });

  group('computeStopLossPercent', () {
    test('computes negative percent below reference', () {
      expect(computeStopLossPercent(95.0, 100.0), closeTo(-5.0, 1e-9));
    });

    test('computes positive percent above reference', () {
      expect(computeStopLossPercent(105.0, 100.0), closeTo(5.0, 1e-9));
    });

    test('returns null when stopLoss is null', () {
      expect(computeStopLossPercent(null, 100.0), isNull);
    });

    test('returns null when reference price is zero', () {
      expect(computeStopLossPercent(95.0, 0), isNull);
    });

    test('returns null when reference price is negative', () {
      expect(computeStopLossPercent(95.0, -100.0), isNull);
    });
  });

  group('formatStopLoss', () {
    test('formats price with percent distance', () {
      expect(
        formatStopLoss(stopLoss: 95.0, referencePrice: 100.0),
        '95.00 ج.م (-5.0%)',
      );
    });

    test('formats price only when reference price missing', () {
      expect(
        formatStopLoss(stopLoss: 42.5, referencePrice: null),
        '42.50 ج.م',
      );
    });

    test('returns null when stopLoss null', () {
      expect(formatStopLoss(stopLoss: null, referencePrice: 100.0), isNull);
    });
  });

  group('resolveTargetPrice', () {
    test('accepts target above entry for BUY', () {
      expect(
        resolveTargetPrice(
          rawTarget: 120.0,
          referencePrice: 100.0,
          action: 'BUY',
        ),
        120.0,
      );
    });

    test('rejects target <= entry for BUY', () {
      expect(
        resolveTargetPrice(
          rawTarget: 95.0,
          referencePrice: 100.0,
          action: 'BUY',
        ),
        isNull,
      );
    });

    test('accepts target below entry for SELL', () {
      expect(
        resolveTargetPrice(
          rawTarget: 90.0,
          referencePrice: 100.0,
          action: 'SELL',
        ),
        90.0,
      );
    });

    test('null target returns null', () {
      expect(
        resolveTargetPrice(rawTarget: null, referencePrice: 100.0),
        isNull,
      );
    });
  });
}