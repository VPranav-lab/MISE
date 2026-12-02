import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_icons.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

/// One destination of the [MiseBottomBar].
class MiseTab {
  const MiseTab({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

/// The four root tabs of MISE, in the D2 order (handover p. 3).
const miseRootTabs = [
  MiseTab(label: 'Pantry', icon: MiseIcons.navPantry),
  MiseTab(label: 'Recipes', icon: MiseIcons.navRecipes),
  MiseTab(label: 'List', icon: MiseIcons.navList),
  MiseTab(label: 'Home', icon: MiseIcons.navHome),
];

/// Root navigation bar (D2 "Base Screen", BottomBar organism).
///
/// Exactly one tab is selected: dark green tile with white icon and label.
/// The others are flat on the screen background with green icon and label.
/// Measured on the 402 × 100 px D2 frame: 12 px side padding, 20 px top
/// padding, tiles 60 px high with 12 px corners and 8 px gaps.
class MiseBottomBar extends StatelessWidget {
  const MiseBottomBar({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    this.tabs = miseRootTabs,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final List<MiseTab> tabs;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MiseColors.background,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.md,
            MiseSpacing.lg,
            MiseSpacing.md,
            MiseSpacing.lg,
          ),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: MiseSpacing.sm),
                Expanded(
                  child: _TabTile(
                    tab: tabs[i],
                    selected: i == currentIndex,
                    onTap: () => onSelected(i),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TabTile extends StatelessWidget {
  const _TabTile({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final MiseTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? MiseColors.onPrimary : MiseColors.primary;
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? MiseColors.primary : MiseColors.background,
        borderRadius: MiseRadius.mdAll,
        child: InkWell(
          borderRadius: MiseRadius.mdAll,
          onTap: onTap,
          child: SizedBox(
            height: 60,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(tab.icon, size: 20, color: foreground),
                const SizedBox(height: MiseSpacing.xs),
                Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MiseText.caption.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
