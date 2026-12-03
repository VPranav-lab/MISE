import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../../widgets/molecules/section_header.dart';
import '../../household/data/household_repository.dart';
import '../data/shopping_repository.dart';
import '../models/plan_month.dart';
import '../models/shopping_item.dart';
import '../screens/shopping_item_form_screen.dart';
import '../shopping_controller.dart';
import 'assign_buyer_dialog.dart';
import 'shopping_item_card.dart';

/// The sections TO BUY, ASSIGNED / CLAIMED (household only) and
/// PURCHASED — ADD TO PANTRY, shared by Quick Shopping (UI-06) and the
/// Monthly Plan (UI-07): both lists use the same lifecycle, so the same
/// cards and actions.
///
/// Card actions run here. Pages opened from a card (edit form, restock
/// form) pop with a confirmation, handed to [onMessage] for the page's
/// success banner.
class ShoppingSectionsView extends StatelessWidget {
  const ShoppingSectionsView({
    super.key,
    required this.list,
    this.month,
    required this.onMessage,
  }) : assert(
         list == ShoppingListType.quick || month != null,
         'a Monthly Plan section needs its month',
       );

  final ShoppingListType list;

  /// The plan shown, for [ShoppingListType.monthly].
  final PlanMonth? month;
  final ValueChanged<String> onMessage;

  /// Only the contributor or the Admin edits, before the purchase (the
  /// repository enforces the same rule).
  static bool canEdit(ShoppingItem item, ShoppingActor actor) =>
      (item.status == ShoppingStatus.toBuy ||
          item.status == ShoppingStatus.claimed) &&
      (!actor.role.inHousehold ||
          actor.isAdmin ||
          item.addedBy.id == actor.user.id);

  @override
  Widget build(BuildContext context) {
    final shopping = context.watch<ShoppingController>();
    if (shopping.loading && shopping.allItems.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(MiseSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (shopping.loadError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErrorBanner(message: shopping.loadError!),
          MiseTextLink(label: 'Try again', onTap: shopping.load),
        ],
      );
    }

    final actor = shopping.actor;
    final sections = shopping.sectionsFor(list, month: month);

    Widget card(ShoppingItem item) => Padding(
      padding: const EdgeInsets.only(bottom: MiseSpacing.sm),
      child: ShoppingItemCard(
        key: ValueKey(item.id),
        item: item,
        actor: actor,
        enabled: !shopping.busy,
        onTap: canEdit(item, actor)
            ? () => _open(
                context,
                AppRoutes.shoppingItem,
                ShoppingItemFormArgs(item: item),
              )
            : null,
        onClaim: () => _act(context, () => shopping.claim(item)),
        onMarkBought: () => _act(context, () => shopping.markBought(item)),
        onAssign: () => _assign(context, item),
        onRestock: () => _open(context, AppRoutes.restock, item),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('To buy'),
        if (sections.toBuy.isEmpty)
          const _EmptySection('Nothing to buy right now.')
        else
          ...sections.toBuy.map(card),
        // Personal Use: no claim step, so no ASSIGNED / CLAIMED section.
        if (!shopping.isPersonal) ...[
          const SectionHeader('Assigned / Claimed'),
          if (sections.claimed.isEmpty)
            const _EmptySection('No item is claimed yet.')
          else
            ...sections.claimed.map(card),
        ],
        if (sections.purchased.isNotEmpty) ...[
          const SectionHeader('Purchased — Add to Pantry'),
          ...sections.purchased.map(card),
        ],
      ],
    );
  }

  /// Pushes a secondary page; its confirmation goes to the banner.
  Future<void> _open(BuildContext context, String route, Object extra) async {
    final message = await context.push<String>(route, extra: extra);
    if (message != null) onMessage(message);
  }

  /// Runs a card action; a refusal is explained in a snackbar.
  Future<void> _act(
    BuildContext context,
    Future<Object?> Function() action,
  ) async {
    // Read before the await: the card may be rebuilt elsewhere meanwhile.
    final messenger = ScaffoldMessenger.of(context);
    void show(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));
    try {
      await action();
    } on ShoppingException catch (e) {
      show(e.error.message);
    } on Object {
      show('Could not update the list. Try again.');
    }
  }

  Future<void> _assign(BuildContext context, ShoppingItem item) async {
    final shopping = context.read<ShoppingController>();
    final households = context.read<HouseholdRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final me = shopping.actor.user;
    try {
      // Members are read when needed: they may have changed since.
      final household = (await households.load(me)).household;
      if (!context.mounted || household == null) return;
      final buyer = await showAssignBuyerDialog(
        context,
        itemName: item.name,
        members: household.members,
        meId: me.id,
        currentBuyerId: item.assignedTo?.id,
      );
      if (buyer != null && context.mounted) {
        await _act(context, () => shopping.assign(item, buyer));
      }
    } on Object {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not load the household members.')),
      );
    }
  }
}

class _EmptySection extends StatelessWidget {
  const _EmptySection(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: MiseSpacing.sm),
    child: Text(text, style: MiseText.caption),
  );
}
