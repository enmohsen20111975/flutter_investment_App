// ============================================================================
// مساعد الاستثمار Flutter - Daily Intelligence Card
// بطاقة مدمجة بثلاث تبويبات خفيفة:
//   1) النبض العالمي — تقييم المخاطر + أبرز المؤشرات والسلع
//   2) إجراءات وإشاعات — إجراءات الشركات + الإشاعات (شارة "غير مؤكدة")
//   3) تدفقات المستثمرين — صافي المصريين/العرب/الأجانب + تاريخ الجلسة
// القاعدة 27: أي قيمة null تُعرض كـ "غير متاح" أو "—" ولا تُعرض كـ 0 أبداً.
// ============================================================================

import 'package:flutter/material.dart';
import '../api/client.dart';
import '../core/investor_flows_parser.dart';
import '../core/official_links.dart';
import '../models/intelligence_models.dart';
import '../theme/colors.dart';
import '../theme/app_palette.dart';

class DailyIntelligenceCard extends StatefulWidget {
  final String market;
  final String? initialDate;

  const DailyIntelligenceCard({
    super.key,
    this.market = 'EGX',
    this.initialDate,
  });

  @override
  State<DailyIntelligenceCard> createState() => _DailyIntelligenceCardState();
}

class _DailyIntelligenceCardState extends State<DailyIntelligenceCard> {
  static const _na = '—';

  int _tab = 0;
  int _instrumentIndex = 0;
  String? _selectedDate;

  DailyGlobalIntelligence? _global;
  Object? _globalError;

  DailyMarketIntelligence? _market;
  Object? _marketError;

