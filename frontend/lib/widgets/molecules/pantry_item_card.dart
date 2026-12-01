import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';
import '../atoms/image_placeholder.dart';
import '../atoms/quantity_stepper.dart';
import 'mise_card.dart';

/// One pantry item (UI-01): photo, name, storage · minimum, expiry,
/// status badge and − / quantity / + controls.
///
/// It only displays what it is given; computing the status (low stock,
/// expiring soon) is the job of the pantry logic, not of the widget.
class PantryItemCard extends StatelessWidget {
  const PantryItemCard({
    super.key,
    required this.name,
    required this.details,
    required this.quantity,
    required this.onQuantityChanged,
    this.expiry,
    this.badge,
    this.onTap,
  });

  /// "Eggs".
  final String name;

  /// "Fridge · Min 3".
  final String details;

  /// "Expires in 5 days" (null when the item has no expiry date).
  final String? expiry;

  /// Usually a [StatusBadge] (Low Stock, Expiring soon, Available).
  final Widget? badge;
  final double quantity;
  final ValueChanged<double>? onQuantityChanged;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return MiseCard(
      onTap: onTap,
      child: Row(
        children: [
          const ImagePlaceholder(),
          const SizedBox(width: MiseSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: MiseText.h3, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(details, style: MiseText.caption),
                if (expiry != null) Text(expiry!, style: MiseText.caption),
                if (badge != null) ...[
                  const SizedBox(height: MiseSpacing.xs),
                  badge!,
                ],
              ],
            ),
          ),
          const SizedBox(width: MiseSpacing.xs),
          QuantityStepper(
            value: quantity,
            onChanged: onQuantityChanged,
            semanticLabel: name,
          ),
        ],
      ),
    );
  }
}
