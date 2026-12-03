import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_icons.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../models/plan_month.dart';

/// Month selector of the Monthly Plan (UI-07): "‹ November 2026 ›".
///
/// Stateless: the page owns the month and rebuilds this widget with the
/// new value after [onChanged].
class MonthSelector extends StatelessWidget {
  const MonthSelector({
    super.key,
    required this.month,
    required this.onChanged,
  });

  final PlanMonth month;
  final ValueChanged<PlanMonth> onChanged;

  @override
  Widget build(BuildContext context) {
    return MiseCard(
      padding: const EdgeInsets.symmetric(
        horizontal: MiseSpacing.xs,
        vertical: MiseSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous month',
            // The theme is compact; keep the 48 px accessible target.
            constraints: const BoxConstraints.tightFor(
              width: kMiseMinTouchTarget,
              height: kMiseMinTouchTarget,
            ),
            color: MiseColors.primary,
            icon: const Icon(MiseIcons.back),
            onPressed: () => onChanged(month.previous),
          ),
          Expanded(
            // Read out again when the month changes.
            child: Semantics(
              liveRegion: true,
              child: Text(
                month.label,
                textAlign: TextAlign.center,
                style: MiseText.h3,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            // The theme is compact; keep the 48 px accessible target.
            constraints: const BoxConstraints.tightFor(
              width: kMiseMinTouchTarget,
              height: kMiseMinTouchTarget,
            ),
            color: MiseColors.primary,
            icon: const Icon(MiseIcons.forward),
            onPressed: () => onChanged(month.next),
          ),
        ],
      ),
    );
  }
}
