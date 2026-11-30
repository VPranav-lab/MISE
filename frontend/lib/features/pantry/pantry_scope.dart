import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/session/session_controller.dart';
import 'data/local_pantry_repository.dart';
import 'data/pantry_repository.dart';
import 'pantry_controller.dart';

/// Provides the [PantryController] of the active workspace to the Pantry
/// pages (list, Add Food) and, later, to Recipes and Frontend B's restock.
///
/// Keyed by workspace: joining or leaving a household creates a fresh
/// controller, so data of one workspace is never shown in another.
class PantryScope extends StatelessWidget {
  const PantryScope({super.key, required this.child, this.repositoryBuilder});

  final Widget child;

  /// Lets tests inject a repository.
  final PantryRepository Function(String workspaceId)? repositoryBuilder;

  @override
  Widget build(BuildContext context) {
    final workspaceId =
        context.select<SessionController, String?>(
          (s) => s.account?.workspace.workspaceId,
        ) ??
        'none';
    return ChangeNotifierProvider<PantryController>(
      key: ValueKey(workspaceId),
      create: (_) => PantryController(
        repositoryBuilder?.call(workspaceId) ??
            LocalPantryRepository(
              prefs: SharedPreferencesAsync(),
              workspaceId: workspaceId,
            ),
      )..load(),
      child: child,
    );
  }
}