  DailyInvestorFlows? _flows;
  Object? _flowsError;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
    _loadAll();
  }

  @override
  void didUpdateWidget(covariant DailyIntelligenceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.market != widget.market ||
        oldWidget.initialDate != widget.initialDate) {
      _selectedDate = widget.initialDate;
      _loadAll();
    }
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() {
      _global = _market = _flows = null;
      _globalError = _marketError = _flowsError = null;
      _instrumentIndex = 0;
    });
    await Future.wait([
      _loadGlobal(),
      _loadMarket(),
      _loadFlows(),
    ]);
  }

  Future<void> _loadGlobal() async {
    try {
      final v = await api.getDailyGlobalIntelligence(
        market: widget.market,
        date: _selectedDate,
      );
      if (!mounted) return;
      setState(() => _global = v);
    } catch (e) {
      if (!mounted) return;
      setState(() => _globalError = e);
    }
  }

  Future<void> _loadMarket() async {
    try {
      final v = await api.getDailyMarketIntelligence(
        market: widget.market,
        date: _selectedDate,
      );
      if (!mounted) return;
      setState(() => _market = v);
    } catch (e) {
      if (!mounted) return;
      setState(() => _marketError = e);
    }
  }

  Future<void> _loadFlows() async {
    try {
      final v = await api.getDailyInvestorFlows(
        market: widget.market,
        date: _selectedDate,
      );
      if (!mounted) return;
      setState(() => _flows = v);
    } catch (e) {
      if (!mounted) return;
      setState(() => _flowsError = e);
    }
  }

  List<String> _mergedDates() {
    final set = <String>{};
    void addAll(List<String> dates) {
      for (final d in dates) {
        if (d.isNotEmpty) set.add(d);
      }
    }

    addAll(_global?.availableDates ?? const []);
    addAll(_market?.availableDates ?? const []);
    addAll(_flows?.availableDates ?? const []);
    final list = set.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final dates = _mergedDates();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.palette.surfaceMuted,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(dates),
            SizedBox(height: 12),
            _tabs(),
            SizedBox(height: 12),
            switch (_tab) {
              0 => _buildGlobalTab(),
              1 => _buildMarketTab(),
              _ => _buildFlowsTab(),
            },
          ],
        ),
      ),
    );
  }

  Widget _header(List<String> dates) {
    return Row(
      children: [
        Icon(Icons.insights_rounded, color: AppColors.quantumGold, size: 18),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'الاستخبارات اليومية',
            style: TextStyle(
                color: context.palette.text,
                fontWeight: FontWeight.bold,
                fontSize: 15),
          ),
        ),
        if (dates.length > 1)
          _dateDropdown(dates)
        else if (dates.length == 1)
          Text(dates.first,
              style: TextStyle(color: context.palette.textMuted, fontSize: 11)),
        IconButton(
          icon: Icon(Icons.share_rounded, size: 18),
          color: context.palette.textSecondary,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: 'مشاركة',
          onPressed: () => OfficialLinks.showQuickShareModal(
            context,
            title: 'الاستخبارات اليومية',
            body: _shareBody(),
          ),
        ),
      ],
    );
  }

  String _shareBody() {
    switch (_tab) {
      case 0:
        final g = _global;
        if (g == null || g.data == null) {
          return 'النبض العالمي: لا توجد بيانات متاحة';
        }
        final data = g.data!;
        final buf = StringBuffer('النبض العالمي');
        buf.writeln('\nتقييم المخاطر: ${_riskText(data.globalRiskAssessment)}');
        final indicators = data.globalIndicators;
        if (indicators != null && indicators.isNotEmpty) {
          indicators.entries.take(5).forEach((e) {
            final v = e.value;
            double? val;
            double? chg;
            if (v is Map) {
              val = _asNum(v['value'] ?? v['price'] ?? v['current']);
              chg = _asNum(
                  v['change_percent'] ?? v['changePercent'] ?? v['change']);
            } else {
              val = _asNum(v);
            }
            final chgStr = chg != null
                ? ' (${chg >= 0 ? '+' : ''}${chg.toStringAsFixed(2)}%)'
                : '';
            buf.writeln('• ${e.key}: ${val?.toStringAsFixed(2) ?? _na}$chgStr');
          });
        }
        return buf.toString();
      case 1:
        final m = _market;
        if (m == null || m.data == null) {
          return 'إجراءات وإشاعات: لا توجد بيانات متاحة';
        }
        final actions = m.data!.corporateActions;
        final rumors = m.data!.rumors;
        return 'إجراءات وإشاعات\n'
            'إجراءات الشركات: ${actions.length}\n'
            'إشاعات غير مؤكدة: ${rumors.length}';
      default:
        final f = _flows;
        if (f == null || f.data == null) {
          return 'تدفقات المستثمرين: لا توجد بيانات متاحة';
        }
        final report = InvestorFlowsParser.parse(
          _marketFlowMap(f.data),
          fallbackDate: f.requestedDate,
        );
        if (!f.success || !report.hasData) {
          return 'تدفقات المستثمرين: لا توجد بيانات متاحة';
        }
        if (report.isLegacy) {
          final group = report.instruments.first.groups.first;
          final egyptians =
              _nationalityNet(group, InvestorNationality.egyptians);
          final arabs = _nationalityNet(group, InvestorNationality.arabs);
          final foreigners =
              _nationalityNet(group, InvestorNationality.foreigners);
          return 'تدفقات المستثمرين\n'
              'المصريون: ${_signed(egyptians)}\n'
              'العرب: ${_signed(arabs)}\n'
              'الأجانب: ${_signed(foreigners)}\n'
              'صافي الإجمالي: ${_signed(report.instruments.first.totalNet)}';
        }
        final buf = StringBuffer('تدفقات المستثمرين');
        if (report.sessionDate != null) {
          buf.writeln('\nتاريخ الجلسة: ${report.sessionDate}');
        }
        for (final instrument in report.instruments) {
          if (instrument.instrument != InvestorInstrument.unspecified) {
            buf.writeln('\n${instrument.labelAr}:');
          }
          for (final group in instrument.groups) {
            final parts = group.nationalities
                .map((n) => '${n.labelAr} ${_signed(n.netValue)}')
                .join(' • ');
            final prefix = group.investorType == InvestorType.unspecified
                ? ''
                : '${group.labelAr}: ';
            buf.writeln('- $prefix$parts');
          }
          final totalLabel =
              instrument.instrument == InvestorInstrument.unspecified
                  ? 'صافي الإجمالي'
                  : 'صافي ${instrument.labelAr}';
          buf.writeln('$totalLabel: ${_signed(instrument.totalNet)}');
        }
        return buf.toString();
    }
  }

  Widget _dateDropdown(List<String> dates) {
    final current = _selectedDate != null && dates.contains(_selectedDate)
        ? _selectedDate!
        : dates.first;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.palette.border),
      ),
      child: DropdownButton<String>(
        value: current,
        isDense: true,
        underline: SizedBox.shrink(),
        dropdownColor: context.palette.surface,
        icon: Icon(Icons.expand_more_rounded,
            color: context.palette.textMuted, size: 16),
        style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
        items: dates
            .map((d) => DropdownMenuItem(value: d, child: Text(d)))
            .toList(),
        onChanged: (v) {
          if (v == null || v == _selectedDate) return;
          setState(() => _selectedDate = v);
          _loadAll();
        },
      ),
    );
  }

  Widget _tabs() {
    const labels = ['النبض العالمي', 'إجراءات وإشاعات', 'تدفقات المستثمرين'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) SizedBox(width: 6),
          Expanded(
            child: ChoiceChip(
              label: Text(
                labels[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _tab == i
                      ? context.palette.background
                      : context.palette.textSecondary,
                ),
              ),
              selected: _tab == i,
              showCheckmark: false,
              side: BorderSide(
                  color: _tab == i
                      ? AppColors.quantumEmerald
                      : context.palette.border),
              backgroundColor: context.palette.surface,
              selectedColor: AppColors.quantumEmerald,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              onSelected: (_) => setState(() => _tab = i),
            ),
          ),
        ],
      ],
    );
  }

  // ── Tab 1: النبض العالمي ────────────────────────────────────────────────
  Widget _buildGlobalTab() {
    if (_globalError != null) return _errorState(_retryGlobal);
    if (_global == null) return _loadingState();

    final g = _global!;
    final data = g.data;
    final riskMap = data?.globalRiskAssessment;
    final indicators = data?.globalIndicators;
    final commodities = data?.commodities ?? const <dynamic>[];

    final hasContent = g.success &&
        (riskMap != null ||
            (indicators != null && indicators.isNotEmpty) ||
            commodities.isNotEmpty);
    if (!hasContent) {
      return _emptyState('لا توجد بيانات عالمية متاحة لهذا اليوم.');
    }

    final riskText = _riskText(riskMap);
    final riskColor = _riskColor(riskMap);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('تقييم المخاطر العالمي',
                style: TextStyle(
                    color: context.palette.textSecondary, fontSize: 12)),
            Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: riskColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: riskColor.withValues(alpha: 0.4)),
              ),
              child: Text(
                riskText,
                style: TextStyle(
                    color: riskColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12),
              ),
            ),
          ],
        ),
        if (indicators != null && indicators.isNotEmpty) ...[
          SizedBox(height: 10),
          _miniLabel('أبرز المؤشرات'),
          ...indicators.entries.map((e) {
            final v = e.value;
            double? val;
            double? chg;
            if (v is Map) {
              val = _asNum(v['value'] ?? v['price'] ?? v['current']);
              chg = _asNum(
                  v['change_percent'] ?? v['changePercent'] ?? v['change']);
            } else {
              val = _asNum(v);
            }
            return _indicatorRow(e.key, val, chg, null);
          }),
        ],
        if (commodities.isNotEmpty) ...[
          SizedBox(height: 10),
          _miniLabel('السلع'),
          ...commodities.map((c) {
            final m = c is Map ? Map<String, dynamic>.from(c) : null;
            final name = (m?['name'] ??
                    m?['name_ar'] ??
                    m?['label'] ??
                    m?['symbol'] ??
                    '—')
                .toString();
            final val = _asNum(m?['value'] ?? m?['price'] ?? m?['current']);
            final chg = _asNum(
                m?['change_percent'] ?? m?['changePercent'] ?? m?['change']);
            final unit = m?['unit']?.toString();
            return _indicatorRow(name, val, chg, unit);
          }),
        ],
      ],
    );
  }

  Widget _indicatorRow(
      String name, double? value, double? change, String? unit) {
    final changeColor = change == null
        ? context.palette.textMuted
        : (change >= 0 ? AppColors.quantumEmerald : AppColors.quantumCrimson);
    final valueStr = value != null
        ? '${value.toStringAsFixed(2)}${unit != null ? ' $unit' : ''}'
        : _na;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  TextStyle(color: context.palette.textSecondary, fontSize: 12),
            ),
          ),
          SizedBox(width: 8),
          Text(valueStr,
              style: TextStyle(
                  color: context.palette.text,
                  fontWeight: FontWeight.w600,
                  fontSize: 12)),
          SizedBox(width: 8),
          SizedBox(
            width: 64,
            child: Text(
              change != null
                  ? '${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}%'
                  : _na,
              textAlign: TextAlign.end,
              style: TextStyle(color: changeColor, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ── Tab 2: إجراءات وإشاعات ─────────────────────────────────────────────
  Widget _buildMarketTab() {
    if (_marketError != null) return _errorState(_retryMarket);
    if (_market == null) return _loadingState();

    final m = _market!;
    final data = m.data;
    final actions = data?.corporateActions ?? const <CorporateAction>[];
    final rumors = data?.rumors ?? const <Rumor>[];

    if (!m.success || (actions.isEmpty && rumors.isEmpty)) {
      return _emptyState('لا توجد إجراءات أو إشاعات متاحة لهذا اليوم.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (actions.isNotEmpty) ...[
          _miniLabel('إجراءات الشركات'),
          ...actions.map(_corporateActionRow),
        ],
        if (rumors.isNotEmpty) ...[
          if (actions.isNotEmpty) SizedBox(height: 10),
          _miniLabel('إشاعات غير مؤكدة'),
          ...rumors.map(_rumorRow),
        ],
      ],
    );
  }

  Widget _corporateActionRow(CorporateAction a) {
    final ticker = (a.ticker ?? a.symbol ?? '—');
    final name = a.companyNameAr ?? a.companyNameEn;
    final subtitle = [
      a.actionType,
      a.detailsAr ?? a.detailsEn,
      a.date,
    ].where((s) => s != null && s.isNotEmpty).join(' • ');
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.quantumEmerald.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              ticker,
              style: TextStyle(
                  color: AppColors.quantumEmerald,
                  fontWeight: FontWeight.bold,
                  fontSize: 12),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (name != null && name.isNotEmpty)
                  Text(name,
                      style: TextStyle(
                          color: context.palette.text,
                          fontWeight: FontWeight.w600,
                          fontSize: 12)),
                Text(
                  subtitle.isEmpty ? 'تفاصيل غير متاحة' : subtitle,
                  style: TextStyle(
                      color: context.palette.textSecondary, fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rumorRow(Rumor r) {
    final title = r.rumorTextAr ?? r.rumorTextEn ?? '—';
    final subtitle = [
      r.entity,
      r.source,
      r.rumorStrength,
    ].where((s) => s != null && s.isNotEmpty).join(' • ');
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                      color: context.palette.text,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5),
                ),
                if (subtitle.isNotEmpty) ...[
                  SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(
                          color: context.palette.textMuted, fontSize: 11)),
                ],
              ],
            ),
          ),
          SizedBox(width: 8),
          _badge('غير مؤكدة', AppColors.warning),
        ],
      ),
    );
  }

  // ── Tab 3: تدفقات المستثمرين ───────────────────────────────────────────
  Widget _buildFlowsTab() {
    if (_flowsError != null) return _errorState(_retryFlows);
    if (_flows == null) return _loadingState();

    final f = _flows!;
    final report = InvestorFlowsParser.parse(
      _marketFlowMap(f.data),
      fallbackDate: f.requestedDate,
    );

    if (!f.success || !report.hasData) {
      return _emptyState('لا توجد بيانات تدفقات متاحة لهذا اليوم.');
    }

    final instruments = report.instruments;
    final selectedIndex =
        _instrumentIndex >= 0 && _instrumentIndex < instruments.length
            ? _instrumentIndex
            : 0;
    final selected = instruments[selectedIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (instruments.length > 1) ...[
          _instrumentSelector(instruments, selectedIndex),
          SizedBox(height: 12),
        ],
        ..._instrumentBody(selected, report.isLegacy),
        SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.event_rounded,
                color: context.palette.textMuted, size: 13),
            SizedBox(width: 6),
            Text(
              'تاريخ الجلسة: ${report.sessionDate ?? 'غير متاح'}',
              style: TextStyle(color: context.palette.textMuted, fontSize: 11),
            ),
          ],
        ),
      ],
    );
  }

  Widget _instrumentSelector(
      List<InstrumentFlows> instruments, int selectedIndex) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < instruments.length; i++) ...[
            if (i > 0) SizedBox(width: 6),
            ChoiceChip(
              label: Text(
                instruments[i].labelAr,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: i == selectedIndex
                      ? context.palette.background
                      : context.palette.textSecondary,
                ),
              ),
              selected: i == selectedIndex,
              showCheckmark: false,
              side: BorderSide(
                color: i == selectedIndex
                    ? AppColors.quantumEmerald
                    : context.palette.border,
              ),
              backgroundColor: context.palette.surface,
              selectedColor: AppColors.quantumEmerald,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              onSelected: (_) => setState(() => _instrumentIndex = i),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _instrumentBody(InstrumentFlows instrument, bool isLegacy) {
    final widgets = <Widget>[];
    final groups = instrument.groups;

    if (groups.isEmpty) {
      widgets.add(_nationalityRowPlaceholder());
    } else if (isLegacy ||
        (groups.length == 1 &&
            groups.first.investorType == InvestorType.unspecified)) {
      widgets.add(_nationalityRow(groups.first));
    } else {
      for (var i = 0; i < groups.length; i++) {
        final group = groups[i];
        if (i > 0) widgets.add(SizedBox(height: 10));
        widgets.add(_miniLabel(group.labelAr));
        widgets.add(_nationalityRow(group));
        if (group.net != null) {
          widgets.add(SizedBox(height: 4));
          widgets.add(_totalRow('صافي ${group.labelAr}', group.net));
        }
      }
    }

    widgets.add(SizedBox(height: 10));
    widgets.add(_totalRow(
      instrument.instrument == InvestorInstrument.unspecified
          ? 'صافي الإجمالي'
          : 'صافي ${instrument.labelAr}',
      instrument.totalNet,
      emphasized: true,
    ));
    return widgets;
  }

  Widget _nationalityRow(InvestorGroupFlows group) {
    final items = group.nationalities;
    if (items.isEmpty) return _nationalityRowPlaceholder();
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(width: 6),
          Expanded(child: _flowMetric(items[i].labelAr, items[i].netValue)),
        ],
      ],
    );
  }

  Widget _nationalityRowPlaceholder() => Row(
        children: [
          Expanded(child: _flowMetric('المصريون', null)),
          Expanded(child: _flowMetric('العرب', null)),
          Expanded(child: _flowMetric('الأجانب', null)),
        ],
      );

  Widget _totalRow(String label, double? value, {bool emphasized = false}) {
    return Row(
      children: [
        Text(label,
            style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: emphasized ? 12 : 11.5)),
        Spacer(),
        Text(
          _signed(value),
          style: TextStyle(
            color: _netColor(value),
            fontWeight: emphasized ? FontWeight.bold : FontWeight.w600,
            fontSize: emphasized ? 14 : 12,
          ),
        ),
      ],
    );
  }

  double? _nationalityNet(
      InvestorGroupFlows group, InvestorNationality nationality) {
    for (final item in group.nationalities) {
      if (item.nationality == nationality) return item.netValue;
    }
    return null;
  }

  Widget _flowMetric(String label, double? value) {
    return Column(
      children: [
        Text(label,
            style: TextStyle(color: context.palette.textMuted, fontSize: 11)),
        SizedBox(height: 4),
        Text(
          _signed(value),
          style: TextStyle(
            color: _netColor(value),
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  // ── Shared helpers ─────────────────────────────────────────────────────
  Widget _miniLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text,
            style: TextStyle(
                color: AppColors.quantumGold,
                fontSize: 11.5,
                fontWeight: FontWeight.w700)),
      );

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(text,
            style: TextStyle(
                color: color, fontSize: 10.5, fontWeight: FontWeight.bold)),
      );

  Widget _loadingState() => Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: AppColors.quantumEmerald),
          ),
        ),
      );

  Widget _emptyState(String message) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.palette.textMuted, fontSize: 12)),
        ),
      );

  Widget _errorState(VoidCallback onRetry) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          children: [
            Icon(Icons.error_outline_rounded,
                color: AppColors.danger, size: 26),
            SizedBox(height: 8),
            Text('تعذر تحميل البيانات',
                style: TextStyle(
                    color: context.palette.textSecondary, fontSize: 12)),
            SizedBox(height: 8),
            TextButton.icon(
              onPressed: onRetry,
              icon: Icon(Icons.refresh_rounded, size: 16),
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.quantumEmerald),
              label: Text('إعادة المحاولة'),
            ),
          ],
        ),
      );

  // ── Parsing helpers (Rule 27: null → "—", never 0) ─────────────────────
  double? _asNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.trim().replaceAll(',', ''));
    if (v is Map) {
      return _asNum(v['net'] ?? v['value'] ?? v['amount'] ?? v['total']);
    }
    return null;
  }

  String _signed(double? v) {
    if (v == null) return _na;
    return '${v >= 0 ? '+' : ''}${v.toStringAsFixed(0)}';
  }

  Color _netColor(double? v) {
    if (v == null) return context.palette.textMuted;
    return v >= 0 ? AppColors.quantumEmerald : AppColors.quantumCrimson;
  }

  Map<String, dynamic> _marketFlowMap(DailyInvestorFlowsData? data) {
    if (data == null) return const {};
    final direct = data.market;
    if (direct != null && direct.isNotEmpty) {
      return Map<String, dynamic>.from(direct);
    }
    final markets = data.markets;
    final code = data.marketCode;
    if (markets != null && code != null) {
      final byCode = markets[code];
      if (byCode is Map) return Map<String, dynamic>.from(byCode);
    }
    if (markets != null && markets.isNotEmpty) {
      final first = markets.values.first;
      if (first is Map) return Map<String, dynamic>.from(first);
    }
    return const {};
  }

  String _riskText(Map<String, dynamic>? riskMap) {
    if (riskMap == null) return 'غير متاح';
    final level = (riskMap['level'] ??
            riskMap['risk_level'] ??
            riskMap['label'] ??
            riskMap['assessment'])
        ?.toString();
    final score =
        _asNum(riskMap['score'] ?? riskMap['value'] ?? riskMap['risk_score']);
    if (level == null && score == null) return 'غير متاح';
    if (level != null && score != null) {
      return '$level • ${score.toStringAsFixed(1)}';
    }
    if (level != null) return level;
    return score!.toStringAsFixed(1);
  }

  Color _riskColor(Map<String, dynamic>? riskMap) {
    final level = (riskMap?['level'] ??
            riskMap?['risk_level'] ??
            riskMap?['label'] ??
            riskMap?['assessment'])
        ?.toString()
        .toLowerCase();
    switch (level) {
      case 'low':
      case 'منخفض':
        return AppColors.quantumEmerald;
      case 'high':
      case 'مرتفع':
        return AppColors.quantumCrimson;
      case 'medium':
      case 'moderate':
      case 'متوسط':
        return AppColors.warning;
      default:
        return context.palette.textMuted;
    }
  }

  void _retryGlobal() {
    setState(() {
      _global = null;
      _globalError = null;
    });
    _loadGlobal();
  }

  void _retryMarket() {
    setState(() {
      _market = null;
      _marketError = null;
    });
    _loadMarket();
  }

  void _retryFlows() {
    setState(() {
      _flows = null;
      _flowsError = null;
    });
    _loadFlows();
  }
}
