import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/molecules/mise_card.dart';

/// One of the three onboarding options (handover p. 16): off-white card,
/// sage icon surface, title, short explanation and a chevron.
///
/// The whole card is the tap target and is announced as one button.
class OnboardingChoiceCard extends StatelessWidget {
  const OnboardingChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onTap;

  /// Small pill under the description ("1 invitation waiting").
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: [title, description, ?badge].join('. '),
      excludeSemantics: true,
      child: MiseCard(
        onTap: onTap,
        padding: const EdgeInsets.all(MiseSpacing.lg),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: MiseColors.secondary,
                borderRadius: MiseRadius.mdAll,
              ),
              child: Icon(icon, color: MiseColors.primary),
            ),
            const SizedBox(width: MiseSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: MiseText.h3),
                  const SizedBox(height: MiseSpacing.xs),
                  Text(description, style: MiseText.bodySmall),
                  if (badge != null) ...[
                    const SizedBox(height: MiseSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: MiseSpacing.sm,
                        vertical: 2,
                      ),
                      decoration: const BoxDecoration(
                        color: MiseColors.secondary,
                        borderRadius: MiseRadius.smAll,
                      ),
                      child: Text(
                        badge!,
                        style: MiseText.caption.copyWith(
                          color: MiseColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: MiseSpacing.sm),
            const Icon(Icons.chevron_right, color: MiseColors.textMuted),
          ],
        ),
      ),
    );
  }
}
