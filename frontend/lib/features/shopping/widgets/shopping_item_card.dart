import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../data/shopping_repository.dart';
import '../models/shopping_item.dart';
import '../shopping_format.dart';

/// Which buttons a card shows, from the item's status and the viewer's role
/// (UI-06). Roles only choose what is displayed: the repository still
/// refuses any action the role does not allow.
typedef ShoppingCardActions = ({
  bool claim,
  bool markBought,
  bool assign,
  bool restock,
});

ShoppingCardActions shoppingCardActions(
  ShoppingItem item,
  ShoppingActor actor,
) {
  final mine = item.assignedTo?.id == actor.user.id;
  final household = actor.role.inHousehold;
  return switch (item.status) {
    ShoppingStatus.toBuy => (
      claim: household,
      // Personal shortcut: buy directly, no claim step.
      markBought: !household,
      assign: actor.isAdmin,
      restock: false,
    ),
    ShoppingStatus.claimed => (
      claim: false,
      markBought: mine,
      // The Admin may give the task to someone else.
      assign: actor.isAdmin && !mine,
      restock: false,
    ),
    ShoppingStatus.purchasedAwaitingPantry => (
      claim: false,
      markBought: false,
      assign: false,
      restock: true,
    ),
    ShoppingStatus.restocked => (
      claim: false,
      markBought: false,
      assign: false,
      restock: false,
    ),
  };
}

/// Shopping item card (UI-06): name, amount and contributor, buyer line,
/// and the action matching its status and the viewer's role.
class ShoppingItemCard extends StatelessWidget {
  const ShoppingItemCard({
    super.key,
    required this.item,
    required this.actor,
    this.enabled = true,
    this.onTap,
    this.onClaim,
    this.onMarkBought,
    this.onAssign,
    this.onRestock,
  });

  final ShoppingItem item;
  final ShoppingActor actor;

  /// False while an action is running (prevents double taps).
  final bool enabled;

  /// Opens the edit form; null when the viewer may not edit the item.
  final VoidCallback? onTap;
  final VoidCallback? onClaim;
  final VoidCallback? onMarkBought;
  final VoidCallback? onAssign;
  final VoidCallback? onRestock;

  VoidCallback? _ifEnabled(VoidCallback? action) => enabled ? action : null;

  @override
  Widget build(BuildContext context) {
    final actions = shoppingCardActions(item, actor);
    final meId = actor.user.id;
    final buyerLine = shoppingBuyerLine(item, meId: meId);
    final priority = item.priority;

    final Widget? trailing = actions.markBought
        ? MiseButton(
            label: 'Mark bought',
            size: MiseButtonSize.small,
            expand: false,
            onPressed: _ifEnabled(onMarkBought),
          )
        : actions.claim
        ? MiseButton(
            label: "I'll buy this",
            variant: MiseButtonVariant.secondary,
            size: MiseButtonSize.small,
            expand: false,
            onPressed: _ifEnabled(onClaim),
          )
        : null;

    return MiseCard(
      onTap: _ifEnabled(onTap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: MiseText.h3),
                    const SizedBox(height: 2),
                    Text(
                      [
                        shoppingDetailsLine(
                          item,
                          meId: meId,
                          personal: !actor.role.inHousehold,
                        ),
                        ?priority?.label,
                      ].join(' · '),
                      style: MiseText.caption,
                    ),
                    if (item.notes != null)
                      Text(
                        item.notes!,
                        style: MiseText.caption.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    if (buyerLine != null)
                      Text(
                        buyerLine,
                        style: MiseText.caption.copyWith(
                          color: MiseColors.primary,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: MiseSpacing.sm),
                trailing,
              ],
            ],
          ),
          if (actions.assign)
            Align(
              alignment: Alignment.centerRight,
              child: MiseTextLink(
                label: item.status == ShoppingStatus.claimed
                    ? 'Reassign buyer'
                    : 'Assign buyer',
                onTap: _ifEnabled(onAssign),
              ),
            ),
          if (actions.restock) ...[
            const SizedBox(height: MiseSpacing.sm),
            MiseButton(
              label: 'Add details & save to Pantry',
              size: MiseButtonSize.small,
              onPressed: _ifEnabled(onRestock),
            ),
          ],
        ],
      ),
    );
  }
}
