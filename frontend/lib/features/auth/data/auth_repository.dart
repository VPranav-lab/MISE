import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/session/token_storage.dart';
import '../models/auth_user.dart';
import '../models/workspace_info.dart';

/// Signed-in account and its active workspace.
class AccountState {
  const AccountState({required this.user, required this.workspace});

  factory AccountState.fromJson(Map<String, dynamic> data) => AccountState(
    user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
    workspace: WorkspaceInfo.fromJson(
      data['workspace'] as Map<String, dynamic>,
    ),
  );

  final AuthUser user;
  final WorkspaceInfo workspace;
}

/// OTP lifetimes returned by the server. Screens use these values for
/// their countdowns instead of hardcoding 600 s / 60 s (API doc §8).
class OtpTiming {
  const OtpTiming({required this.expiresIn, required this.resendAfter});

  factory OtpTiming.fromJson(Map<String, dynamic> data) => OtpTiming(
    expiresIn: Duration(seconds: data['expiresInSeconds'] as int? ?? 600),
    resendAfter: Duration(seconds: data['resendAfterSeconds'] as int? ?? 60),
  );

  final Duration expiresIn;
  final Duration resendAfter;
}

/// All calls of the MISE authentication API (docs/api/MISE_Authentication_API.md).
///
/// Methods that open a session (verify email, login) save the tokens
/// before returning. Passwords and codes are only sent, never stored.
class AuthRepository {
  // Callers write `api:` and `tokens:`; the fields stay private.
  AuthRepository({required this._api, required this._tokens});

  final ApiClient _api;
  final TokenStorage _tokens;

  static const _base = '/api/auth';

  /// AUTH-02. Returns the OTP timing; the account stays unverified until
  /// [verifyEmail] succeeds.
  Future<OtpTiming> register({
    required String firstName,
    required String lastName,
    required String username,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final data = await _api.post(
      '$_base/register',
      auth: false,
      body: {
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        'username': username.trim(),
        'email': email.trim().toLowerCase(),
        // Passwords are sent exactly as typed, never trimmed.
        'password': password,
        'confirmPassword': confirmPassword,
      },
    );
    return OtpTiming.fromJson(data);
  }

  /// AUTH-03. Opens a session; the next screen is onboarding.
  Future<AccountState> verifyEmail({
    required String email,
    required String code,
  }) => _openSession('$_base/verify-email', {
    'email': email.trim().toLowerCase(),
    'code': code,
  });

  /// Resends the registration code. The answer is deliberately generic.
  Future<OtpTiming> resendVerificationCode(String email) async =>
      OtpTiming.fromJson(
        await _api.post(
          '$_base/resend-otp',
          auth: false,
          body: {'email': email.trim().toLowerCase()},
        ),
      );

  /// AUTH-04. [identifier] is a username or an email address.
  ///
  /// Throws [ApiException] `EMAIL_NOT_VERIFIED` (with `details.email`) when
  /// the account still needs verification.
  Future<AccountState> login({
    required String identifier,
    required String password,
  }) => _openSession('$_base/login', {
    'identifier': identifier.trim(),
    'password': password,
  });

  /// AUTH-05. Also used to resend the reset code.
  Future<OtpTiming> forgotPassword(String email) async => OtpTiming.fromJson(
    await _api.post(
      '$_base/forgot-password',
      auth: false,
      body: {'email': email.trim().toLowerCase()},
    ),
  );

  /// AUTH-06. Returns a short-lived reset token, kept in memory only.
  Future<String> verifyResetCode({
    required String email,
    required String code,
  }) async {
    final data = await _api.post(
      '$_base/verify-reset-otp',
      auth: false,
      body: {'email': email.trim().toLowerCase(), 'code': code},
    );
    return data['resetToken'] as String;
  }

  /// AUTH-07. The server revokes every session, so local tokens are
  /// cleared too.
  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String password,
    required String confirmPassword,
  }) async {
    await _api.post(
      '$_base/reset-password',
      auth: false,
      body: {
        'email': email.trim().toLowerCase(),
        'resetToken': resetToken,
        'password': password,
        'confirmPassword': confirmPassword,
      },
    );
    await _tokens.clear();
  }

  /// True when tokens from a previous launch are stored on the device.
  Future<bool> hasStoredSession() async => await _tokens.read() != null;

  /// Current account and workspace, without issuing new tokens.
  Future<AccountState> me() async =>
      AccountState.fromJson(await _api.get('$_base/me'));

  /// Revokes the session on the server when possible, then always clears
  /// the local tokens: logging out works even offline (API doc §4.9).
  Future<void> logout() async {
    try {
      await _api.post('$_base/logout');
    } on ApiException {
      // Server revocation could not be confirmed; local logout still happens.
    } finally {
      await _tokens.clear();
    }
  }

  Future<AccountState> _openSession(
    String path,
    Map<String, dynamic> body,
  ) async {
    final data = await _api.post(path, auth: false, body: body);
    await _api.saveSessionTokens(data);
    return AccountState.fromJson(data);
  }
}
