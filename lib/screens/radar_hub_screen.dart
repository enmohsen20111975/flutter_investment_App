// ============================================================================
// مساعد الاستثمار Flutter - Radar Hub Screen (التبويب الثاني: الرادار)
// 3 أقسام واضحة:
//   A. المضارب الحي (SPECULATIVE_LIVE)
//   B. رادار السيولة (/api/maker-radar?market={activeMarket})
//   C. دورة الفرصة (/api/opportunity-radar?market={activeMarket}&stage=ALL)
// ============================================================================

import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../theme/app_palette.dart';
import 'speculative_live_screen.dart';
import 'radar_screen.dart';
import 'opportunity_radar_screen.dart';

class RadarHubScreen extends StatefulWidget {
  final int marketVersion;
  final int initialTabIndex;

  const RadarHubScreen({
    super.key,
    this.marketVersion = 0,
    this.initialTabIndex = 0,
  });

  @override
  State<RadarHubScreen> createState() => _RadarHubScreenState();
}

class _RadarHubScreenState extends State<RadarHubScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;

  static const _tabs = <_HubTab>[
    _HubTab(
      label: 'المضارب الحي',
      icon: Icons.bolt_rounded,
    ),
    _HubTab(
      label: 'رادار السيولة',
      icon: Icons.radar_rounded,
    ),
    _HubTab(
      label: 'دورة الفرصة',
      icon: Icons.timeline_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _tabs.length,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, _tabs.length - 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          backgroundColor: context.palette.background,
          elevation: 0,
          title: Container(
            height: 44,
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.palette.border),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: AppColors.quantumEmerald,
                borderRadius: BorderRadius.circular(10),
              ),
              labelColor: Colors.black,
              unselectedLabelColor: context.palette.textSecondary,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              unselectedLabelStyle: const TextStyle(fontSize: 12),
              tabAlignment: TabAlignment.start,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tabs: _tabs
                  .map((t) => Tab(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(t.icon, size: 15),
                              const SizedBox(width: 5),
                              Text(t.label),
                            ],
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ),
          centerTitle: true,
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            SpeculativeLiveScreen(marketVersion: widget.marketVersion),
            RadarScreen(marketVersion: widget.marketVersion),
            OpportunityRadarScreen(marketVersion: widget.marketVersion),
          ],
        ),
      ),
    );
  }
}

class _HubTab {
  final String label;
  final IconData icon;
  const _HubTab({required this.label, required this.icon});
}
