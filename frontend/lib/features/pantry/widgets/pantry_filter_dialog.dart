import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_spacing.dart';
import '../../../widgets/atoms/mise_chip.dart';
import '../../../widgets/molecules/mise_dialog.dart';
import '../pantry_controller.dart';

/// "Filter pantry items" overlay (D2). Tapping a chip applies the filter
/// and closes the dialog; the close button keeps the current filter.
/// Returns the chosen filter, or null when closed without choosing.
Future<PantryFilter?> showPantryFilterDialog(
  BuildContext context, {
  required PantryFilter current,
}) {
  return showDialog<PantryFilter>(
    context: context,
    builder: (context) => MiseDialog(
      title: 'Filter pantry items',
      child: Wrap(
        spacing: MiseSpacing.sm,
        runSpacing: MiseSpacing.sm,
        children: [
          for (final filter in PantryFilter.values)
            MiseChip(
              label: filter.label,
              selected: filter == current,
              onTap: () => Navigator.of(context).pop(filter),
            ),
        ],
      ),
    ),
  );
}
