import 'package:flutter/material.dart';
import '../../models/dashboard_models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import 'dashboard_card.dart';

/// "Today's Schedule" timeline of dose cards.
class ScheduleList extends StatelessWidget {
  final List<DoseItem> doses;
  final void Function(DoseItem dose) onTake;

  const ScheduleList({super.key, required this.doses, required this.onTake});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.view_timeline_outlined,
                size: 20, color: AppColors.olive),
            const SizedBox(width: 6),
            Expanded(
              child: Text("Today's Schedule",
                  style: AppTextStyles.jakarta(
                      size: 18,
                      weight: FontWeight.w700,
                      color: AppColors.plum)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                  color: AppColors.mutedFill,
                  borderRadius: BorderRadius.circular(999)),
              child: Text('${doses.length} DOSES',
                  style: AppTextStyles.jakarta(
                      size: 10,
                      weight: FontWeight.w700,
                      color: AppColors.olive,
                      letterSpacing: 0.6)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final d in doses) ...[
          _DoseTile(dose: d, onTake: () => onTake(d)),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _DoseTile extends StatelessWidget {
  final DoseItem dose;
  final VoidCallback onTake;
  const _DoseTile({required this.dose, required this.onTake});

  Color get _bar {
    switch (dose.slot) {
      case DoseSlot.morning:
        return AppColors.amber;
      case DoseSlot.midday:
        return AppColors.cerulean;
      case DoseSlot.evening:
        return AppColors.olive;
      case DoseSlot.night:
        return AppColors.plum;
    }
  }

  IconData get _slotIcon {
    switch (dose.slot) {
      case DoseSlot.morning:
        return Icons.wb_sunny_outlined;
      case DoseSlot.midday:
        return Icons.restaurant_outlined;
      case DoseSlot.evening:
        return Icons.wb_twilight_rounded;
      case DoseSlot.night:
        return Icons.bedtime_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final taken = dose.status == DoseStatus.taken;
    final isNext = dose.status == DoseStatus.next;
    final tagText = taken ? (dose.takenAtLabel ?? 'Taken') : dose.tag;

    return Opacity(
      opacity: dose.status == DoseStatus.upcoming ? 0.88 : 1,
      child: DashboardCard(
        radius: 26,
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: _bar),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 14, 14),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: taken
                              ? AppColors.ceruleanTint
                              : AppColors.mutedFill,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          taken
                              ? Icons.check_rounded
                              : (isNext ? Icons.circle_outlined : _slotIcon),
                          size: 20,
                          color: taken
                              ? AppColors.ceruleanInk
                              : AppColors.mutedText,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(dose.time,
                                    style: AppTextStyles.jakarta(
                                        size: 12,
                                        weight: isNext
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        color: isNext
                                            ? AppColors.plum
                                            : AppColors.olive)),
                                _pill(tagText, taken, isNext),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(dose.medicineName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.jakarta(
                                    size: 16, color: AppColors.plum)),
                            Text('${dose.strength} • ${dose.instruction}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.interText(size: 12.5)),
                          ],
                        ),
                      ),
                      if (isNext)
                        ElevatedButton(
                          onPressed: onTake,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.plum,
                            foregroundColor: AppColors.card,
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: const StadiumBorder(),
                            elevation: 0,
                            textStyle: AppTextStyles.jakarta(size: 12),
                          ),
                          child: const Text('Take Now'),
                        )
                      else if (dose.status == DoseStatus.upcoming)
                        const Icon(Icons.lock_clock_outlined,
                            size: 20, color: AppColors.hairline),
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

  Widget _pill(String text, bool taken, bool isNext) {
    final bg = taken
        ? AppColors.ceruleanTint
        : (isNext ? AppColors.popcornDeep : AppColors.mutedFill);
    final fg = taken
        ? AppColors.ceruleanInk
        : (isNext ? AppColors.popcornInk : AppColors.mutedText);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text,
          style: AppTextStyles.jakarta(
              size: 10, weight: FontWeight.w700, color: fg)),
    );
  }
}
