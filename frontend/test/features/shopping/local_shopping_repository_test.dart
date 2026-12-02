import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/household/data/local_household_repository.dart';
import 'package:mise/features/household/models/household_user.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';
import 'package:mise/features/recipes/data/shopping_handoff.dart';
import 'package:mise/features/shopping/data/local_shopping_repository.dart';
import 'package:mise/features/shopping/data/shopping_repository.dart';
import 'package:mise/features/shopping/models/plan_month.dart';
import 'package:mise/features/shopping/models/shopping_item.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _jane = HouseholdUser(
  id: '1',
  username: 'jane_doe',
  firstName: 'Jane',
  lastName: 'Doe',
);
const _tom = HouseholdUser(
  id: '2',
  username: 'tom_b',
  firstName: 'Tom',
  lastName: 'Brown',
);

const _personal = ShoppingActor(_jane, ShoppingRole.personal);
const _admin = ShoppingActor(_jane, ShoppingRole.admin);
const _member = ShoppingActor(_tom, ShoppingRole.member);

LocalShoppingRepository _repo([String workspace = 'ws']) =>
    LocalShoppingRepository(
      prefs: SharedPreferencesAsync(),
      workspaceId: workspace,
      clock: () => DateTime(2026, 12, 15),
    );

const _oil = ShoppingItemDraft(
  name: ' Oil ',
  quantity: 1,
  unit: PantryUnit.liters,
);

