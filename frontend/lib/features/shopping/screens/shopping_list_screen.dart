import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../../widgets/molecules/section_header.dart';
import '../../../widgets/molecules/success_banner.dart';
import '../../household/data/household_repository.dart';
import '../data/shopping_repository.dart';
import '../models/shopping_item.dart';
import '../shopping_controller.dart';
import '../widgets/assign_buyer_dialog.dart';
import '../widgets/quick_add_bar.dart';
import '../widgets/shopping_item_card.dart';
import '../widgets/shopping_mode_selector.dart';
import 'shopping_item_form_screen.dart';

/// Root "List" tab, Quick Shopping (UI-06): quick add, then the sections
/// TO BUY, ASSIGNED / CLAIMED (household only) and PURCHASED — ADD TO
/// PANTRY, each card with the action matching its status and role.
class ShoppingListScreen extends StatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  /// Confirmation shown at the top after the details form.
  String? _banner;

  Future<void> _openForm(ShoppingItemFormArgs args) async {
    final message = await context.push<String>(
      AppRoutes.shoppingItem,
      extra: args,
    );
    if (message != null && mounted) setState(() => _banner = message);
  }

  /// Runs a card action; a refusal is explained in a snackbar.
  Future<void> _act(Future<Object?> Function() action) async {
    try {
      await action();
    } on ShoppingException catch (e) {
      _showMessage(e.error.message);
    } on Object {
      _showMessage('Could not update the list. Try again.');
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _assign(ShoppingItem item) async {
    final shopping = context.read<ShoppingController>();
    final households = context.read<HouseholdRepository>();
    final me = shopping.actor.user;
    try {
      // Members are read when needed: they may have changed since.
      final household = (await households.load(me)).household;
      if (!mounted || household == null) return;
      final buyer = await showAssignBuyerDialog(
        context,
        itemName: item.name,
        members: household.members,
        meId: me.id,
        currentBuyerId: item.assignedTo?.id,
      );
      if (buyer != null) await _act(() => shopping.assign(item, buyer));
    } on Object {
      _showMessage('Could not load the household members.');
    }
  }

  /// Only the contributor or the Admin edits, before the purchase (the
  /// repository enforces the same rule).
  static bool _canEdit(ShoppingItem item, ShoppingActor actor) =>
      (item.status == ShoppingStatus.toBuy ||
          item.status == ShoppingStatus.claimed) &&
      (!actor.role.inHousehold ||
          actor.isAdmin ||
          item.addedBy.id == actor.user.id);

  @override
  Widget build(BuildContext context) {
    final shopping = context.watch<ShoppingController>();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.screenHorizontal,
            MiseSpacing.xl,
            MiseSpacing.screenHorizontal,
            MiseSpacing.xl,
          ),
          children: [
            Semantics(
              header: true,
              child: const Text('Shopping List', style: MiseText.h1),
            ),
            const SizedBox(height: MiseSpacing.lg),
            ShoppingModeSelector(
              selected: ShoppingListType.quick,
              // The Monthly Plan screen is the next objective.
              onSelected: (_) =>
                  _showMessage('The Monthly Plan is coming soon.'),
            ),
            const SizedBox(height: MiseSpacing.lg),
            QuickAddBar(
              onAdd: (name) =>
                  _openForm(ShoppingItemFormArgs(initialName: name)),
            ),
            const SizedBox(height: MiseSpacing.sm),
            const Text(
              'Recipe ingredients can also be added from Recipes.',
              style: MiseText.caption,
            ),
            if (_banner != null) ...[
              const SizedBox(height: MiseSpacing.sm),
              SuccessBanner(message: _banner!),
            ],
            const SizedBox(height: MiseSpacing.sm),
            ..._sections(shopping),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections(ShoppingController shopping) {
    if (shopping.loading && shopping.allItems.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(MiseSpacing.xl),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (shopping.loadError != null) {
      return [
        ErrorBanner(message: shopping.loadError!),
        MiseTextLink(label: 'Try again', onTap: shopping.load),
      ];
    }
    final actor = shopping.actor;
    final sections = shopping.sectionsFor(ShoppingListType.quick);

    Widget card(ShoppingItem item) => Padding(
      padding: const EdgeInsets.only(bottom: MiseSpacing.sm),
      child: ShoppingItemCard(
        key: ValueKey(item.id),
        item: item,
        actor: actor,
        enabled: !shopping.busy,
        onTap: _canEdit(item, actor)
            ? () => _openForm(ShoppingItemFormArgs(item: item))
            : null,
        onClaim: () => _act(() => shopping.claim(item)),
        onMarkBought: () => _act(() => shopping.markBought(item)),
        onAssign: () => _assign(item),
        // Restock to Pantry is wired in the next objective.
        onRestock: null,
      ),
    );

    return [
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
    ];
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
