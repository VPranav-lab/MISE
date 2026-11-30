import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_spacing.dart';
import '../../../widgets/atoms/mise_chip.dart';
import '../../../widgets/molecules/mise_dialog.dart';
import '../recipes_controller.dart';

/// "Filter recipes" overlay (D2): All / In my pantry / Quick meals.
/// Returns the chosen filter, or null when closed.
Future<RecipeFilter?> showRecipeFilterDialog(
  BuildContext context, {
  required RecipeFilter current,
}) {
  return showDialog<RecipeFilter>(
    context: context,
    builder: (context) => MiseDialog(
      title: 'Filter recipes',
      child: Wrap(
        spacing: MiseSpacing.sm,
        runSpacing: MiseSpacing.sm,
        children: [
          for (final filter in RecipeFilter.values)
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
