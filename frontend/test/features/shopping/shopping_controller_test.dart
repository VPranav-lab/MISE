import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/session/session_controller.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/features/auth/data/auth_repository.dart';
import 'package:mise/features/auth/models/auth_user.dart';
import 'package:mise/features/auth/models/workspace_info.dart';
import 'package:mise/features/recipes/data/shopping_handoff.dart';
import 'package:mise/features/shopping/data/local_shopping_repository.dart';
import 'package:mise/features/shopping/data/shopping_repository.dart';
import 'package:mise/features/shopping/models/plan_month.dart';
import 'package:mise/features/shopping/models/shopping_item.dart';
import 'package:mise/features/shopping/shopping_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../helpers/fake_backend.dart';

const _user = AuthUser(
  id: '1',
  username: 'jane_doe',
  firstName: 'Jane',
  lastName: 'Doe',
  email: 'jane@example.com',
  emailVerified: true,
);

WorkspaceInfo _workspace(HouseholdRole? role) => role == null
    ? const WorkspaceInfo(
        mode: WorkspaceMode.personal,
        workspaceId: '1',
        personalWorkspaceId: '1',
      )
    : WorkspaceInfo(
        mode: WorkspaceMode.household,
        workspaceId: 'h',
        personalWorkspaceId: '1',
        household: HouseholdInfo(id: 'h', name: 'Our Flat', role: role),
      );

/// A signed-in session that never calls the network.
SessionController _session(HouseholdRole? role) {
  final tokens = InMemoryTokenStorage();
  final api = ApiClient(
    baseUrl: 'http://test',
    tokens: tokens,
    dio: Dio()
      ..httpClientAdapter = FakeBackend((_) => (500, FakeBackend.fail('X'))),
  );
  return SessionController(AuthRepository(api: api, tokens: tokens))
    ..signedIn(AccountState(user: _user, workspace: _workspace(role)));
}

ShoppingController _controller(SessionController session) => ShoppingController(
  repository: LocalShoppingRepository(
    prefs: SharedPreferencesAsync(),
    workspaceId: session.account!.workspace.workspaceId,
    clock: () => DateTime(2026, 12, 15),
  ),
  session: session,
  clock: () => DateTime(2026, 12, 15),
);

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('the role comes from the session workspace', () {
    expect(_controller(_session(null)).actor.role, ShoppingRole.personal);
    expect(
      _controller(_session(HouseholdRole.member)).actor.role,
      ShoppingRole.member,
    );
    final session = _session(HouseholdRole.member);
    final controller = _controller(session);
    // Ownership transferred: same workspace, new role, read at once.
    session.signedIn(
      AccountState(user: _user, workspace: _workspace(HouseholdRole.admin)),
    );
    expect(controller.actor.role, ShoppingRole.admin);
    expect(controller.isPersonal, isFalse);
  });

  test('items move between the three sections', () async {
    final controller = _controller(_session(HouseholdRole.admin));
    await controller.load();
    var quick = controller.sectionsFor(ShoppingListType.quick);
    expect(quick.toBuy.map((i) => i.name), ['Bread', 'Milk']);

    await controller.claim(quick.toBuy.first);
    quick = controller.sectionsFor(ShoppingListType.quick);
    expect(quick.toBuy.map((i) => i.name), ['Milk']);
    expect(quick.claimed.map((i) => i.name), ['Bread']);

    await controller.markBought(quick.claimed.single);
    quick = controller.sectionsFor(ShoppingListType.quick);
    expect(quick.purchased.map((i) => i.name), ['Bread']);

    // Saved to the Pantry: the task leaves the list.
    await controller.markRestocked(quick.purchased.single, 'p1');
    quick = controller.sectionsFor(ShoppingListType.quick);
    expect(quick.purchased, isEmpty);
    expect(quick.toBuy.map((i) => i.name), ['Milk']);
  });

  test('monthly sections and summary follow the chosen month', () async {
    final controller = _controller(_session(null));
    await controller.load();
    const december = PlanMonth(2026, 12);
    expect(controller.currentMonth, december);

    final bread = controller
        .sectionsFor(ShoppingListType.monthly, month: december)
        .toBuy
        .first;
    await controller.markBought(bread);

    expect(controller.summaryFor(december), (
      planned: 2,
      bought: 1,
      remaining: 1,
      unassigned: 1,
      essentialsLeft: 0,
    ));
    // January is untouched.
    expect(controller.summaryFor(december.next).bought, 0);
    expect(controller.summaryFor(const PlanMonth(2027, 3)).planned, 0);
  });

  test('a refused action is reported with its reason', () async {
    final controller = _controller(_session(HouseholdRole.member));
    await controller.load();
    final bread = controller.sectionsFor(ShoppingListType.quick).toBuy.first;
    await expectLater(
      controller.markBought(bread),
      throwsA(
        isA<ShoppingException>().having(
          (e) => e.error,
          'error',
          ShoppingError.wrongStatus,
        ),
      ),
    );
    expect(controller.busy, isFalse);
  });

  test('the recipe hand-off fills the Quick list at once', () async {
    final controller = _controller(_session(null));
    await controller.load();
    var notified = 0;
    controller.addListener(() => notified++);

    final ShoppingHandoff handoff = controller;
    final added = await handoff.addMissing(const [
      MissingIngredient(
        name: 'Garlic',
        amountLabel: '2 cloves',
        recipeTitle: 'Creamy Spinach Pasta',
      ),
    ]);

    expect(added, 1);
    expect(notified, greaterThan(0));
    expect(
      controller.sectionsFor(ShoppingListType.quick).toBuy.last.name,
      'Garlic',
    );
  });
}
