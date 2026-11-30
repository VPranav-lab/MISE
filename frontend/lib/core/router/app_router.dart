import 'package:go_router/go_router.dart';

import '../../dev/placeholder_screens.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/reset_code_screen.dart';
import '../../features/auth/screens/reset_password_screen.dart';
import '../../features/auth/screens/sign_up_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/unreachable_screen.dart';
import '../../features/auth/screens/verify_email_screen.dart';
import '../../features/auth/screens/welcome_screen.dart';
import '../workspace/workspace_scope.dart';
import '../../features/cooking/screens/cooking_mode_screen.dart';
import '../../features/pantry/screens/add_food_screen.dart';
import '../../features/pantry/screens/pantry_screen.dart';
import '../../features/recipes/screens/recipe_details_screen.dart';
import '../../features/recipes/screens/recipes_screen.dart';
import '../session/session_controller.dart';
import 'app_routes.dart';

/// Builds the app router.
///
/// `refreshListenable: session` re-runs [sessionRedirect] every time the
/// session changes, so logging in, logging out or an expired session moves
/// the user to the right screen without any screen doing it by hand.
GoRouter createAppRouter(SessionController session) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: session,
    redirect: (context, state) => sessionRedirect(
      status: session.status,
      needsOnboarding: session.needsOnboarding,
      location: state.matchedLocation,
    ),
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: AppRoutes.unreachable,
        builder: (_, _) => const UnreachableScreen(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (_, _) => const WelcomeScreen(),
      ),
      GoRoute(path: AppRoutes.signUp, builder: (_, _) => const SignUpScreen()),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (_, state) => VerifyEmailScreen(
          email: state.uri.queryParameters['email'] ?? '',
          resendOnOpen: state.uri.queryParameters['resend'] == '1',
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, state) => LoginScreen(
          passwordWasReset: state.uri.queryParameters['passwordReset'] == '1',
        ),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.resetCode,
        builder: (_, state) =>
            ResetCodeScreen(email: state.uri.queryParameters['email'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (_, state) =>
            ResetPasswordScreen(args: state.extra as ResetPasswordArgs?),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (_, _) => const OnboardingPlaceholder(),
      ),
      GoRoute(path: AppRoutes.devMenu, builder: (_, _) => const DevMenuPage()),
      // Pantry and Recipes pages share the workspace controllers.
      // Frontend B's tab shell will wrap this branch.
      ShellRoute(
        builder: (_, _, child) => WorkspaceScope(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.pantry,
            builder: (_, _) => const PantryScreen(),
          ),
          GoRoute(
            path: AppRoutes.addFood,
            builder: (_, _) => const AddFoodScreen(),
          ),
          GoRoute(
            path: AppRoutes.recipes,
            builder: (_, _) => const RecipesScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, state) =>
                    RecipeDetailsScreen(recipeId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'cook',
                    builder: (_, state) => CookingModeScreen(
                      recipeId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
