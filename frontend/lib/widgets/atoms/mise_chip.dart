import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

/// Selectable option: filters (All / Expiring soon / Low stock), units
/// (Pieces / Kg / Liters / Packs), storage, Manual / Voice...
///
/// Selected = dark green fill with light text; unselected = sage fill with
/// dark text (handover, "Selected states"). It is announced as a selectable
/// button to screen readers.
class MiseChip extends StatelessWidget {
  const MiseChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.expand = false,
  });

  final String label;
  final bool selected;

  /// Null makes the chip disabled.
  final VoidCallback? onTap;

  /// Fill the available width (used for evenly sized option rows).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final background = !enabled
        ? MiseColors.disabled
        : selected
        ? MiseColors.primary
        : MiseColors.secondary;
    final foreground = !enabled
        ? MiseColors.disabledText
        : selected
        ? MiseColors.onPrimary
        : MiseColors.textPrimary;

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Material(
        color: background,
        borderRadius: MiseRadius.mdAll,
        child: InkWell(
          borderRadius: MiseRadius.mdAll,
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(
              minHeight: 44,
              minWidth: expand ? double.infinity : 0,
            ),
            padding: const EdgeInsets.symmetric(horizontal: MiseSpacing.lg),
            // Size factors of 1 make the chip hug its label (instead of
            // filling the parent) while the 44 px min height still applies,
            // so the label is centred vertically.
            child: Align(
              widthFactor: expand ? null : 1,
              heightFactor: 1,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: MiseText.bodySmall.copyWith(color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