Matcher _throws(ShoppingError error) =>
    throwsA(isA<ShoppingException>().having((e) => e.error, 'error', error));

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('first use', () {
    test('starts with the D2 examples, all to buy', () async {
      final items = await _repo().list(_personal);
      final quick = items.where((i) => i.list == ShoppingListType.quick);
      expect(quick.map((i) => i.name), ['Bread', 'Milk']);
      // 0.5 Kg is kept, never rounded to 1.
      expect(quick.first.quantity, 0.5);
      expect(quick.first.unit, PantryUnit.kg);
      final december = items.where((i) => i.month == const PlanMonth(2026, 12));
      expect(december.map((i) => (i.name, i.priority)), [
        ('Bread', ShoppingPriority.essential),
        ('Onions', ShoppingPriority.optional),
      ]);
      expect(
        items.where((i) => i.month == const PlanMonth(2027, 1)),
        hasLength(2),
      );
      expect(items.every((i) => i.status == ShoppingStatus.toBuy), isTrue);
    });

    test('in the demo household, Bread was added by Kane', () async {
      final items = await _repo(LocalHouseholdRepository.demoWorkspaceId)
          .list(_member);
      expect(items.first.addedBy.firstName, 'Kane');
    });

    test('each workspace has its own list', () async {
      await _repo('a').add(_personal, _oil);
      expect(
        (await _repo('b').list(_personal)).map((i) => i.name),
        isNot(contains('Oil')),
      );
    });

    test('data survives a new repository instance (app restart)', () async {
      await _repo().add(_personal, _oil);
      expect((await _repo().list(_personal)).last.name, 'Oil');
    });
  });

  group('add and edit', () {
    test('a Quick item is added TO_BUY by its contributor', () async {
      final item = await _repo().add(_member, _oil);
      expect(item.name, 'Oil');
      expect(item.status, ShoppingStatus.toBuy);
      expect(item.addedBy.username, 'tom_b');
      expect(item.month, isNull);
      expect(item.priority, isNull);
    });

    test('name, quantity and notes are validated', () async {
      final repo = _repo();
      expect(
        () => repo.add(
          _personal,
          const ShoppingItemDraft(name: '  ', quantity: 1, unit: PantryUnit.kg),
        ),
        _throws(ShoppingError.invalidName),
      );
      expect(
        () => repo.add(
          _personal,
          const ShoppingItemDraft(
            name: 'Oil',
            quantity: 0,
            unit: PantryUnit.kg,
          ),
        ),
        _throws(ShoppingError.invalidQuantity),
      );
      expect(
        () => repo.add(
          _personal,
          ShoppingItemDraft(
            name: 'Oil',
            quantity: 1,
            unit: PantryUnit.kg,
            notes: 'x' * 501,
          ),
        ),
        _throws(ShoppingError.notesTooLong),
      );
    });

    test('a Monthly item needs a month and a priority', () async {
      expect(
        () => _repo().add(
          _personal,
          const ShoppingItemDraft(
            name: 'Rice',
            quantity: 2,
            unit: PantryUnit.kg,
            list: ShoppingListType.monthly,
          ),
        ),
        _throws(ShoppingError.monthlyFieldsRequired),
      );
      final rice = await _repo().add(
        _personal,
        const ShoppingItemDraft(
          name: 'Rice',
          quantity: 2,
          unit: PantryUnit.kg,
          list: ShoppingListType.monthly,
          month: PlanMonth(2027, 2),
          priority: ShoppingPriority.essential,
        ),
      );
      expect(rice.month, const PlanMonth(2027, 2));
    });

    test('a member edits only their own items; the admin edits all', () async {
      final repo = _repo();
      final janes = await repo.add(_admin, _oil);
      final edit = const ShoppingItemDraft(
        name: 'Olive oil',
        quantity: 0.75,
        unit: PantryUnit.liters,
        notes: 'Extra virgin',
      );
      expect(
        () => repo.update(_member, janes.id, edit),
        _throws(ShoppingError.notAllowed),
      );
      expect(
        () => repo.delete(_member, janes.id),
        _throws(ShoppingError.notAllowed),
      );
      final toms = await repo.add(_member, _oil);
      final updated = await repo.update(_admin, toms.id, edit);
      expect(updated.name, 'Olive oil');
      expect(updated.quantity, 0.75);
      expect(updated.notes, 'Extra virgin');
      await repo.delete(_member, toms.id);
      expect((await repo.list(_admin)).any((i) => i.id == toms.id), isFalse);
    });
  });

  group('household lifecycle', () {
    late LocalShoppingRepository repo;
    late ShoppingItem bread;

    setUp(() async {
      repo = _repo();
      bread = (await repo.list(_admin)).first;
    });

    test('claim → mark bought → restocked, once', () async {
      final claimed = await repo.claim(_member, bread.id);
      expect(claimed.status, ShoppingStatus.claimed);
      expect(claimed.assignedTo!.username, 'tom_b');

      final bought = await repo.markBought(_member, bread.id);
      expect(bought.status, ShoppingStatus.purchasedAwaitingPantry);
      expect(bought.purchasedAt, isNotNull);

      final restocked = await repo.markRestocked(_member, bread.id, 'p1');
      expect(restocked.status, ShoppingStatus.restocked);
      expect(restocked.restockedPantryItemId, 'p1');

      // A retry keeps the first pantry line: never restocked twice.
      final again = await repo.markRestocked(_member, bread.id, 'p2');
      expect(again.restockedPantryItemId, 'p1');
    });

    test('an item cannot be claimed twice', () async {
      await repo.claim(_member, bread.id);
      expect(
        () => repo.claim(_admin, bread.id),
        _throws(ShoppingError.wrongStatus),
      );
    });

    test('only the assigned buyer marks bought', () async {
      expect(
        () => repo.markBought(_member, bread.id),
        _throws(ShoppingError.wrongStatus),
      );
      await repo.claim(_member, bread.id);
      expect(
        () => repo.markBought(_admin, bread.id),
        _throws(ShoppingError.notTheBuyer),
      );
    });

    test('a purchase is restocked only after Mark bought', () async {
      await repo.claim(_member, bread.id);
      expect(
        () => repo.markRestocked(_member, bread.id, 'p1'),
        _throws(ShoppingError.wrongStatus),
      );
    });

    test('only the admin assigns a buyer, even over a claim', () async {
      expect(
        () => repo.assign(_member, bread.id, _tom),
        _throws(ShoppingError.notAdmin),
      );
      await repo.claim(_admin, bread.id);
      final assigned = await repo.assign(_admin, bread.id, _tom);
      expect(assigned.assignedTo!.username, 'tom_b');
      expect(
        (await repo.markBought(_member, bread.id)).status,
        ShoppingStatus.purchasedAwaitingPantry,
      );
    });

    test('the buyer or the admin can release a claim', () async {
      await repo.claim(_admin, bread.id);
      expect(
        () => repo.release(_member, bread.id),
        _throws(ShoppingError.notTheBuyer),
      );
      final released = await repo.release(_admin, bread.id);
      expect(released.status, ShoppingStatus.toBuy);
      expect(released.assignedTo, isNull);
      expect(released.claimedAt, isNull);
    });

    test('a bought item can no longer be edited or deleted', () async {
      await repo.claim(_admin, bread.id);
      await repo.markBought(_admin, bread.id);
      expect(
        () => repo.delete(_admin, bread.id),
        _throws(ShoppingError.wrongStatus),
      );
    });
  });

  group('personal shortcut', () {
    test('no claim step: the owner marks bought from TO_BUY', () async {
      final repo = _repo();
      final milk = (await repo.list(_personal))[1];
      expect(
        () => repo.claim(_personal, milk.id),
        _throws(ShoppingError.householdOnly),
      );
      final bought = await repo.markBought(_personal, milk.id);
      expect(bought.status, ShoppingStatus.purchasedAwaitingPantry);
      expect(bought.assignedTo!.id, _jane.id);
    });
  });

  group('recipe hand-off', () {
    const pasta = 'Creamy Spinach Pasta';

    test('converts exact amounts and keeps the others as notes', () async {
      final repo = _repo();
      final added = await repo.addFromRecipe(_personal, const [
        MissingIngredient(
          name: 'Pasta',
          amountLabel: '200 g',
          recipeTitle: pasta,
        ),
        MissingIngredient(
          name: 'Cream',
          amountLabel: '100 ml',
          recipeTitle: pasta,
        ),
        MissingIngredient(
          name: 'Garlic',
          amountLabel: '2 cloves',
          recipeTitle: pasta,
        ),
      ]);
      expect(added, 3);
      final items = {for (final i in await repo.list(_personal)) i.name: i};
      expect(
        (items['Pasta']!.quantity, items['Pasta']!.unit),
        (0.2, PantryUnit.kg),
      );
      expect(items['Cream']!.unit, PantryUnit.liters);
      expect(items['Garlic']!.notes, 'Recipe needs 2 cloves');
      expect(items['Garlic']!.source, ShoppingSource.recipe);
      expect(items['Garlic']!.recipeTitle, pasta);
      expect(items['Garlic']!.list, ShoppingListType.quick);
    });

    test('skips names already pending on the Quick list', () async {
      final repo = _repo();
      final added = await repo.addFromRecipe(_personal, const [
        // "Milk" is already on the demo Quick list.
        MissingIngredient(name: 'milk', amountLabel: '1 L', recipeTitle: pasta),
        MissingIngredient(name: 'Eggs', amountLabel: '2', recipeTitle: pasta),
        MissingIngredient(name: 'EGGS', amountLabel: '2', recipeTitle: pasta),
      ]);
      expect(added, 1);
      expect(
        await repo.addFromRecipe(_personal, const [
          MissingIngredient(name: 'Eggs', amountLabel: '2', recipeTitle: pasta),
        ]),
        0,
      );
    });
  });

  test('a refused action changes nothing', () async {
    final repo = _repo();
    final before = await repo.list(_admin);
    await expectLater(
      repo.assign(_member, before.first.id, _tom),
      _throws(ShoppingError.notAdmin),
    );
    expect(
      (await repo.list(_admin)).map((i) => i.toJson()),
      before.map((i) => i.toJson()),
    );
  });
}
