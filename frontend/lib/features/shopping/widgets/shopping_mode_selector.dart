import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../models/shopping_item.dart';

/// "Quick Shopping | Monthly Plan" switch at the top of the Shopping List
/// (UI-06): two large tiles, the selected one dark green.
class ShoppingModeSelector extends StatelessWidget {
  const ShoppingModeSelector({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final ShoppingListType selected;

  /// Null disables the switch.
  final ValueChanged<ShoppingListType>? onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final type in ShoppingListType.values) ...[
          if (type != ShoppingListType.values.first)
            const SizedBox(width: MiseSpacing.sm),
          Expanded(
            child: _Tile(type: type, parent: this),
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.type, required this.parent});

  final ShoppingListType type;
  final ShoppingModeSelector parent;

  @override
  Widget build(BuildContext context) {
    final selected = parent.selected == type;
    final onSelected = parent.onSelected;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? MiseColors.primary : MiseColors.secondary,
        borderRadius: MiseRadius.mdAll,
        child: InkWell(
          borderRadius: MiseRadius.mdAll,
          onTap: onSelected == null || selected ? null : () => onSelected(type),
          child: SizedBox(
            height: 52,
            child: Center(
              child: Text(
                type.label,
                style: MiseText.body.copyWith(
                  color: selected ? MiseColors.onPrimary : MiseColors.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
