import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';
import '../atoms/image_placeholder.dart';
import '../atoms/mise_button.dart';
import 'mise_card.dart';

/// Suggested recipe (UI-03): photo, title, "20 Min · Easy", availability,
/// sage "Why suggested" line, "View recipe" and optional "Add missing items".
///
/// A normal tap opens the details; a long press opens the quick preview
/// and the preview closes when the finger is released (handover p. 10).
class RecipeCard extends StatelessWidget {
  const RecipeCard({
    super.key,
    required this.title,
    required this.meta,
    required this.availability,
    required this.reason,
    required this.onView,
    this.onAddMissing,
    this.onLongPressStart,
    this.onLongPressEnd,
  });

  final String title;

  /// "20 Min · Easy".
  final String meta;

  /// "Uses 2 pantry items" or "Missing 2 ingredients".
  final String availability;

  /// Explanation of why the recipe is suggested.
  final String reason;
  final VoidCallback onView;

  /// Shown only when ingredients are missing.
  final VoidCallback? onAddMissing;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressEndCallback? onLongPressEnd;

  @override
  Widget build(BuildContext context) {
    return MiseCard(
      onTap: onView,
      onLongPressStart: onLongPressStart,
      onLongPressEnd: onLongPressEnd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ImagePlaceholder(size: 80),
              const SizedBox(width: MiseSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: MiseText.h3),
                    const SizedBox(height: 2),
                    Text(meta, style: MiseText.caption),
                    Text(availability, style: MiseText.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: MiseSpacing.md),
          ReasonBanner(text: 'Why suggested: $reason'),
          const SizedBox(height: MiseSpacing.md),
          MiseButton(label: 'View recipe', onPressed: onView),
          if (onAddMissing != null) ...[
            const SizedBox(height: MiseSpacing.md),
            MiseButton(
              label: 'Add missing items',
              variant: MiseButtonVariant.secondary,
              onPressed: onAddMissing,
            ),
          ],
        ],
      ),
    );
  }
}

/// Sage strip that explains a recommendation ("Why suggested: …").
/// Explaining suggestions is part of FR4 (adaptive, transparent recipes).
class ReasonBanner extends StatelessWidget {
  const ReasonBanner({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 33),
      padding: const EdgeInsets.symmetric(
        horizontal: MiseSpacing.md,
        vertical: MiseSpacing.sm,
      ),
      decoration: const BoxDecoration(
        color: MiseColors.secondary,
        borderRadius: MiseRadius.smAll,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: MiseText.bodySmall.copyWith(color: MiseColors.primary),
      ),
    );
  }
}
