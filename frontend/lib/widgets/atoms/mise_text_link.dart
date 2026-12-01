import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

/// Green text action ("Forgot password?", "Resend code"), with a full
/// 48 px touch target even though it looks like plain text.
class MiseTextLink extends StatelessWidget {
  const MiseTextLink({super.key, required this.label, required this.onTap});

  final String label;

  /// Null disables the link (e.g. resend during the cooldown).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: MiseColors.primary,
        disabledForegroundColor: MiseColors.disabledText,
        minimumSize: const Size(0, kMiseMinTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: MiseSpacing.sm),
        textStyle: MiseText.bodySmall.copyWith(fontWeight: FontWeight.w500),
      ),
      child: Text(label),
    );
  }
}
