import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_icons.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';
import '../atoms/mise_button.dart';

/// Centered card overlay used by the D2 dialogs (filters, barcode result,
/// invitations): title, close X, content and optional actions.
class MiseDialog extends StatelessWidget {
  const MiseDialog({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.showClose = true,
  });

  final String title;
  final Widget child;

  /// Laid out side by side, each taking the same width (Cancel | Confirm).
  final List<Widget> actions;
  final bool showClose;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: MiseColors.surface,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: MiseSpacing.screenHorizontal,
        vertical: MiseSpacing.xl,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: MiseRadius.mdAll,
        side: BorderSide(color: MiseColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(MiseSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: MiseText.h2)),
                if (showClose)
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(MiseIcons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
              ],
            ),
            const SizedBox(height: MiseSpacing.md),
            Flexible(child: SingleChildScrollView(child: child)),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: MiseSpacing.xl),
              Row(
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(width: MiseSpacing.md),
                    Expanded(child: actions[i]),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Asks a yes/no question before a destructive action ("Are you sure you
/// want to delete Rice from your pantry?"). Returns true only if the user
/// confirms; Cancel, the back button and tapping outside all return false.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String message,
  String confirmLabel = 'Delete',
  String cancelLabel = 'Cancel',
  bool destructive = true,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: MiseColors.surface,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: MiseSpacing.screenHorizontal,
      ),
      shape: const RoundedRectangleBorder(borderRadius: MiseRadius.lgAll),
      child: Padding(
        padding: const EdgeInsets.all(MiseSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(message, style: MiseText.h2),
            const SizedBox(height: MiseSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: MiseButton(
                    label: cancelLabel,
                    variant: MiseButtonVariant.secondary,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: MiseSpacing.md),
                Expanded(
                  child: MiseButton(
                    label: confirmLabel,
                    variant: destructive
                        ? MiseButtonVariant.danger
                        : MiseButtonVariant.primary,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}
