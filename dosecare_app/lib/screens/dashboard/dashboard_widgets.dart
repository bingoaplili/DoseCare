import 'package:flutter/material.dart';
import '../../models/dashboard_summary.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';

Color doseStatusColor(DoseStatus status) {
  switch (status) {
    case DoseStatus.taken:
      return AppColors.iceFlow;
    case DoseStatus.upcoming:
      return AppColors.cerulean;
    case DoseStatus.pending:
      return AppColors.warning;
    case DoseStatus.skipped:
      return AppColors.olive;
    case DoseStatus.missed:
      return AppColors.error;
  }
}

String doseStatusLabel(DoseStatus status) {
  switch (status) {
    case DoseStatus.taken:
      return 'Taken';
    case DoseStatus.upcoming:
      return 'Upcoming';
    case DoseStatus.pending:
      return 'Pending';
    case DoseStatus.skipped:
      return 'Skipped';
    case DoseStatus.missed:
      return 'Missed';
  }
}

BoxDecoration _cardDecoration() => BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    );

/// Round icon badge used across the dashboard.
class _IconBadge extends StatelessWidget {
  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;

  const _IconBadge({
    required this.icon,
    required this.background,
    required this.foreground,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, size: size * 0.5, color: foreground),
    );
  }
}

/// Section title with a small Cerulean accent bar.
class SectionHeader extends StatelessWidget {
  final String title;
  const SectionHeader(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              color: AppColors.cerulean,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: AppTextStyles.sectionHeading.copyWith(color: AppColors.inkBlue),
          ),
        ],
      ),
    );
  }
}

