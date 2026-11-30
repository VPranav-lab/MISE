import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_icons.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

/// Search field with a sage filter button inside it (UI-01 Pantry,
/// UI-03 Recipes). 52 px high, 12 px radius.
class SearchFilterBar extends StatelessWidget {
  const SearchFilterBar({
    super.key,
    required this.hint,
    required this.onChanged,
    required this.onFilterTap,
    this.controller,
    this.filterActive = false,
  });

  /// "Search pantry...", "Search Recipes...".
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilterTap;
  final TextEditingController? controller;

  /// When a filter other than "All" is applied, the button turns dark green
  /// so the user can see the list is filtered.
  final bool filterActive;

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(
      borderRadius: MiseRadius.mdAll,
      borderSide: BorderSide(color: MiseColors.controlStroke),
    );

    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: MiseText.body,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: MiseText.body.copyWith(color: MiseColors.textMuted),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        prefixIcon: const Icon(MiseIcons.search, color: MiseColors.textPrimary),
        suffixIcon: Padding(
          padding: const EdgeInsets.all(MiseSpacing.xs),
          child: Tooltip(
            message: 'Filter',
            child: Material(
              color: filterActive ? MiseColors.primary : MiseColors.secondary,
              borderRadius: MiseRadius.mdAll,
              child: InkWell(
                borderRadius: MiseRadius.mdAll,
                onTap: onFilterTap,
                child: SizedBox.square(
                  dimension: 44,
                  child: Icon(
                    MiseIcons.filter,
                    color: filterActive
                        ? MiseColors.onPrimary
                        : MiseColors.primary,
                  ),
                ),
              ),
            ),
          ),
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: MiseColors.primary, width: 2),
        ),
      ),
    );
  }
}
