import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_icons.dart';
import '../../core/theme/mise_spacing.dart' show MiseRadius;
import '../../core/theme/mise_text.dart';

/// − / value / + control used on pantry cards (UI-01).
///
/// Never goes below [min] (0 by default: negative quantities are rejected).
/// Fractional values are kept as they are: 0.5 kg stays 0.5, and
/// 0.5 − 1 is clamped to 0 instead of being rounded.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.step = 1,
    this.semanticLabel = 'Quantity',
  });

  final double value;

  /// Null disables both buttons (e.g. while a save is in progress).
  final ValueChanged<double>? onChanged;
  final double min;
  final double step;

  /// Used for screen readers: "Decrease Eggs", "Increase Eggs".
  final String semanticLabel;

  /// 2.0 → "2", 0.5 → "0.5", 1.25 → "1.25".
  static String format(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final canDecrease = onChanged != null && value > min;
    final canIncrease = onChanged != null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(
          icon: MiseIcons.remove,
          tooltip: 'Decrease $semanticLabel',
          onTap: canDecrease
              ? () => onChanged!((value - step).clamp(min, double.infinity))
              : null,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 32),
          child: Text(
            format(value),
            textAlign: TextAlign.center,
            style: MiseText.body,
            semanticsLabel: '$semanticLabel ${format(value)}',
          ),
        ),
        _StepButton(
          icon: MiseIcons.add,
          tooltip: 'Increase $semanticLabel',
          onTap: canIncrease ? () => onChanged!(value + step) : null,
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.tooltip, this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? MiseColors.secondary : MiseColors.disabled,
        borderRadius: MiseRadius.mdAll,
        child: InkWell(
          borderRadius: MiseRadius.mdAll,
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: Icon(
              icon,
              color: enabled ? MiseColors.primary : MiseColors.disabledText,
            ),
          ),
        ),
      ),
    );
  }
}
