import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/theme/mise_colors.dart';
import '../data/household_repository.dart';
import '../models/household_user.dart';
import '../workspace_resolver.dart';

/// Shows [child] only once the session points at the right workspace.
///
/// The backend does not know households yet, so after login or at launch
/// the session always says "Personal". This gate reads the household
/// stored on the device once per signed-in user and, if needed, switches
/// the session to it before the Pantry is built — so a household member
/// never sees their personal pantry flash first.
class WorkspaceSyncGate extends StatefulWidget {
  const WorkspaceSyncGate({super.key, required this.child});

  final Widget child;

  @override
  State<WorkspaceSyncGate> createState() => _WorkspaceSyncGateState();
}

class _WorkspaceSyncGateState extends State<WorkspaceSyncGate> {
  /// The user whose workspace was resolved; null while resolving.
  String? _resolvedFor;
  String? _resolving;

  @override
  Widget build(BuildContext context) {
    final userId = context.select<SessionController, String?>(
      (s) => s.account?.user.id,
    );
    if (userId != null && userId != _resolvedFor && userId != _resolving) {
      _resolving = userId;
      // Reading providers and changing the session is not allowed while
      // building: start right after this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) => _resolve(userId));
    }
    if (userId == null || userId == _resolvedFor) return widget.child;
    return const ColoredBox(
      color: MiseColors.background,
      child: Center(child: CircularProgressIndicator()),
    );
  }

  Future<void> _resolve(String userId) async {
    if (!mounted) return;
    final session = context.read<SessionController>();
    final repository = context.read<HouseholdRepository>();
    try {
      final snapshot = await repository.load(
        HouseholdUser.fromAuth(session.account!.user),
      );
      if (session.account?.user.id == userId) {
        applyHouseholdToSession(session, snapshot.household);
      }
    } on Object {
      // Keep the workspace given by the backend: the app stays usable.
    }
    if (!mounted) return;
    setState(() {
      _resolving = null;
      _resolvedFor = userId;
    });
  }
}
