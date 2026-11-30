import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_icons.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

/// Green "← Back to …" link at the top of secondary pages.
///
/// Secondary pages have no bottom bar (handover p. 3), so this link is
/// their visible way back. Defaults to popping the current route.
class BackLink extends StatelessWidget {
  const BackLink({super.key, required this.label, this.onTap});

  /// "Back to Pantry list", "Back to Recipes"...
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        borderRadius: MiseRadius.smAll,
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMiseMinTouchTarget),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(MiseIcons.back, color: MiseColors.primary, size: 22),
              const SizedBox(width: MiseSpacing.md),
              Text(
                label,
                style: MiseText.bodySmall.copyWith(color: MiseColors.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