/// Card shown when a dashboard section has no data yet.
class InfoCard extends StatelessWidget {
  final IconData icon;
  final String message;
  const InfoCard({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          _IconBadge(
            icon: icon,
            background: AppColors.popcorn,
            foreground: AppColors.chocolatePlum,
            size: 44,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class NextDoseCard extends StatelessWidget {
  final ScheduledDose? dose;
  const NextDoseCard({super.key, this.dose});

  @override
  Widget build(BuildContext context) {
    final label = AppTextStyles.label.copyWith(
      color: AppColors.popcorn,
      letterSpacing: 1.2,
      fontWeight: FontWeight.w700,
    );
    final soft = AppTextStyles.body.copyWith(color: const Color(0xCCF8EAC6));
    final d = dose;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.chocolatePlum, AppColors.rootBeer],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(color: Color(0x33352331), blurRadius: 20, offset: Offset(0, 10)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('YOUR NEXT DOSE', style: label),
                const SizedBox(height: 14),
                if (d == null) ...[
                  Text(
                    'No upcoming doses',
                    style: AppTextStyles.pageHeading.copyWith(
                      color: AppColors.popcorn,
                      fontSize: 22,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Once you add a prescription, your next dose appears here.', style: soft),
                ] else ...[
                  Text(
                    d.medicineName,
                    style: AppTextStyles.pageHeading.copyWith(color: AppColors.popcorn),
                  ),
                  const SizedBox(height: 6),
                  Text(d.instruction, style: soft),
                  if (d.brandNote != null) ...[
                    const SizedBox(height: 2),
                    Text(d.brandNote!, style: soft),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.popcorn,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.schedule_rounded, size: 16, color: AppColors.chocolatePlum),
                        const SizedBox(width: 6),
                        Text(
                          d.timeLabel,
                          style: AppTextStyles.bodyEmphasis.copyWith(
                            color: AppColors.chocolatePlum,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          _IconBadge(
            icon: d == null ? Icons.schedule_rounded : Icons.medication_rounded,
            background: AppColors.cerulean,
            foreground: AppColors.popcorn,
            size: 52,
          ),
        ],
      ),
    );
  }
}

/// Summary card. [highlighted] gives it the warm Popcorn treatment.
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final double? progress;
  final bool highlighted;

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    this.progress,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.popcorn : AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: highlighted ? AppColors.popcorn : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyles.label.copyWith(
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w700,
                    color: highlighted ? AppColors.chocolatePlum : AppColors.textSecondary,
                  ),
                ),
              ),
              _IconBadge(
                icon: icon,
                background: highlighted ? AppColors.chocolatePlum : AppColors.cerulean,
                foreground: AppColors.popcorn,
                size: 32,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: AppTextStyles.display.copyWith(
              fontSize: 30,
              color: highlighted ? AppColors.chocolatePlum : AppColors.inkBlue,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            style: AppTextStyles.small.copyWith(
              color: highlighted ? AppColors.chocolatePlum : AppColors.textSecondary,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: AppColors.border,
                color: AppColors.cerulean,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class DoseTile extends StatelessWidget {
  final ScheduledDose dose;

  /// Shown as a check button while the dose is not taken.
  final VoidCallback? onMarkTaken;

  /// Shown as a small undo button once the dose is logged (resets it to pending).
  final VoidCallback? onUndo;

  /// Week 9: log the dose as skipped / missed (shown in the ⋮ menu).
  final VoidCallback? onSkip;
  final VoidCallback? onMarkMissed;

  const DoseTile({
    super.key,
    required this.dose,
    this.onMarkTaken,
    this.onUndo,
    this.onSkip,
    this.onMarkMissed,
  });

  @override
  Widget build(BuildContext context) {
    final color = doseStatusColor(dose.status);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm + 4),
      decoration: _cardDecoration(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const _IconBadge(
                        icon: Icons.medication_rounded,
                        background: AppColors.chocolatePlum,
                        foreground: AppColors.popcorn,
                        size: 42,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dose.medicineName,
                              style: AppTextStyles.bodyEmphasis.copyWith(color: AppColors.inkBlue),
                            ),
                            const SizedBox(height: 2),
                            Text('${dose.instruction} · ${dose.timeLabel}', style: AppTextStyles.small),
                            if (dose.brandNote != null) Text(dose.brandNote!, style: AppTextStyles.small),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(color.withAlpha(36), AppColors.surface),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          doseStatusLabel(dose.status),
                          style: AppTextStyles.small.copyWith(color: color, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (dose.status != DoseStatus.taken && onMarkTaken != null)
                        IconButton(
                          tooltip: 'Mark as taken',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.check_circle_outline_rounded, color: AppColors.cerulean),
                          onPressed: onMarkTaken,
                        ),
                      if (dose.status == DoseStatus.taken && onUndo != null)
                        IconButton(
                          tooltip: 'Undo',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.undo_rounded, size: 20, color: AppColors.textSecondary),
                          onPressed: onUndo,
                        ),
                      if (dose.status != DoseStatus.taken && (onSkip != null || onMarkMissed != null))
                        PopupMenuButton<String>(
                          tooltip: 'More options',
                          color: AppColors.card,
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.more_vert_rounded, size: 20, color: AppColors.textSecondary),
                          onSelected: (value) {
                            if (value == 'skip') onSkip?.call();
                            if (value == 'missed') onMarkMissed?.call();
                            if (value == 'reset') onUndo?.call();
                          },
                          itemBuilder: (_) => [
                            if (onSkip != null && dose.status != DoseStatus.skipped)
                              const PopupMenuItem(value: 'skip', child: Text('Skip this dose')),
                            if (onMarkMissed != null && dose.status != DoseStatus.missed)
                              const PopupMenuItem(value: 'missed', child: Text('Mark as missed')),
                            if (onUndo != null && dose.doseLogId != null)
                              const PopupMenuItem(value: 'reset', child: Text('Reset to pending')),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RefillBanner extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const RefillBanner({super.key, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = count == 1
        ? 'One medicine is running low. Review your stock.'
        : '$count medicines are running low. Review your stock.';
    return Material(
      color: AppColors.popcorn,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              const _IconBadge(
                icon: Icons.inventory_2_rounded,
                background: AppColors.chocolatePlum,
                foreground: AppColors.popcorn,
                size: 40,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  text,
                  style: AppTextStyles.bodyEmphasis.copyWith(color: AppColors.chocolatePlum),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.chocolatePlum),
            ],
          ),
        ),
      ),
    );
  }
}

class ActivityTile extends StatelessWidget {
  final ActivityItem item;
  const ActivityTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm + 4),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const _IconBadge(
            icon: Icons.history_rounded,
            background: AppColors.popcorn,
            foreground: AppColors.inkBlue,
            size: 38,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(item.title, style: AppTextStyles.body)),
          Text(item.timeLabel, style: AppTextStyles.small),
        ],
      ),
    );
  }
}
