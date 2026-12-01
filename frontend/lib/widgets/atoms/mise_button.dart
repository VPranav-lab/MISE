import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

enum MiseButtonVariant {
  /// Dark green: the main action of a screen ("Add to Pantry", "Save").
  primary,

  /// Sage: secondary actions ("Cancel", "Add missing items").
  secondary,

  /// Red: destructive confirmation ("Delete").
  danger,
}

enum MiseButtonSize {
  /// 52 px tall, used for screen and form actions.
  regular,

  /// 36 px tall, used inside cards ("I'll buy this", "Mark bought").
  small,
}

/// MISE button atom (D2 Atoms sheet: 52 px high, 12 px radius).
///
/// The button is disabled when [onPressed] is null, as in Flutter's own
/// buttons. While [loading] is true it shows a spinner and ignores taps,
/// which prevents double submissions of forms.
class MiseButton extends StatelessWidget {
  const MiseButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = MiseButtonVariant.primary,
    this.size = MiseButtonSize.regular,
    this.expand = true,
    this.icon,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final MiseButtonVariant variant;
  final MiseButtonSize size;

  /// Take the full available width (default) or only what the label needs.
  final bool expand;
  final IconData? icon;
  final bool loading;

  bool get _small => size == MiseButtonSize.small;

  @override
  Widget build(BuildContext context) {
    final (background, pressed, foreground) = switch (variant) {
      MiseButtonVariant.primary => (
        MiseColors.primary,
        MiseColors.primaryPressed,
        MiseColors.onPrimary,
      ),
      MiseButtonVariant.secondary => (
        MiseColors.secondary,
        MiseColors.secondaryPressed,
        MiseColors.primary,
      ),
      MiseButtonVariant.danger => (
        MiseColors.error,
        MiseColors.errorPressed,
        MiseColors.onPrimary,
      ),
    };

    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        Size(expand ? double.infinity : 0, _small ? 36 : 52),
      ),
      // Small buttons stay at least 48 px tappable thanks to Material's
      // tap-target padding, even if they look 36 px tall.
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: _small ? MiseSpacing.md : MiseSpacing.lg,
        ),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: _small ? MiseRadius.smAll : MiseRadius.mdAll,
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return MiseColors.disabled;
        if (states.contains(WidgetState.pressed)) return pressed;
        return background;
      }),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? MiseColors.disabledText
            : foreground,
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(0),
      textStyle: WidgetStatePropertyAll(
        _small
            ? MiseText.caption.copyWith(fontWeight: FontWeight.w500)
            : MiseText.button,
      ),
    );

    final Widget child;
    if (loading) {
      child = SizedBox.square(
        dimension: _small ? 14 : 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
      );
    } else if (icon != null) {
      child = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: MiseSpacing.sm),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      );
    } else {
      child = Text(label, overflow: TextOverflow.ellipsis);
    }

    return FilledButton(
      onPressed: loading ? () {} : onPressed,
      style: style,
      child: child,
    );
  }
}
