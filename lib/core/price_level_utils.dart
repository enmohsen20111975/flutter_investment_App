// ============================================================================
// مساعد الاستثمار Flutter - Price Level Utilities
// Safe parsing, validation, and formatting for stop-loss/target prices
// ============================================================================

double? _safeToDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

/// Resolves a stop-loss value from various backend formats into a validated absolute price.
///
/// Handles multiple edge cases:
/// - Raw numeric price values (e.g., 42.50)
/// - Percentage values from known percentage fields (e.g., flow['stop_loss_pct'] = 5 meaning 5%)
/// - Negative percentages explicitly meaning "below reference" (e.g., -5.0 → reference * 0.95)
/// - Validates BUY/HOLD setups: stopLoss must be < referencePrice
/// - Validates SELL/SHORT setups: stopLoss must be > referencePrice
///
/// Returns null if the value is invalid, missing, or fails validation.
double? resolveStopLossPrice({
  required dynamic rawStopLoss,
  required double? referencePrice,
  String? action, // 'BUY', 'SELL', 'HOLD', 'SHORT' etc.
  bool isPercent = false, // explicitly flagged as percentage (e.g., from stop_loss_pct field)
}) {
  final double? raw = _safeToDouble(rawStopLoss);
  if (raw == null) return null;

  // Reject zero or negative prices (unless it's an explicitly negative percentage)
  if (!isPercent && raw <= 0) return null;

  double stopLossPrice;

  if (isPercent) {
    // Percentage input: can be positive (5.0 = 5%) or negative (-5.0 = -5%)
    // For BUY/HOLD: negative percentage means below reference, positive means above (invalid for BUY)
    // For SELL/SHORT: positive percentage means above reference, negative means below (invalid for SELL)
    final bool isBuyAction = (action?.toUpperCase() ?? 'BUY').contains('BUY') ||
        (action?.toUpperCase() ?? '').contains('HOLD') ||
        (action?.toUpperCase() ?? '').contains('LONG');
    final bool isSellAction = (action?.toUpperCase() ?? '').contains('SELL') ||
        (action?.toUpperCase() ?? '').contains('SHORT');

    if (referencePrice == null || referencePrice <= 0) return null;

    if (raw < 0) {
      // Explicit negative percentage: always means "below reference"
      stopLossPrice = referencePrice * (1 + (raw / 100)); // e.g., 100 * (1 - 0.05) = 95
    } else if (raw > 0) {
      // Positive percentage: interpret based on action
      if (isBuyAction) {
        // For BUY, a positive percentage would mean ABOVE entry (wrong for stop-loss)
        // Only accept if explicitly flagged as percentage from known pct field
        // But we still validate it's below reference
        stopLossPrice = referencePrice * (1 - (raw / 100)); // Assume user meant "5% below"
      } else if (isSellAction) {
        stopLossPrice = referencePrice * (1 + (raw / 100)); // 5% above for SELL
      } else {
        // Default to BUY behavior
        stopLossPrice = referencePrice * (1 - (raw / 100));
      }
    } else {
      return null; // 0% is invalid
    }
  } else {
    // Absolute price value
    stopLossPrice = raw;
  }

  // Validation: for BUY/HOLD/LONG, stop-loss must be BELOW reference price
  // For SELL/SHORT, stop-loss must be ABOVE reference price
  final bool isBuyAction = (action?.toUpperCase() ?? 'BUY').contains('BUY') ||
      (action?.toUpperCase() ?? '').contains('HOLD') ||
      (action?.toUpperCase() ?? '').contains('LONG');
  final bool isSellAction = (action?.toUpperCase() ?? '').contains('SELL') ||
      (action?.toUpperCase() ?? '').contains('SHORT');

  if (referencePrice != null && referencePrice > 0) {
    if (isBuyAction && stopLossPrice >= referencePrice) {
      return null; // Invalid: stop-loss at or above entry for BUY
    }
    if (isSellAction && stopLossPrice <= referencePrice) {
      return null; // Invalid: stop-loss at or below entry for SELL
    }
  }

  return stopLossPrice;
}

