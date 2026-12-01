import '../../core/session/session_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/models/workspace_info.dart';
import 'models/household.dart';

/// The workspace a user should see: their household's shared workspace,
/// or their personal one when they have no household.
///
/// Pure function (no I/O), so it is easy to test.
WorkspaceInfo workspaceFor(AccountState account, Household? household) {
  final personalId = account.workspace.personalWorkspaceId;
  final role = household?.roleOf(account.user.id);
  if (household == null || role == null) {
    return WorkspaceInfo(
      mode: WorkspaceMode.personal,
      workspaceId: personalId,
      personalWorkspaceId: personalId,
    );
  }
  return WorkspaceInfo(
    mode: WorkspaceMode.household,
    workspaceId: household.workspaceId,
    personalWorkspaceId: personalId,
    household: HouseholdInfo(
      id: household.id,
      name: household.name,
      role: role,
    ),
  );
}

/// True when both describe the same workspace, mode, household and role.
/// ([WorkspaceInfo] has no `==`, and two equal values are distinct objects.)
bool sameWorkspace(WorkspaceInfo a, WorkspaceInfo b) =>
    a.mode == b.mode &&
    a.workspaceId == b.workspaceId &&
    a.personalWorkspaceId == b.personalWorkspaceId &&
    a.household?.id == b.household?.id &&
    a.household?.name == b.household?.name &&
    a.household?.role == b.household?.role;

/// Puts the household [household] into the session, if it changed.
///
/// Uses only the public API of [SessionController]: `signedIn()` replaces
/// the account and notifies listeners, so `WorkspaceScope` (keyed by the
/// workspace id) rebuilds the Pantry/Recipes controllers for the new
/// workspace, and the router re-checks its redirects. The onboarding flag
/// is passed through unchanged.
///
/// Returns true when the session was updated.
bool applyHouseholdToSession(SessionController session, Household? household) {
  final account = session.account;
  if (account == null) return false;
  final wanted = workspaceFor(account, household);
  if (sameWorkspace(account.workspace, wanted)) return false;
  session.signedIn(
    AccountState(user: account.user, workspace: wanted),
    fromEmailVerification: session.needsOnboarding,
  );
  return true;
}
