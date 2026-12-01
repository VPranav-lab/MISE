import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_icons.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

/// Green confirmation line shown at the top of a screen after an action
/// ("✓ Apple juice added to Pantry!", "✓ Invitation sent successfully!").
///
/// It is announced to screen readers as a live region, so the confirmation
/// is not only visual.
class SuccessBanner extends StatelessWidget {
  const SuccessBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: MiseSpacing.xs),
        child: Row(
          children: [
            const Icon(MiseIcons.check, color: MiseColors.primary, size: 22),
            const SizedBox(width: MiseSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: MiseText.body.copyWith(
                  color: MiseColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
