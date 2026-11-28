// ============================================================================
// مساعد الاستثمار Flutter - Stock Logo Widget
// Branded ticker avatar: network logo (resolved against API baseUrl) with a
// deterministic institutional fallback avatar when no logo is available.
// ============================================================================

import 'package:flutter/material.dart';
import '../api/client.dart';
import '../theme/colors.dart';

/// Branded stock avatar.
///
/// Resolution order:
/// 1. [iconUrl] (relative paths are resolved against [GLMApiClient.baseUrl])
///    rendered with [Image.network] + smooth fade-in + graceful fallback.
/// 2. Deterministic **Branded Ticker Avatar**: a refined gradient derived from
///    [ticker], a crisp monogram (2-4 chars), a subtle inner border, and an
///    optional tiny sector icon badge in the corner.
class StockLogoWidget extends StatefulWidget {
  final String ticker;
  final String? iconUrl;
  final String? sector;
  final double size;
  final double borderRadius;

  const StockLogoWidget({
    super.key,
    required this.ticker,
    this.iconUrl,
    this.sector,
    this.size = 42,
    this.borderRadius = 12,
  });

  @override
  State<StockLogoWidget> createState() => _StockLogoWidgetState();
}

class _StockLogoWidgetState extends State<StockLogoWidget> {
  bool _imageError = false;

  String _resolveIconUrl() {
    final raw = widget.iconUrl;
    if (raw == null || raw.isEmpty) return '';
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    final base = GLMApiClient.instance.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final path = raw.replaceFirst(RegExp(r'^/*'), '');
    return '$base/$path';
  }

  String _monogram(String ticker) {
    final t = ticker.trim().toUpperCase();
    final filtered = t.replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (filtered.isEmpty) return t.isNotEmpty ? t[0] : '?';
    return filtered.length > 4 ? filtered.substring(0, 4) : filtered;
  }

  static const List<Color> _palette = [
    Color(0xFF10B981), // emerald
    Color(0xFF14B8A6), // teal
    Color(0xFF6366F1), // indigo
    Color(0xFFF59E0B), // amber
    Color(0xFF818CF8), // slate-blue
    Color(0xFFF43F5E), // rose
    Color(0xFFA855F7), // violet
  ];

  Color _avatarColor(String ticker) {
    return _palette[ticker.hashCode.abs() % _palette.length];
  }

  IconData _sectorIcon(String? sector) {
    final s = (sector ?? '').toLowerCase();
    if (s.contains('بنك') || s.contains('bank') || s.contains('financial')) {
      return Icons.account_balance_wallet_rounded;
    }
    if (s.contains('عقار') || s.contains('real estate') || s.contains('property')) {
      return Icons.apartment_rounded;
    }
    if (s.contains('طاقة') || s.contains('energy') || s.contains('oil') || s.contains('petroleum')) {
      return Icons.flash_on_rounded;
    }
    if (s.contains('صناعي') || s.contains('industri') || s.contains('manufacturing') || s.contains('factory')) {
      return Icons.factory_rounded;
    }
    if (s.contains('دواء') || s.contains('صيدل') || s.contains('health') || s.contains('pharma') || s.contains('medical') || s.contains('صحة')) {
      return Icons.local_pharmacy_rounded;
    }
    return Icons.show_chart_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final url = _resolveIconUrl();
    final mono = _monogram(widget.ticker);
    final accent = _avatarColor(widget.ticker);
    final sectorIcon = _sectorIcon(widget.sector);
    final radius = widget.borderRadius.clamp(0.0, widget.size / 2).toDouble();

    Widget imageChild = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        url,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            width: widget.size,
            height: widget.size,
            color: AppColors.surfaceMuted,
            alignment: Alignment.center,
            child: SizedBox(
              width: widget.size * 0.34,
              height: widget.size * 0.34,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                value: (progress.expectedTotalBytes != null)
                    ? progress.cumulativeBytesLoaded /
                        progress.expectedTotalBytes!
                    : null,
                color: accent,
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) {
          if (!_imageError) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_imageError) {
                setState(() => _imageError = true);
              }
            });
          }
          return _buildFallback(accent, mono, sectorIcon, radius);
        },
      ),
    );

    Widget fallbackChild = _buildFallback(accent, mono, sectorIcon, radius);

    Widget content;
    if (url.isNotEmpty && !_imageError) {
      content = imageChild;
    } else {
      content = fallbackChild;
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: Container(
        key: ValueKey('${url.isEmpty ? 'fallback' : url}_$_imageError'),
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }

  Widget _buildFallback(Color accent, String mono, IconData sectorIcon,
      double radius) {
    final badgeSize = widget.size * 0.27;
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          colors: [accent, accent.withValues(alpha: 0.72)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.20),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.40),
            blurRadius: 12,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Stack(
        children: [
          Center(
            child: Text(
              mono,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: widget.size * 0.40,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
          ),
          if (widget.sector != null && widget.sector!.isNotEmpty)
            Positioned(
              right: 6,
              bottom: 6,
              child: Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.96),
                  shape: BoxShape.circle,
                  border: Border.all(color: accent, width: 1.5),
                ),
                child: Icon(
                  sectorIcon,
                  size: badgeSize * 0.52,
                  color: accent,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
