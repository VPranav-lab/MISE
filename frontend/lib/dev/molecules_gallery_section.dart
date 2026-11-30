import 'package:material_ui/material_ui.dart';

import '../core/theme/mise_spacing.dart';
import '../widgets/atoms/mise_button.dart';
import '../widgets/atoms/mise_chip.dart';
import '../widgets/atoms/status_badge.dart';
import '../widgets/molecules/back_link.dart';
import '../widgets/molecules/ingredient_row.dart';
import '../widgets/molecules/mise_dialog.dart';
import '../widgets/molecules/pantry_item_card.dart';
import '../widgets/molecules/recipe_card.dart';
import '../widgets/molecules/search_filter_bar.dart';
import '../widgets/molecules/section_header.dart';
import '../widgets/molecules/success_banner.dart';

/// Molecules with D2 sample data, to compare with the final UI screens.
class MoleculesGallerySection extends StatefulWidget {
  const MoleculesGallerySection({super.key});

  @override
  State<MoleculesGallerySection> createState() =>
      _MoleculesGallerySectionState();
}

class _MoleculesGallerySectionState extends State<MoleculesGallerySection> {
  double _eggs = 2;
  double _milk = 2;
  String _filter = 'All';

  void _openFilter() {
    showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => MiseDialog(
          title: 'Filter pantry items',
          child: Wrap(
            spacing: MiseSpacing.sm,
            runSpacing: MiseSpacing.sm,
            children: [
              for (final f in const ['All', 'Expiring soon', 'Low stock'])
                MiseChip(
                  label: f,
                  selected: f == _filter,
                  onTap: () {
                    setState(() => _filter = f);
                    setDialogState(() {});
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: MiseSpacing.sm);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Molecules'),
        BackLink(label: 'Back to Pantry list', onTap: () {}),
        const SuccessBanner(message: 'Apple juice added to Pantry!'),
        gap,
        SearchFilterBar(
          hint: 'Search pantry...',
          onChanged: (_) {},
          onFilterTap: _openFilter,
          filterActive: _filter != 'All',
        ),
        const SectionHeader('Pantry items'),
        PantryItemCard(
          name: 'Eggs',
          details: 'Fridge · Min 3',
          expiry: 'Expires in 5 days',
          badge: const StatusBadge.lowStock(),
          quantity: _eggs,
          onQuantityChanged: (v) => setState(() => _eggs = v),
        ),
        gap,
        PantryItemCard(
          name: 'Milk',
          details: 'Fridge · Min 1',
          expiry: 'Expires in 2 days',
          badge: const StatusBadge.expiringSoon(),
          quantity: _milk,
          onQuantityChanged: (v) => setState(() => _milk = v),
        ),
        const SectionHeader('Suggested recipes'),
        RecipeCard(
          title: 'Creamy Spinach Pasta',
          meta: '20 Min · Easy',
          availability: 'Missing 2 ingredients',
          reason: 'uses some ingredients you have',
          onView: () {},
          onAddMissing: () {},
        ),
        const SectionHeader('Ingredients'),
        const IngredientRow(name: 'Eggs', amount: '2 pieces', inPantry: true),
        gap,
        const IngredientRow(
          name: 'Oil',
          amount: '2 tablespoons',
          inPantry: false,
        ),
        gap,
        MiseButton(
          label: 'Open delete confirmation',
          variant: MiseButtonVariant.secondary,
          onPressed: () => showConfirmDialog(
            context,
            message: 'Are you sure you want to delete Rice from your pantry?',
          ),
        ),
        const SizedBox(height: MiseSpacing.xxl),
      ],
    );
  }
}
