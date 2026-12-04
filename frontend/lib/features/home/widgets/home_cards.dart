import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_icons.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/molecules/mise_card.dart';

/// Home card with a caption, a title, details and one sage button on the
/// right: "HOUSEHOLD OVERVIEW / 24 pantry items / View pantry" and
/// "Next month's plan / Open plan" (UI-08).
class HomeActionCard extends StatelessWidget {
  const HomeActionCard({
    super.key,
    this.caption,
    required this.title,
    required this.details,
    required this.actionLabel,
    required this.onAction,
  });

  /// Small uppercase line above the title, if any.
  final String? caption;
  final String title;

  /// One caption line each.
  final List<String> details;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return MiseCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (caption != null)
                  Text(caption!.toUpperCase(), style: MiseText.section),
                Text(title, style: caption == null ? MiseText.h3 : MiseText.h2),
                const SizedBox(height: 2),
                for (final line in details) Text(line, style: MiseText.caption),
              ],
            ),
          ),
          const SizedBox(width: MiseSpacing.sm),
          MiseButton(
            label: actionLabel,
            variant: MiseButtonVariant.secondary,
            expand: false,
            onPressed: onAction,
          ),
        ],
      ),
    );
  }
}

/// NEEDS ATTENTION card: "Low stock / Eggs and Milk are running low /
/// View pantry →".
class AttentionCard extends StatelessWidget {
  const AttentionCard({
    super.key,
    required this.title,
    required this.message,
    required this.onViewPantry,
  });

  final String title;
  final String message;
  final VoidCallback onViewPantry;

  @override
  Widget build(BuildContext context) {
    return MiseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: MiseText.h3),
          const SizedBox(height: 2),
          Text(message, style: MiseText.caption),
          // Text link with an arrow, 48 px tall to stay easy to tap.
          TextButton.icon(
            onPressed: onViewPantry,
            iconAlignment: IconAlignment.end,
            icon: const Icon(MiseIcons.forward, size: 18),
            label: const Text('View pantry'),
            style: TextButton.styleFrom(
              foregroundColor: MiseColors.primary,
              minimumSize: const Size(0, kMiseMinTouchTarget),
              padding: EdgeInsets.zero,
              textStyle: MiseText.bodySmall.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
