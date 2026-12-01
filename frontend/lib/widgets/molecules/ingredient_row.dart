import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_text.dart';
import '../atoms/status_badge.dart';
import 'mise_card.dart';

/// Ingredient line in Recipe Details (UI-04): name, amount and an
/// "In pantry" / "Missing" badge.
class IngredientRow extends StatelessWidget {
  const IngredientRow({
    super.key,
    required this.name,
    required this.amount,
    required this.inPantry,
  });

  final String name;

  /// "2 pieces", "1 handful", "2 tablespoons".
  final String amount;
  final bool inPantry;

  @override
  Widget build(BuildContext context) {
    return MiseCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: MiseText.h3),
                Text(amount, style: MiseText.caption),
              ],
            ),
          ),
          inPantry ? const StatusBadge.inPantry() : const StatusBadge.missing(),
        ],
      ),
    );
  }
}
