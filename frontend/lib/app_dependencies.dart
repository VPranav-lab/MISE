import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api/api_client.dart';
import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/session/session_controller.dart';
import 'core/session/token_storage.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/cooking/screens/cooking_mode_screen.dart';
import 'features/cooking/voice_service.dart';
import 'features/household/data/household_repository.dart';
import 'features/household/data/local_household_repository.dart';
import 'features/notifications/data/sms_settings_repository.dart';
import 'features/pantry/data/product_lookup.dart';

/// Creates the app-wide services once and exposes them to every screen.
///
/// Screens read them with `context.read<ApiClient>()` (one-off access) or
/// `context.watch<SessionController>()` (rebuild on change). Frontend B's
/// repositories (shopping, household...) take the same [api].
class AppDependencies {
  AppDependencies({
    required this.tokens,
    required this.api,
    VoiceServiceFactory? voiceFactory,
  }) : auth = AuthRepository(api: api, tokens: tokens),
       voiceFactory = voiceFactory ?? DeviceVoiceService.new {
    session = SessionController(auth);
    // When the API finds the session invalid, go back to login.
    api.onSessionExpired = session.sessionExpired;
  }

  factory AppDependencies.production() {
    final tokens = SecureTokenStorage();
    return AppDependencies(
      tokens: tokens,
      api: ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: tokens),
    );
  }

  final TokenStorage tokens;
  final ApiClient api;
  final AuthRepository auth;

  /// A new microphone/TTS service for each cooking session.
  final VoiceServiceFactory voiceFactory;
  late final SessionController session;

  /// Households and invitations (Frontend B), on the device until the
  /// backend exposes them.
  late final HouseholdRepository households = LocalHouseholdRepository(
    prefs: SharedPreferencesAsync(),
  );

  /// SMS number and switch of each user (Frontend B), on the device until
  /// the backend exposes them.
  late final SmsSettingsRepository smsSettings = LocalSmsSettingsRepository(
    prefs: SharedPreferencesAsync(),
  );

  /// Created once: rebuilding it would reset the navigation stack.
  late final GoRouter router = createAppRouter(session);

  List<SingleChildWidget> get providers => [
    Provider<ApiClient>.value(value: api),
    Provider<AuthRepository>.value(value: auth),
    // Local catalogue until the backend barcode lookup exists.
    Provider<ProductLookup>.value(value: const LocalProductLookup()),
    Provider<VoiceServiceFactory>.value(value: voiceFactory),
    ChangeNotifierProvider<SessionController>.value(value: session),
    Provider<HouseholdRepository>.value(value: households),
    Provider<SmsSettingsRepository>.value(value: smsSettings),
  ];
}
