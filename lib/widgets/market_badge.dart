// ============================================================================
// مساعد الاستثمار Flutter - Market Badge Widget
// Maps each market code to its flag/icon + short badge color.
// ============================================================================

import 'package:flutter/material.dart';
import '../theme/colors.dart';

class _MarketInfo {
  final String flag;
  final Color color;
  const _MarketInfo(this.flag, this.color);
}

/// A compact market badge: flag + market code with a tinted background and
// border matching the market's brand color.
class MarketBadgeWidget extends StatelessWidget {
  final String marketCode;
  final double height;
  final bool showCode;

  const MarketBadgeWidget({
    super.key,
    required this.marketCode,
    this.height = 24,
    this.showCode = true,
  });

  static const Map<String, _MarketInfo> _markets = {
    'EGX': _MarketInfo('🇪🇬', AppColors.primary),        // Egypt — emerald
    'TADAWUL': _MarketInfo('🇸🇦', AppColors.secondary),  // Saudi Arabia — teal
    'KSE': _MarketInfo('🇰🇼', Color(0xFF6366F1)),        // Kuwait — indigo
    'QSE': _MarketInfo('🇶🇦', AppColors.accent),         // Qatar — amber
    'DFM': _MarketInfo('🇦🇪', Color(0xFF818CF8)),        // Dubai — slate-blue
    'ADX': _MarketInfo('🇦🇪', AppColors.secondaryDark),  // Abu Dhabi — teal dark
    'BSE': _MarketInfo('🇧🇭', AppColors.danger),         // Bahrain — rose
    'US': _MarketInfo('🇺🇸', AppColors.info),            // USA — slate blue
    'CRYPTO': _MarketInfo('₿', Color(0xFFA855F7)),       // Crypto — violet
  };

  @override
  Widget build(BuildContext context) {
    final info = _markets[marketCode] ?? const _MarketInfo('📈', AppColors.textMuted);
    final color = info.color;
    return Container(
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: color.withValues(alpha: 0.40), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            info.flag,
            style: TextStyle(fontSize: height * 0.55),
          ),
          if (showCode) ...[
            const SizedBox(width: 6),
            Text(
              marketCode,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}
