import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/session/session_controller.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/core/theme/mise_theme.dart';
import 'package:mise/features/auth/data/auth_repository.dart';
import 'package:mise/features/auth/models/auth_user.dart';
import 'package:mise/features/auth/models/workspace_info.dart';
import 'package:mise/features/pantry/data/local_pantry_repository.dart';
import 'package:mise/features/pantry/pantry_controller.dart';
import 'package:mise/features/shopping/data/local_shopping_repository.dart';
import 'package:mise/features/shopping/data/shopping_repository.dart';
import 'package:mise/features/shopping/models/shopping_item.dart';
import 'package:mise/features/shopping/screens/restock_form_screen.dart';
import 'package:mise/features/shopping/shopping_controller.dart';
import 'package:mise/widgets/atoms/mise_button.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../helpers/fake_backend.dart';

/// Local repository whose next [markRestocked] calls fail, as if the
/// answer was lost after the Pantry was already saved.
class _FlakyShoppingRepository extends LocalShoppingRepository {
  _FlakyShoppingRepository({required super.prefs, required super.workspaceId});

  int failuresLeft = 0;
  int restockCalls = 0;

  @override
  Future<ShoppingItem> markRestocked(
    ShoppingActor actor,
    String id,
    String pantryItemId,
  ) {
    restockCalls++;
    if (failuresLeft > 0) {
      failuresLeft--;
      throw StateError('network lost');
    }
    return super.markRestocked(actor, id, pantryItemId);
  }
}

/// A signed-in Personal Use session that never calls the network.
SessionController _personalSession() {
  final tokens = InMemoryTokenStorage();
  final api = ApiClient(
    baseUrl: 'http://test',
    tokens: tokens,
    dio: Dio()
      ..httpClientAdapter = FakeBackend((_) => (500, FakeBackend.fail('X'))),
  );
  return SessionController(AuthRepository(api: api, tokens: tokens))..signedIn(
    const AccountState(
      user: AuthUser(
        id: '1',
        username: 'jane_doe',
        firstName: 'Jane',
        lastName: 'Doe',
        email: 'jane@example.com',
        emailVerified: true,
      ),
      workspace: WorkspaceInfo(
        mode: WorkspaceMode.personal,
        workspaceId: '1',
        personalWorkspaceId: '1',
      ),
    ),
  );
}

typedef _Setup = ({
  PantryController pantry,
  ShoppingController shopping,
  _FlakyShoppingRepository repository,
  ShoppingItem milk,
});

/// Milk (2 L) is marked bought, then the restock form is opened above a
/// home page that shows what the form popped with.
Future<_Setup> _openForm(WidgetTester tester) async {
  // Phone-sized screen (D2 frame 402 x 874), so the buttons are built.
  tester.view
    ..physicalSize = const Size(1206, 2622)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  late _FlakyShoppingRepository repository;
  late PantryController pantry;
  late ShoppingController shopping;
  late ShoppingItem milk;
  // Built inside runAsync: a repository's internal queue future must
  // belong to the real event loop it is first awaited on, otherwise it
  // never completes.
  await tester.runAsync(() async {
    final prefs = SharedPreferencesAsync();
    repository = _FlakyShoppingRepository(prefs: prefs, workspaceId: '1');
    pantry = PantryController(
      LocalPantryRepository(prefs: prefs, workspaceId: '1'),
    );
    shopping = ShoppingController(
      repository: repository,
      session: _personalSession(),
    );
    await pantry.load();
    await shopping.load();
    final toBuy = shopping.allItems.firstWhere(
      (i) => i.name == 'Milk' && i.list == ShoppingListType.quick,
    );
    milk = await shopping.markBought(toBuy);
  });

  String? popped;
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: Column(
            children: [
              Text('Popped: $popped'),
              TextButton(
                onPressed: () async {
                  final m = await context.push<String>('/restock');
                  popped = m;
                  (context as Element).markNeedsBuild();
                },
                child: const Text('Open'),
              ),
            ],
          ),
        ),
      ),
      GoRoute(
        path: '/restock',
        builder: (_, _) => RestockFormScreen(item: milk),
      ),
    ],
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: pantry),
        ChangeNotifierProvider.value(value: shopping),
      ],
      child: MaterialApp.router(theme: MiseTheme.light(), routerConfig: router),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return (
    pantry: pantry,
    shopping: shopping,
    repository: repository,
    milk: milk,
  );
}

/// Total Milk in the Pantry, whatever line it is on.
double _milkInPantry(PantryController pantry) => pantry.allItems
    .where((i) => i.name == 'Milk')
    .fold(0, (sum, i) => sum + i.quantity);

ShoppingStatus _statusOf(ShoppingController shopping, String id) =>
    shopping.allItems.firstWhere((i) => i.id == id).status;

Future<void> _tapSave(WidgetTester tester) async {
  final save = find.widgetWithText(MiseButton, 'Save');
  await tester.ensureVisible(save);
  await tester.tap(save);
  // Real storage futures: let them finish, then settle the UI.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('prefills what was on the list', (tester) async {
    await _openForm(tester);

    expect(find.text('Save to Pantry'), findsOneWidget);
    expect(find.text('Back to Shopping List'), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, 'Milk'),
      findsOneWidget,
      reason: 'name prefilled',
    );
    expect(find.widgetWithText(TextFormField, '2'), findsOneWidget);
  });

  testWidgets('Save adds to the Pantry once and completes the task', (
    tester,
  ) async {
    final t = await _openForm(tester);
    final before = _milkInPantry(t.pantry);

    await _tapSave(tester);

    expect(_milkInPantry(t.pantry), before + 2);
    expect(_statusOf(t.shopping, t.milk.id), ShoppingStatus.restocked);
    expect(find.textContaining('Popped: Milk'), findsOneWidget);
  });

  testWidgets('a retry after a lost answer never adds the food twice', (
    tester,
  ) async {
    final t = await _openForm(tester);
    final before = _milkInPantry(t.pantry);
    t.repository.failuresLeft = 1;

    await _tapSave(tester);

    // Pantry saved, list not updated: the form stays open and explains.
    expect(_milkInPantry(t.pantry), before + 2);
    expect(
      _statusOf(t.shopping, t.milk.id),
      ShoppingStatus.purchasedAwaitingPantry,
    );
    expect(find.textContaining('nothing is added twice'), findsOneWidget);

    await _tapSave(tester);

    expect(_milkInPantry(t.pantry), before + 2, reason: 'not added again');
    expect(_statusOf(t.shopping, t.milk.id), ShoppingStatus.restocked);
    expect(t.repository.restockCalls, 2);
  });

  testWidgets('Cancel keeps the purchased state and the Pantry', (
    tester,
  ) async {
    final t = await _openForm(tester);
    final before = _milkInPantry(t.pantry);

    await tester.tap(find.widgetWithText(MiseButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Save to Pantry'), findsNothing);
    expect(find.text('Popped: null'), findsOneWidget);
    expect(_milkInPantry(t.pantry), before);
    expect(
      _statusOf(t.shopping, t.milk.id),
      ShoppingStatus.purchasedAwaitingPantry,
    );
  });
}
