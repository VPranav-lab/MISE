import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/pantry/data/local_pantry_repository.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final _today = DateTime(2026, 11, 30);

LocalPantryRepository _repo(String workspace) => LocalPantryRepository(
  prefs: SharedPreferencesAsync(),
  workspaceId: workspace,
  clock: () => _today,
);

const _milk = PantryItemDraft(
  name: ' milk ',
  quantity: 1,
  unit: PantryUnit.liters,
  storage: StorageLocation.fridge,
);

void main() {
  setUp(() {
    // Fresh in-memory storage for every test.
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('first launch seeds the demo pantry', () async {
    final items = await _repo('1').list();
    expect(items.map((i) => i.name), contains('Eggs'));
    expect(
      items.firstWhere((i) => i.name == 'Spinach').expiryDate,
      DateTime(2026, 12, 1),
    );
  });

  test('changes persist across repository instances (app restart)', () async {
    final first = _repo('1');
    await first.updateQuantity('demo-eggs', 5);
    await first.delete('demo-rice');

    final items = await _repo('1').list();
    expect(items.firstWhere((i) => i.id == 'demo-eggs').quantity, 5);
    expect(items.where((i) => i.id == 'demo-rice'), isEmpty);
  });

  test('workspaces have separate pantries', () async {
    await _repo('personal').delete('demo-eggs');
    final household = await _repo('household').list();
    expect(household.where((i) => i.id == 'demo-eggs'), hasLength(1));
  });

  test('the same product and expiry merges into one line', () async {
    final repo = _repo('1');
    final result = await repo.add(_milk);
    expect(result.merged, isFalse);

    final again = await repo.add(_milk);
    expect(again.merged, isTrue);
    expect(again.item.quantity, 2);
  });

  test('a different expiry date is kept as a separate lot', () async {
    final repo = _repo('1');
    final before = (await repo.list()).length;
    await repo.add(
      PantryItemDraft(
        name: 'Milk',
        quantity: 1,
        unit: PantryUnit.liters,
        storage: StorageLocation.fridge,
        expiryDate: DateTime(2026, 12, 20),
      ),
    );
    expect(await repo.list(), hasLength(before + 1));
  });

  test('quantities never go below zero', () async {
    final item = await _repo('1').updateQuantity('demo-eggs', -3);
    expect(item.quantity, 0);
  });
}
