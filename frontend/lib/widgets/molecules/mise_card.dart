import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_spacing.dart';

/// Off-white card with the thin grey outline used by every list item in
/// the D2 screens (12 px radius, 12 px inner padding).
class MiseCard extends StatelessWidget {
  const MiseCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPressStart,
    this.onLongPressEnd,
    this.padding = const EdgeInsets.all(MiseSpacing.md),
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Long-press callbacks with start/end, so a preview can open on press and
  /// close on release (recipe quick preview).
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressEndCallback? onLongPressEnd;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    Widget content = Padding(padding: padding, child: child);

    if (onLongPressStart != null || onLongPressEnd != null) {
      content = GestureDetector(
        onLongPressStart: onLongPressStart,
        onLongPressEnd: onLongPressEnd,
        child: content,
      );
    }

    return Material(
      color: MiseColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: MiseRadius.mdAll,
        side: BorderSide(color: MiseColors.controlStroke),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
