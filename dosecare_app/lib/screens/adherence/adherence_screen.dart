import 'package:flutter/material.dart';

import '../../models/adherence_models.dart';
import '../../services/adherence_service.dart';
import '../../services/api_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../utils/date_labels.dart';
import '../../widgets/adherence_charts.dart';
import '../../widgets/app_background.dart';
import '../../widgets/adherence_ring.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/tab_page.dart';
import 'dose_history_screen.dart';

enum _Range { week, month, overall }

enum _Trend { days7, days30, weeks, months }

/// Adherence tab (Week 10B). Every number is calculated by the backend from
/// the user's real dose logs, and the screen reloads itself whenever a dose
/// is taken, skipped, missed or reset.
class AdherenceScreen extends StatefulWidget {
  final CareController care;

  /// True when opened from the upper-right button: shows a back button and its own background.
  final bool standalone;
  const AdherenceScreen({super.key, required this.care, this.standalone = false});

  @override
  State<AdherenceScreen> createState() => _AdherenceScreenState();
}

class _AdherenceScreenState extends State<AdherenceScreen> {
  final _service = AdherenceService();

  AdherenceSummary? _summary;
  String? _error;
  bool _loading = true;
  int _seenVersion = -1;
  int _requestId = 0;

  _Range _range = _Range.week;
  _Trend _trend = _Trend.days7;

  @override
  void initState() {
    super.initState();
    widget.care.addListener(_onCareChanged);
    _load();
  }

  @override
  void dispose() {
    widget.care.removeListener(_onCareChanged);
    super.dispose();
  }

  void _onCareChanged() {
    if (widget.care.dataVersion != _seenVersion) _load();
  }

