import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';

/// Cooking progress bar (D2 Atoms sheet: 8 px high, rounded ends,
/// sage track, green fill). [value] goes from 0.0 to 1.0.
class MiseProgressBar extends StatelessWidget {
  const MiseProgressBar({super.key, required this.value, this.semanticLabel});

  final double value;

  /// e.g. "Step 2 of 5".
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      value: '${(value * 100).round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: 8,
          color: MiseColors.primary,
          backgroundColor: MiseColors.secondary,
        ),
      ),
    );
  }
}
