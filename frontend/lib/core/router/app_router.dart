import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
import '../../features/home/screens/home_screen.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/household/screens/household_management_screen.dart';
import '../../features/household/widgets/household_provider.dart';
import '../../features/household/widgets/workspace_sync_gate.dart';
import '../../features/onboarding/screens/create_household_screen.dart';
import '../../features/onboarding/screens/join_household_screen.dart';
import '../../features/shell/main_shell.dart';
import '../../features/shopping/models/plan_month.dart';
import '../../features/shopping/models/shopping_item.dart';
import '../../features/shopping/screens/monthly_plan_screen.dart';
import '../../features/shopping/screens/restock_form_screen.dart';
import '../../features/shopping/screens/shopping_item_form_screen.dart';
import '../../features/shopping/screens/shopping_list_screen.dart';
import '../../features/settings/screens/account_settings_screen.dart';
import '../session/session_controller.dart';
import 'app_routes.dart';

/// Builds the app router.
///
/// `refreshListenable: session` re-runs [sessionRedirect] every time the
/// session changes, so logging in, logging out or an expired session moves
/// the user to the right screen without any screen doing it by hand.
GoRouter createAppRouter(SessionController session) {
  // Navigator of the workspace pages: secondary pages (Add Food, Recipe
  // Details, Cooking) are pushed on it, above the tab shell, so they show
  // without the bottom bar but still see the workspace controllers.
  final workspaceNavigatorKey = GlobalKey<NavigatorState>();

  // Household pages depend on the mode. The session is the router's
  // refreshListenable, so these run again when the mode changes: creating
  // or joining from Home, or leaving the household, lands back on Home.
  bool inHousehold() => session.account?.workspace.isHousehold ?? false;
  String? householdOnly(BuildContext _, GoRouterState _) =>
      inHousehold() ? null : AppRoutes.home;
  String? personalOnly(BuildContext _, GoRouterState _) =>
      inHousehold() ? AppRoutes.home : null;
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
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(path: AppRoutes.devMenu, builder: (_, _) => const DevMenuPage()),
      // Every workspace page shares the workspace controllers.
      ShellRoute(
        navigatorKey: workspaceNavigatorKey,
        // The gate first moves the session to the user's household (if
        // any), then the scope builds that workspace's controllers.
        builder: (_, _, child) =>
            WorkspaceSyncGate(child: WorkspaceScope(child: child)),
        routes: [
          // Root tabs with the bottom bar (Frontend B's shell).
          StatefulShellRoute.indexedStack(
            builder: (_, _, navigationShell) =>
                MainShell(navigationShell: navigationShell),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.pantry,
                    builder: (_, _) => const PantryScreen(),
                    routes: [
                      GoRoute(
                        path: 'add',
                        parentNavigatorKey: workspaceNavigatorKey,
                        builder: (_, _) => const AddFoodScreen(),
                      ),
                    ],
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.recipes,
                    builder: (_, _) => const RecipesScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        parentNavigatorKey: workspaceNavigatorKey,
                        builder: (_, state) => RecipeDetailsScreen(
                          recipeId: state.pathParameters['id']!,
                        ),
                        routes: [
                          GoRoute(
                            path: 'cook',
                            parentNavigatorKey: workspaceNavigatorKey,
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
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.shoppingList,
                    builder: (_, _) => const ShoppingListScreen(),
                    routes: [
                      // UI-06A details form, above the bar.
                      GoRoute(
                        path: 'item',
                        parentNavigatorKey: workspaceNavigatorKey,
                        builder: (_, state) => ShoppingItemFormScreen(
                          args:
                              state.extra as ShoppingItemFormArgs? ??
                              const ShoppingItemFormArgs(),
                        ),
                      ),
                      // UI-07, above the bar; ?month=2027-01 opens that plan.
                      GoRoute(
                        path: 'monthly',
                        parentNavigatorKey: workspaceNavigatorKey,
                        builder: (_, state) {
                          final month = state.uri.queryParameters['month'];
                          return MonthlyPlanScreen(
                            initialMonth: month == null
                                ? null
                                : PlanMonth.tryParse(month),
                          );
                        },
                      ),
                      // "Add details & save to Pantry" for a purchased item.
                      GoRoute(
                        path: 'restock',
                        parentNavigatorKey: workspaceNavigatorKey,
                        builder: (_, state) => RestockFormScreen(
                          item: state.extra! as ShoppingItem,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.home,
                    builder: (_, _) => const HomeScreen(),
                    routes: [
                      GoRoute(
                        path: 'settings',
                        parentNavigatorKey: workspaceNavigatorKey,
                        builder: (_, _) => const AccountSettingsScreen(),
                      ),
                      GoRoute(
                        path: 'household',
                        parentNavigatorKey: workspaceNavigatorKey,
                        redirect: householdOnly,
                        builder: (_, _) => const HouseholdProvider(
                          child: HouseholdManagementScreen(),
                        ),
                      ),
                      GoRoute(
                        path: 'create-household',
                        parentNavigatorKey: workspaceNavigatorKey,
                        redirect: personalOnly,
                        builder: (context, _) {
                          // Captured now: once the household exists, the
                          // workspace pages are rebuilt and this context
                          // is gone.
                          final router = GoRouter.of(context);
                          return HouseholdProvider(
                            child: CreateHouseholdScreen(
                              backLabel: 'Back to Home',
                              onDone: () => router.go(AppRoutes.home),
                            ),
                          );
                        },
                      ),
                      GoRoute(
                        path: 'join-household',
                        parentNavigatorKey: workspaceNavigatorKey,
                        redirect: personalOnly,
                        builder: (context, _) {
                          final router = GoRouter.of(context);
                          return HouseholdProvider(
                            child: JoinHouseholdScreen(
                              backLabel: 'Back to Home',
                              onDone: () => router.go(AppRoutes.home),
                            ),
                          );
                        },
                      ),
                    ],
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
