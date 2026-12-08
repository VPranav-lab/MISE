import '../session/session_controller.dart';

/// Every route path of the app, in one place.
abstract final class AppRoutes {
  // Session states
  static const splash = '/splash';
  static const unreachable = '/unreachable';

  // Authentication (Frontend A)
  static const welcome = '/welcome';
  static const signUp = '/sign-up';
  static const verifyEmail = '/verify-email';
  static const login = '/login';
  static const forgotPassword = '/forgot-password';
  static const resetCode = '/reset-code';
  static const resetPassword = '/reset-password';

  // Entered after authentication (onboarding and shell belong to Frontend B)
  static const onboarding = '/onboarding';
  static const pantry = '/pantry';
  static const addFood = '/pantry/add';

  static const recipes = '/recipes';
  static String recipeDetails(String id) => '/recipes/$id';
  static String cooking(String id) => '/recipes/$id/cook';

  // Root tabs of Frontend B's shell
  static const shoppingList = '/list';
  static const shoppingItem = '/list/item';
  static const restock = '/list/restock';

  /// UI-07; [month] ("2027-01") opens that plan instead of this month's.
  static const monthlyPlan = '/list/monthly';
  static String monthlyPlanOf(String month) => '$monthlyPlan?month=$month';
  static const home = '/home';

  /// Opened by Home's settings gear, above the tab bar.
  static const accountSettings = '/home/settings';

  /// UI-08A, household members only (Manage Household on Home).
  static const householdManagement = '/home/household';

  /// Personal users only: Create and Join from Home's Personal Use card.
  static const createHousehold = '/home/create-household';
  static const joinHousehold = '/home/join-household';

  /// Debug-only developer menu.
  static const devMenu = '/dev';

  /// Reachable without a session.
  static const public = {
    welcome,
    signUp,
    verifyEmail,
    login,
    forgotPassword,
    resetCode,
    resetPassword,
  };
}

/// Where the app must go for a given session state, or null to stay on
/// [location]. Implements the routing rules of the handover (p. 11):
///
/// * launch → restore the session (splash) → Welcome/Login or the app;
/// * signed out → only the authentication screens;
/// * verified user who has not chosen a mode → onboarding;
/// * signed in → never back to the authentication screens.
String? sessionRedirect({
  required SessionStatus status,
  required bool needsOnboarding,
  required String location,
}) {
  String? goTo(String target) => location == target ? null : target;

  switch (status) {
    case SessionStatus.unknown:
      return goTo(AppRoutes.splash);
    case SessionStatus.unreachable:
      return goTo(AppRoutes.unreachable);
    case SessionStatus.signedOut:
      return AppRoutes.public.contains(location) ? null : AppRoutes.welcome;
    case SessionStatus.signedIn:
      if (needsOnboarding) return goTo(AppRoutes.onboarding);
      final leavingSetup =
          AppRoutes.public.contains(location) ||
          location == AppRoutes.splash ||
          location == AppRoutes.unreachable ||
          location == AppRoutes.onboarding;
      return leavingSetup ? AppRoutes.pantry : null;
  }
}
