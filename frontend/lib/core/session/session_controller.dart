import 'package:material_ui/material_ui.dart';

import '../../features/auth/data/auth_repository.dart';
import '../api/api_exception.dart';

enum SessionStatus {
  /// App just started; the stored session has not been checked yet.
  unknown,

  /// No usable session: show Welcome / Login.
  signedOut,

  /// A session exists but the server could not be reached to confirm it.
  /// The tokens are kept, so the user is not logged out by a bad network
  /// (API doc §8.2). The app shows a retry screen.
  unreachable,

  /// Session confirmed; [SessionController.account] is set.
  signedIn,
}

/// Holds who is signed in, for the whole app.
///
/// It is a [ChangeNotifier]: the router and the screens listen to it and
/// rebuild when the status changes (login, logout, expired session).
class SessionController extends ChangeNotifier {
  SessionController(this._auth);

  final AuthRepository _auth;

  SessionStatus _status = SessionStatus.unknown;
  AccountState? _account;
  bool _needsOnboarding = false;

  SessionStatus get status => _status;
  AccountState? get account => _account;

  /// True right after email verification, until the user picks Create
  /// household / Join household / Personal use (Frontend B's onboarding).
  /// The backend does not persist this choice yet (API doc §10).
  bool get needsOnboarding => _needsOnboarding;

  /// Called once at launch: restores the stored session if it is valid.
  Future<void> restore() async {
    // Never signed in on this device: no need to ask the server.
    if (!await _auth.hasStoredSession()) {
      _account = null;
      _status = SessionStatus.signedOut;
      notifyListeners();
      return;
    }
    try {
      _account = await _auth.me();
      _status = SessionStatus.signedIn;
    } on ApiException catch (e) {
      _account = null;
      _status = e.isNetworkError
          ? SessionStatus.unreachable
          : SessionStatus.signedOut;
    }
    notifyListeners();
  }

  /// Called by the auth screens after a successful login or verification.
  void signedIn(AccountState account, {bool fromEmailVerification = false}) {
    _account = account;
    _status = SessionStatus.signedIn;
    _needsOnboarding = fromEmailVerification;
    notifyListeners();
  }

  /// Called by onboarding once the user has chosen how to use MISE.
  void onboardingCompleted(AccountState account) {
    _needsOnboarding = false;
    signedIn(account);
  }

  /// Reloads the account and workspace (after joining a household...).
  Future<void> refreshAccount() async {
    _account = await _auth.me();
    notifyListeners();
  }

  Future<void> logout() async {
    await _auth.logout();
    _clear();
  }

  /// Wired to [ApiClient.onSessionExpired]: the tokens were already
  /// removed, the app only has to forget the account and go to login.
  void sessionExpired() => _clear();

  void _clear() {
    _account = null;
    _needsOnboarding = false;
    _status = SessionStatus.signedOut;
    notifyListeners();
  }
}
