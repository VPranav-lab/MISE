import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../data/household_repository.dart';
import '../household_controller.dart';

/// Gives [child] its own [HouseholdController], already loading.
///
/// Used by Home and by the household pages opened from it. Each page gets a
/// fresh controller: the household changes rarely, and a fresh load always
/// shows the latest members and invitations.
///
/// The controller is created again when the workspace changes (household
/// created, joined, left...). `WorkspaceScope`'s key is not enough for
/// that: the pages live in go_router navigators that have a GlobalKey, so
/// Flutter moves their state to the new subtree instead of rebuilding it,
/// and Home would keep the controller of the previous workspace.
class HouseholdProvider extends StatelessWidget {
  const HouseholdProvider({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final workspaceId = context.select<SessionController, String?>(
      (s) => s.account?.workspace.workspaceId,
    );
    return ChangeNotifierProvider(
      key: ValueKey(workspaceId),
      create: (context) => HouseholdController(
        repository: context.read<HouseholdRepository>(),
        session: context.read<SessionController>(),
      )..load(),
      child: child,
    );
  }
}
