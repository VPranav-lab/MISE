import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../widgets/organisms/mise_bottom_bar.dart';

/// The main app frame: the active root tab above the [MiseBottomBar].
///
/// Each tab keeps its own navigation stack ([StatefulNavigationShell]), so
/// switching tabs and coming back returns to where the user was. Tapping
/// the tab that is already selected goes back to its first page.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final current = navigationShell.currentIndex;
    return Scaffold(
      backgroundColor: MiseColors.background,
      body: navigationShell,
      bottomNavigationBar: MiseBottomBar(
        currentIndex: current,
        onSelected: (index) =>
            navigationShell.goBranch(index, initialLocation: index == current),
      ),
    );
  }
}
