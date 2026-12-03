import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

enum BadgeTone {
  /// Sage background, dark text ("Available").
  neutral,

  /// Sage background, green text ("In pantry").
  positive,

  /// Amber ("Expiring soon", "pending").
  warning,

  /// Soft red ("Low Stock", "Missing").
  danger,
}

/// Small status label (D2 Atoms sheet: 29 px high, 8 px radius).
///
/// Status is always written out, never shown by colour alone, so it stays
/// understandable for colour-blind users.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.tone});

  const StatusBadge.available({super.key})
    : label = 'Available',
      tone = BadgeTone.neutral;

  const StatusBadge.expiringSoon({super.key})
    : label = 'Expiring soon',
      tone = BadgeTone.warning;

  const StatusBadge.lowStock({super.key})
    : label = 'Low Stock',
      tone = BadgeTone.danger;

  const StatusBadge.inPantry({super.key})
    : label = 'In pantry',
      tone = BadgeTone.positive;

  const StatusBadge.missing({super.key})
    : label = 'Missing',
      tone = BadgeTone.danger;

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      BadgeTone.neutral => (MiseColors.secondary, MiseColors.textPrimary),
      BadgeTone.positive => (MiseColors.secondary, MiseColors.primary),
      BadgeTone.warning => (MiseColors.expiringBg, MiseColors.expiringText),
      BadgeTone.danger => (MiseColors.lowStockBg, MiseColors.lowStockText),
    };

    return Container(
      constraints: const BoxConstraints(minHeight: 29),
      padding: const EdgeInsets.symmetric(
        horizontal: MiseSpacing.md - 2,
        vertical: MiseSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: MiseRadius.smAll,
      ),
      child: Text(label, style: MiseText.bodySmall.copyWith(color: foreground)),
    );
  }
}
