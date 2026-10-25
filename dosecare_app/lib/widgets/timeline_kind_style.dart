import 'package:flutter/material.dart';
import '../models/care_models.dart';
import '../theme/app_colors.dart';

/// Icon + colors for each kind of timeline event, shared by the Timeline
/// screen and the Today tab's Recent Activity.
extension TimelineKindStyle on TimelineKind {
  IconData get icon => switch (this) {
        TimelineKind.medicine => Icons.medication_outlined,
        TimelineKind.prescription => Icons.description_outlined,
        TimelineKind.appointment => Icons.event_outlined,
      };

  Color get background => switch (this) {
        TimelineKind.medicine => AppColors.ceruleanTint,
        TimelineKind.prescription => AppColors.popcornDeep,
        TimelineKind.appointment => AppColors.mutedFill,
      };

  Color get foreground => switch (this) {
        TimelineKind.medicine => AppColors.ceruleanInk,
        TimelineKind.prescription => AppColors.popcornInk,
        TimelineKind.appointment => AppColors.plum,
      };
}