/// Computes the percentage distance from reference price to stop-loss price.
/// Returns null if either value is invalid.
/// Example: reference=100, stopLoss=95 → returns -5.0
double? computeStopLossPercent(double? stopLoss, double? referencePrice) {
  if (stopLoss == null || referencePrice == null || referencePrice <= 0) return null;
  return ((stopLoss - referencePrice) / referencePrice) * 100;
}

/// Formats a stop-loss display string with both price and percentage.
/// Example: "42.50 ج.م (-5.2%)"
/// Returns null if stopLoss is null or invalid.
String? formatStopLoss({
  required double? stopLoss,
  required double? referencePrice,
  String currencySymbol = 'ج.م',
  int decimals = 2,
}) {
  if (stopLoss == null) return null;
  final percent = computeStopLossPercent(stopLoss, referencePrice);
  final priceStr = stopLoss.toStringAsFixed(decimals);
  if (percent != null) {
    final sign = percent >= 0 ? '+' : '';
    return '$priceStr $currencySymbol ($sign${percent.toStringAsFixed(1)}%)';
  }
  return '$priceStr $currencySymbol';
}

/// Validates and resolves a target price similarly to stop-loss.
/// For BUY: target must be > referencePrice. For SELL: target must be < referencePrice.
double? resolveTargetPrice({
  required dynamic rawTarget,
  required double? referencePrice,
  String? action,
  bool isPercent = false,
}) {
  final double? raw = _safeToDouble(rawTarget);
  if (raw == null) return null;
  if (!isPercent && raw <= 0) return null;

  double targetPrice;

  if (isPercent) {
    if (referencePrice == null || referencePrice <= 0) return null;
    final bool isBuyAction = (action?.toUpperCase() ?? 'BUY').contains('BUY') ||
        (action?.toUpperCase() ?? '').contains('HOLD') ||
        (action?.toUpperCase() ?? '').contains('LONG');
    final bool isSellAction = (action?.toUpperCase() ?? '').contains('SELL') ||
        (action?.toUpperCase() ?? '').contains('SHORT');

    if (raw < 0) {
      targetPrice = referencePrice * (1 + (raw / 100));
    } else if (raw > 0) {
      if (isBuyAction) {
        targetPrice = referencePrice * (1 + (raw / 100));
      } else if (isSellAction) {
        targetPrice = referencePrice * (1 - (raw / 100));
      } else {
        targetPrice = referencePrice * (1 + (raw / 100));
      }
    } else {
      return null;
    }
  } else {
    targetPrice = raw;
  }

  // Validation
  final bool isBuyAction = (action?.toUpperCase() ?? 'BUY').contains('BUY') ||
      (action?.toUpperCase() ?? '').contains('HOLD') ||
      (action?.toUpperCase() ?? '').contains('LONG');
  final bool isSellAction = (action?.toUpperCase() ?? '').contains('SELL') ||
      (action?.toUpperCase() ?? '').contains('SHORT');

  if (referencePrice != null && referencePrice > 0) {
    if (isBuyAction && targetPrice <= referencePrice) {
      return null;
    }
    if (isSellAction && targetPrice >= referencePrice) {
      return null;
    }
  }

  return targetPrice;
}

/// Formats a target price display string with percentage.
String? formatTargetPrice({
  required double? targetPrice,
  required double? referencePrice,
  String currencySymbol = 'ج.م',
  int decimals = 2,
}) {
  if (targetPrice == null) return null;
  final percent = computeStopLossPercent(targetPrice, referencePrice); // Same math
  final priceStr = targetPrice.toStringAsFixed(decimals);
  if (percent != null) {
    final sign = percent >= 0 ? '+' : '';
    return '$priceStr $currencySymbol ($sign${percent.toStringAsFixed(1)}%)';
  }
  return '$priceStr $currencySymbol';
}