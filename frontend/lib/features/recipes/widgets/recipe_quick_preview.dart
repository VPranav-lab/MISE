import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../models/recipe.dart';

/// Long-press preview (D2 "Recipe Quick Preview"): ingredients and the
/// five-step process. It opens while the finger is down and closes on
/// release; it has no buttons or badges (handover p. 10).
///
/// Usage: `final preview = RecipeQuickPreview.show(context, recipe);`
/// then `preview.close()` when the long press ends.
class RecipeQuickPreview {
  RecipeQuickPreview._(this._entry);

  final OverlayEntry _entry;
  bool _closed = false;

  static RecipeQuickPreview show(BuildContext context, Recipe recipe) {
    final entry = OverlayEntry(builder: (_) => _PreviewCard(recipe: recipe));
    Overlay.of(context).insert(entry);
    return RecipeQuickPreview._(entry);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _entry.remove();
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final ingredients = recipe.ingredients
        .map((i) => '${i.amountLabel} ${i.name.toLowerCase()}')
        .join(', ');
    return IgnorePointer(
      child: ColoredBox(
        color: Colors.black38,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(MiseSpacing.screenHorizontal),
              child: Material(
                color: MiseColors.surface,
                borderRadius: MiseRadius.lgAll,
                child: Padding(
                  padding: const EdgeInsets.all(MiseSpacing.xl),
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(recipe.title, style: MiseText.h2),
                        const SizedBox(height: MiseSpacing.md),
                        Text(
                          'Ingredients: $ingredients',
                          style: MiseText.bodySmall,
                        ),
                        const SizedBox(height: MiseSpacing.lg),
                        const Text('Quick cooking process', style: MiseText.h3),
                        const SizedBox(height: MiseSpacing.sm),
                        for (var i = 0; i < recipe.steps.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: MiseSpacing.xs,
                            ),
                            child: Text(
                              '${i + 1}. ${recipe.steps[i].title}',
                              style: MiseText.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
