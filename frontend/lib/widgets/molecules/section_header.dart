import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

/// Uppercase section caption: "PANTRY ITEMS", "SUGGESTED RECIPES",
/// "TO BUY". Marked as a header for screen readers.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;

  /// Optional widget on the right (e.g. a count).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: MiseSpacing.sm,
        bottom: MiseSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title.toUpperCase(), style: MiseText.section),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
