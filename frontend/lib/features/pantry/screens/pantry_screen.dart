import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../../../widgets/atoms/status_badge.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../../widgets/molecules/mise_dialog.dart';
import '../../../widgets/molecules/pantry_item_card.dart';
import '../../../widgets/molecules/search_filter_bar.dart';
import '../../../widgets/molecules/section_header.dart';
import '../../../widgets/molecules/success_banner.dart';
import '../models/pantry_item.dart';
import '../models/pantry_status.dart';
import '../pantry_controller.dart';
import '../widgets/pantry_filter_dialog.dart';

/// UI-01 My Pantry.
class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key});

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  /// Confirmation shown at the top after adding food.
  String? _banner;

  Future<void> _openFilter(PantryController pantry) async {
    final chosen = await showPantryFilterDialog(
      context,
      current: pantry.filter,
    );
    if (chosen != null) pantry.setFilter(chosen);
  }

  Future<void> _openAddFood() async {
    final message = await context.push<String>(AppRoutes.addFood);
    if (message != null && mounted) setState(() => _banner = message);
  }

  Future<void> _changeQuantity(PantryItem item, double quantity) async {
    try {
      await context.read<PantryController>().changeQuantity(item.id, quantity);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save the quantity. Try again.'),
        ),
      );
    }
  }

  /// Asks for confirmation, then deletes. Returns true if deleted.
  Future<bool> _confirmDelete(PantryItem item) async {
    final pantry = context.read<PantryController>();
    final ok = await showConfirmDialog(
      context,
      message: 'Are you sure you want to delete ${item.name} from your pantry?',
    );
    if (!ok) return false;
    await pantry.delete(item.id);
    if (mounted) setState(() => _banner = '${item.name} deleted from Pantry');
    return true;
  }

  /// Visible alternative to the swipe gesture (handover p. 8).
  Future<void> _showItemActions(PantryItem item) async {
    final delete = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: MiseColors.surface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(MiseSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(item.name, style: MiseText.h2),
              const SizedBox(height: MiseSpacing.xs),
              Text(
                '${formatAmount(item.quantity, item.unit)} · '
                '${item.storage.label}',
                style: MiseText.caption,
              ),
              const SizedBox(height: MiseSpacing.xl),
              MiseButton(
                label: 'Delete from pantry',
                variant: MiseButtonVariant.danger,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    if (delete ?? false) await _confirmDelete(item);
  }

  @override
  Widget build(BuildContext context) {
    final pantry = context.watch<PantryController>();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: MiseSpacing.screenHorizontal,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: MiseSpacing.xl),
              if (_banner != null) SuccessBanner(message: _banner!),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: const Text('My Pantry', style: MiseText.h1),
                    ),
                  ),
                  // Temporary: log out and gallery until Frontend B's
                  // settings exist. Never shown in release builds.
                  if (kDebugMode)
                    IconButton(
                      tooltip: 'Developer menu',
                      icon: const Icon(Icons.developer_mode_outlined),
                      onPressed: () => context.push(AppRoutes.devMenu),
                    ),
                ],
              ),
              const SizedBox(height: MiseSpacing.md),
              SearchFilterBar(
                hint: 'Search pantry...',
                onChanged: pantry.setQuery,
                onFilterTap: () => _openFilter(pantry),
                filterActive: pantry.filter != PantryFilter.all,
              ),
              const SizedBox(height: MiseSpacing.sm),
              SectionHeader(
                pantry.filter == PantryFilter.all
                    ? 'Pantry items'
                    : pantry.filter.label,
              ),
              Expanded(child: _buildList(pantry)),
              const SizedBox(height: MiseSpacing.md),
              MiseButton(label: 'Add To Pantry', onPressed: _openAddFood),
              const SizedBox(height: MiseSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(PantryController pantry) {
    if (pantry.loading && pantry.allItems.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (pantry.loadError != null) {
      return Column(
        children: [
          ErrorBanner(message: pantry.loadError!),
          MiseTextLink(label: 'Try again', onTap: pantry.load),
        ],
      );
    }
    if (pantry.allItems.isEmpty) {
      return const _EmptyState(
        text: 'Your pantry is empty.\nAdd food to start tracking it.',
      );
    }
    final items = pantry.visibleItems;
    if (items.isEmpty) {
      return _EmptyState(
        text: 'No items match your search or filter.',
        action: MiseTextLink(
          label: 'Show all items',
          onTap: () {
            pantry.setFilter(PantryFilter.all);
            pantry.setQuery('');
          },
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: MiseSpacing.sm),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: MiseSpacing.sm),
      itemBuilder: (context, index) {
        final item = items[index];
        return Dismissible(
          key: ValueKey(item.id),
          // Swipe right to delete (handover p. 8), always confirmed.
          direction: DismissDirection.startToEnd,
          confirmDismiss: (_) => _confirmDelete(item),
          background: const _DeleteBackground(),
          child: PantryItemCard(
            name: item.name,
            details: storageLine(item),
            expiry: expiryLabel(item, pantry.now),
            badge: _badges(pantry.statusesFor(item)),
            quantity: item.quantity,
            onQuantityChanged: (q) => _changeQuantity(item, q),
            onTap: () => _showItemActions(item),
          ),
        );
      },
    );
  }

  Widget _badges(Set<PantryStatus> statuses) {
    final badges = <Widget>[
      if (statuses.contains(PantryStatus.expired))
        const StatusBadge(label: 'Expired', tone: BadgeTone.danger),
      if (statuses.contains(PantryStatus.expiringSoon))
        const StatusBadge.expiringSoon(),
      if (statuses.contains(PantryStatus.lowStock))
        const StatusBadge.lowStock(),
    ];
    if (badges.isEmpty) return const StatusBadge.available();
    return Wrap(
      spacing: MiseSpacing.xs,
      runSpacing: MiseSpacing.xs,
      children: badges,
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.only(left: MiseSpacing.xl),
      decoration: const BoxDecoration(
        color: MiseColors.lowStockBg,
        borderRadius: MiseRadius.mdAll,
      ),
      child: const Row(
        children: [
          Icon(Icons.delete_outline, color: MiseColors.error),
          SizedBox(width: MiseSpacing.sm),
          Text('Delete', style: TextStyle(color: MiseColors.error)),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center, style: MiseText.bodySmall),
          ?action,
        ],
      ),
    );
  }
}
