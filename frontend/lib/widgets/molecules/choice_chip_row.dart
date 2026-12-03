import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';
import '../atoms/mise_chip.dart';

/// Label + row of equally sized chips, one selected (Unit, Storage,
/// Priority in the shopping and restock forms).
///
/// Generic over [T], so the same widget works with any enum: the caller
/// says how to name a value with [labelOf].
class ChoiceChipRow<T> extends StatelessWidget {
  const ChoiceChipRow({
    super.key,
    required this.label,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final String label;
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;

  /// Null disables the chips (read-only).
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    // Local copy: Dart can only promote a local variable to non-null.
    final onSelected = this.onSelected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: MiseText.bodySmall),
        const SizedBox(height: MiseSpacing.sm),
        Row(
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: MiseSpacing.sm),
              Expanded(
                child: MiseChip(
                  label: labelOf(values[i]),
                  expand: true,
                  selected: values[i] == selected,
                  onTap: onSelected == null
                      ? null
                      : () => onSelected(values[i]),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
