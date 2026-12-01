import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

/// Soft red box for an error that is not tied to one field
/// ("Incorrect username, email or password."). Announced to screen readers.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(MiseSpacing.md),
        decoration: const BoxDecoration(
          color: MiseColors.lowStockBg,
          borderRadius: MiseRadius.smAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: MiseColors.error, size: 20),
            const SizedBox(width: MiseSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: MiseText.bodySmall.copyWith(color: MiseColors.error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
