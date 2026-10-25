import 'package:flutter/material.dart';
import '../../models/dashboard_models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Hero card: the "Chocolate Plum" sheet showing the next scheduled dose.
class NextDoseCard extends StatelessWidget {
  final DoseItem dose;
  final VoidCallback onMarkTaken;
  final VoidCallback? onSnooze;

  const NextDoseCard({
    super.key,
    required this.dose,
    required this.onMarkTaken,
    this.onSnooze,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.plum,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [
          BoxShadow(
              color: Color(0x38352331), blurRadius: 40, offset: Offset(0, 16)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -50,
            right: -50,
            child: Container(
              width: 160,
              height: 160,
              decoration: const BoxDecoration(
                  color: Color(0x4D002C41), shape: BoxShape.circle),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: _badge()),
                    if (dose.countdownLabel != null) ...[
                      const SizedBox(width: 8),
                      _countdown(dose.countdownLabel!),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(TextSpan(children: [
                            TextSpan(
                                text: dose.medicineName,
                                style: AppTextStyles.jakarta(
                                    size: 22,
                                    weight: FontWeight.w700,
                                    color: AppColors.card)),
                            TextSpan(
                                text: '  ${dose.strength}',
                                style: AppTextStyles.jakarta(
                                    size: 16,
                                    weight: FontWeight.w500,
                                    color: const Color(0xFFF8DAED))),
                          ])),
                          const SizedBox(height: 6),
                          _iconLine(
                              Icons.water_drop_outlined, dose.instruction),
                          const SizedBox(height: 6),
                          _iconLine(
                              Icons.schedule_rounded, 'Due at ${dose.time}'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: const Color(0x1AFFFBF5),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(Icons.medication_rounded,
                          color: Color(0xFFF8DAED), size: 30),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: onMarkTaken,
                        icon: const Icon(Icons.check_circle_outline_rounded,
                            size: 20),
                        label: const Text('Mark as Taken'),
                        style: _btn(
                            AppColors.ceruleanInk, const Color(0xFFC8E6FF)),
                      ),
                    ),
                    if (onSnooze != null) ...[
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: onSnooze,
                        icon: const Icon(Icons.snooze_rounded, size: 18),
                        label: const Text('Snooze'),
                        style: _btn(const Color(0x26FFFBF5), AppColors.card),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  ButtonStyle _btn(Color bg, Color fg) => ElevatedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: const StadiumBorder(),
        elevation: 0,
        textStyle: AppTextStyles.jakarta(size: 14, weight: FontWeight.w600),
      );

  Widget _badge() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: AppColors.popcornDeep,
            borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                  color: AppColors.olive, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Flexible(
            child: Text('NEXT SCHEDULED DOSE',
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.jakarta(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: AppColors.popcornInk,
                    letterSpacing: 0.6)),
          ),
        ]),
      );

  Widget _countdown(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: const Color(0x26FFFBF5),
            borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.timer_outlined, size: 14, color: Color(0xFFF8DAED)),
          const SizedBox(width: 4),
          Text(label,
              style: AppTextStyles.jakarta(
                  size: 12, color: const Color(0xFFF8DAED))),
        ]),
      );

  Widget _iconLine(IconData icon, String text) => Row(children: [
        Icon(icon, size: 16, color: const Color(0xFF86CFFF)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: AppTextStyles.interText(
                  size: 14, color: const Color(0xFFDBBFD1))),
        ),
      ]);
}
