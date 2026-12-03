import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/router/app_routes.dart';
import 'package:mise/core/session/session_controller.dart';

String? _go(SessionStatus status, String location, {bool onboarding = false}) =>
    sessionRedirect(
      status: status,
      needsOnboarding: onboarding,
      location: location,
    );

void main() {
  test('while restoring, show the splash', () {
    expect(_go(SessionStatus.unknown, AppRoutes.pantry), AppRoutes.splash);
    expect(_go(SessionStatus.unknown, AppRoutes.splash), isNull);
  });

  test('server unreachable shows the retry screen', () {
    expect(
      _go(SessionStatus.unreachable, AppRoutes.splash),
      AppRoutes.unreachable,
    );
  });

  test('signed out users stay on auth screens and go to Welcome otherwise', () {
    expect(_go(SessionStatus.signedOut, AppRoutes.login), isNull);
    expect(_go(SessionStatus.signedOut, AppRoutes.resetCode), isNull);
    expect(_go(SessionStatus.signedOut, AppRoutes.pantry), AppRoutes.welcome);
    expect(_go(SessionStatus.signedOut, AppRoutes.splash), AppRoutes.welcome);
  });

  test('just verified users go to onboarding', () {
    expect(
      _go(SessionStatus.signedIn, AppRoutes.verifyEmail, onboarding: true),
      AppRoutes.onboarding,
    );
    expect(
      _go(SessionStatus.signedIn, AppRoutes.onboarding, onboarding: true),
      isNull,
    );
  });

  test('signed in users enter the app and cannot return to auth screens', () {
    expect(_go(SessionStatus.signedIn, AppRoutes.login), AppRoutes.pantry);
    expect(_go(SessionStatus.signedIn, AppRoutes.splash), AppRoutes.pantry);
    expect(_go(SessionStatus.signedIn, AppRoutes.onboarding), AppRoutes.pantry);
    expect(_go(SessionStatus.signedIn, AppRoutes.pantry), isNull);
    expect(_go(SessionStatus.signedIn, '/recipes'), isNull);
  });
}
