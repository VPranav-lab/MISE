import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import 'data/household_repository.dart';
import 'models/household.dart';
import 'models/household_user.dart';
import 'models/invitation.dart';
import 'workspace_resolver.dart';

/// State of the household screens (onboarding Create/Join, Home cards,
/// Household Management) for the signed-in user.
///
/// Every action goes through the repository (which checks permissions),
/// then reloads the snapshot and moves the session to the right workspace:
/// creating or joining switches to the household, leaving, being removed
/// or deleting returns to Personal Use.
class HouseholdController extends ChangeNotifier {
  // Callers write `repository:` and `session:`; the fields stay private.
  HouseholdController({required this._repository, required this._session});

  final HouseholdRepository _repository;
  final SessionController _session;

  HouseholdSnapshot _snapshot = const HouseholdSnapshot();
  bool _loading = false;
  bool _busy = false;
  String? _loadError;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// A screen may close (logout, onboarding done) while an action is still
  /// running: its late notification is then ignored instead of throwing.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  bool get loading => _loading;

  /// An action is running: screens disable their buttons.
  bool get busy => _busy;
  String? get loadError => _loadError;

  Household? get household => _snapshot.household;
  List<Invitation> get incoming => _snapshot.incoming;
  List<Invitation> get outgoing => _snapshot.outgoing;

  HouseholdUser get me => HouseholdUser.fromAuth(_session.account!.user);

  bool get isAdmin => household?.memberOf(me.id)?.isAdmin ?? false;

  Future<void> load() async {
    _loading = true;
    _loadError = null;
    notifyListeners();
    try {
      _snapshot = await _repository.load(me);
      applyHouseholdToSession(_session, _snapshot.household);
    } on Object {
      _loadError = 'Could not load your household.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> createHousehold(String name) =>
      _run(() => _repository.createHousehold(me, name));

  Future<void> respond(Invitation invitation, {required bool accept}) => _run(
    () => _repository.respondToInvitation(me, invitation.id, accept: accept),
  );

  Future<List<HouseholdUser>> searchUsers(String query) =>
      _repository.searchUsers(me, query);

  Future<void> invite(String username) =>
      _run(() => _repository.invite(me, username));

  Future<void> cancelInvitation(Invitation invitation) =>
      _run(() => _repository.cancelInvitation(me, invitation.id));

  Future<void> removeMember(HouseholdMember member) =>
      _run(() => _repository.removeMember(me, member.user.id));

  Future<void> transferOwnership(HouseholdMember member) =>
      _run(() => _repository.transferOwnership(me, member.user.id));

  Future<void> leave() => _run(() => _repository.leave(me));

  Future<void> deleteHousehold() => _run(() => _repository.deleteHousehold(me));

  /// Runs an action, then refreshes the state and the session workspace.
  /// A [HouseholdException] is rethrown for the screen to show its message.
  Future<void> _run(Future<void> Function() action) async {
    _busy = true;
    notifyListeners();
    try {
      await action();
      _snapshot = await _repository.load(me);
      applyHouseholdToSession(_session, _snapshot.household);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