  Future<void> _load() async {
    final id = ++_requestId;
    _seenVersion = widget.care.dataVersion;
    setState(() {
      _loading = _summary == null;
      _error = null;
    });
    try {
      final summary = await _service.summary(DateTime.now());
      if (mounted && id == _requestId) setState(() => _summary = summary);
    } on ApiException catch (e) {
      if (mounted && id == _requestId) setState(() => _error = e.message);
    } catch (_) {
      if (mounted && id == _requestId) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted && id == _requestId) setState(() => _loading = false);
    }
  }

  void _openHistory() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DoseHistoryScreen(care: widget.care)));
  }

  AdherenceCounts _countsFor(AdherenceSummary s) {
    switch (_range) {
      case _Range.week:
        return s.thisWeek;
      case _Range.month:
        return s.thisMonth;
      case _Range.overall:
        return s.overall;
    }
  }

  String get _rangeLabel {
    switch (_range) {
      case _Range.week:
        return 'this week';
      case _Range.month:
        return 'this month';
      case _Range.overall:
        return 'overall';
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final page = TabPage(
      title: 'Adherence',
      leading: widget.standalone
          ? IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.card,
                foregroundColor: AppColors.plum,
                side: const BorderSide(color: AppColors.hairline),
                fixedSize: const Size(48, 48),
              ),
            )
          : null,
      subtitle: 'How consistently you take your doses',
      trailing: IconButton(
        tooltip: 'Dose history',
        onPressed: _openHistory,
        icon: const Icon(Icons.history_rounded),
        style: IconButton.styleFrom(
          backgroundColor: AppColors.card,
          foregroundColor: AppColors.plum,
          side: const BorderSide(color: AppColors.hairline),
          fixedSize: const Size(48, 48),
        ),
      ),
      children: [
        if (_loading && summary == null)
          const LoadingBlock()
        else if (summary == null)
          ErrorBlock(title: "We couldn't load your adherence", message: _error ?? AppCopy.requestFailed, onRetry: _load)
        else if (!summary.hasData)
          EmptyStateCard(
            icon: Icons.insights_outlined,
            title: 'No adherence data yet',
            message: 'Add a prescription and mark your doses as taken, skipped or missed. '
                'Your adherence appears here as soon as doses are logged.',
            actionLabel: 'View dose history',
            actionIcon: Icons.history_rounded,
            onAction: _openHistory,
          )
        else ..._content(summary),
      ],
    );
    return widget.standalone ? AppScaffold(variant: 2, body: page) : page;
  }

  List<Widget> _content(AdherenceSummary s) {
    final counts = _countsFor(s);
    final level = AdherenceLevel.of(counts.percent);
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilterPill(label: 'This week', selected: _range == _Range.week, onTap: () => setState(() => _range = _Range.week)),
          FilterPill(label: 'This month', selected: _range == _Range.month, onTap: () => setState(() => _range = _Range.month)),
          FilterPill(label: 'Overall', selected: _range == _Range.overall, onTap: () => setState(() => _range = _Range.overall)),
        ],
      ),
      const SizedBox(height: 14),
      DashboardCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('DOSE COMPLETION',
                style: AppTextStyles.jakarta(size: 11, weight: FontWeight.w700, color: AppColors.olive, letterSpacing: 0.8)),
            Text(_rangeLabel[0].toUpperCase() + _rangeLabel.substring(1),
                style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: AppColors.plum)),
            const SizedBox(height: 14),
            Row(
              children: [
                AdherenceRing(progress: counts.fraction, size: 96),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(level.color.withAlpha(36), AppColors.card),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(level.label,
                            style: AppTextStyles.small.copyWith(color: level.color, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        counts.hasData
                            ? level.message
                            : 'No doses have been due $_rangeLabel yet.',
                        style: AppTextStyles.interText(size: 13.5, height: 1.45),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: StatTile(label: 'SCHEDULED', value: '${counts.scheduled}', caption: 'Doses')),
                const SizedBox(width: 8),
                Expanded(
                  child: StatTile(
                    label: 'TAKEN',
                    value: '${counts.taken}',
                    caption: 'Doses',
                    background: AppColors.ceruleanTint,
                    valueColor: AppColors.ceruleanInk,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: StatTile(label: 'SKIPPED', value: '${counts.skipped}', caption: 'Doses', background: AppColors.popcorn)),
                const SizedBox(width: 8),
                Expanded(child: StatTile(label: 'MISSED', value: '${counts.missed}', caption: 'Doses')),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _trendCard(s),
      const SizedBox(height: 16),
      _behaviourCard(s),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: _openHistory,
        icon: const Icon(Icons.history_rounded),
        label: const Text('Open dose history'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.plum,
          side: const BorderSide(color: AppColors.hairline),
          minimumSize: const Size.fromHeight(52),
          shape: const StadiumBorder(),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'Adherence = doses taken ÷ doses scheduled. Doses you skip, mark as missed, '
        'or never log on a past day count as not taken.',
        style: AppTextStyles.interText(size: 12.5, height: 1.45),
      ),
    ];
  }

  Widget _trendCard(AdherenceSummary s) {
    final List<AdherencePoint> points;
    final String title;
    switch (_trend) {
      case _Trend.days7:
        points = s.daily.length > 7 ? s.daily.sublist(s.daily.length - 7) : s.daily;
        title = 'Last 7 days';
        break;
      case _Trend.days30:
        points = s.daily;
        title = 'Last 30 days';
        break;
      case _Trend.weeks:
        points = s.weekly;
        title = 'Weekly adherence';
        break;
      case _Trend.months:
        points = s.monthly;
        title = 'Monthly adherence';
        break;
    }
    final anyData = points.any((p) => p.counts.hasData);

    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bar_chart_rounded, size: 20, color: AppColors.olive),
              const SizedBox(width: 6),
              Text(title, style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: AppColors.plum)),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: Row(
              children: [
                for (final entry in <(_Trend, String)>[
                  (_Trend.days7, '7 days'),
                  (_Trend.days30, '30 days'),
                  (_Trend.weeks, '8 weeks'),
                  (_Trend.months, '6 months'),
                ]) ...[
                  FilterPill(label: entry.$2, selected: _trend == entry.$1, onTap: () => setState(() => _trend = entry.$1)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (!anyData)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No doses were scheduled in this period.', style: AppTextStyles.interText(size: 13.5)),
              ),
            )
          else if (_trend == _Trend.days30)
            AdherenceLineChart(points: points)
          else
            AdherenceBarChart(points: points),
        ],
      ),
    );
  }

  Widget _behaviourCard(AdherenceSummary s) {
    final last30 = s.last30Days;
    final level = AdherenceLevel.of(last30.percent);
    final since = s.trackingSince;

    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.psychology_alt_outlined, size: 20, color: AppColors.olive),
              const SizedBox(width: 6),
              Text('Medication-taking overview',
                  style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: AppColors.plum)),
            ],
          ),
          const SizedBox(height: 14),
          _InsightRow(
            icon: Icons.local_fire_department_outlined,
            label: 'Current streak',
            value: s.streakDays == 0 ? 'None yet' : (s.streakDays == 1 ? '1 day' : '${s.streakDays} days'),
            caption: 'Days in a row with every dose taken',
          ),
          _InsightRow(
            icon: Icons.calendar_month_outlined,
            label: 'Last 30 days',
            value: last30.percentLabel,
            caption: last30.hasData ? '${last30.taken} of ${last30.scheduled} doses taken · ${level.label}' : 'No doses scheduled',
            valueColor: level.color,
          ),
          _InsightRow(
            icon: Icons.verified_outlined,
            label: 'Overall',
            value: s.overall.percentLabel,
            caption: since == null ? '' : 'Since ${DateLabels.shortDate(since)}',
            valueColor: AdherenceLevel.of(s.overall.percent).color,
          ),
          if (s.byMedicine.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('BY MEDICINE · LAST 30 DAYS',
                style: AppTextStyles.jakarta(size: 11, weight: FontWeight.w700, color: AppColors.olive, letterSpacing: 0.8)),
            const SizedBox(height: 10),
            for (final m in s.byMedicine) _MedicineBar(item: m),
          ],
        ],
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String caption;
  final Color valueColor;

  const _InsightRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.caption,
    this.valueColor = AppColors.plum,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(color: AppColors.popcornDeep, shape: BoxShape.circle),
            child: Icon(icon, size: 19, color: AppColors.plum),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.jakarta(size: 14, color: AppColors.plum)),
                if (caption.isNotEmpty) Text(caption, style: AppTextStyles.interText(size: 12.5)),
              ],
            ),
          ),
          Text(value, style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: valueColor)),
        ],
      ),
    );
  }
}

class _MedicineBar extends StatelessWidget {
  final MedicineAdherence item;
  const _MedicineBar({required this.item});

  @override
  Widget build(BuildContext context) {
    final c = item.counts;
    final level = AdherenceLevel.of(c.percent);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.jakarta(size: 14, color: AppColors.inkPlum)),
              ),
              Text(c.percentLabel, style: AppTextStyles.jakarta(size: 14, weight: FontWeight.w700, color: level.color)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: c.fraction ?? 0,
              minHeight: 8,
              backgroundColor: AppColors.mutedFill,
              color: level.color,
            ),
          ),
          const SizedBox(height: 4),
          Text('${c.taken} taken · ${c.skipped} skipped · ${c.missed} missed', style: AppTextStyles.interText(size: 12)),
        ],
      ),
    );
  }
}
