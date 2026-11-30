import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'core/api/api_client.dart';
import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/session/session_controller.dart';
import 'core/session/token_storage.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/pantry/data/product_lookup.dart';

/// Creates the app-wide services once and exposes them to every screen.
///
/// Screens read them with `context.read<ApiClient>()` (one-off access) or
/// `context.watch<SessionController>()` (rebuild on change). Frontend B's
/// repositories (shopping, household...) take the same [api].
class AppDependencies {
  AppDependencies({required this.tokens, required this.api})
    : auth = AuthRepository(api: api, tokens: tokens) {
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
  late final SessionController session;

  /// Created once: rebuilding it would reset the navigation stack.
  late final GoRouter router = createAppRouter(session);

  List<SingleChildWidget> get providers => [
    Provider<ApiClient>.value(value: api),
    Provider<AuthRepository>.value(value: auth),
    // Local catalogue until the backend barcode lookup exists.
    Provider<ProductLookup>.value(value: const LocalProductLookup()),
    ChangeNotifierProvider<SessionController>.value(value: session),
  ];
}
