import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/pantry/data/local_pantry_repository.dart';
import 'package:mise/features/pantry/data/pantry_repository.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';
import 'package:mise/features/pantry/pantry_controller.dart';

final _today = DateTime(2026, 11, 30);

/// In-memory repository; can be told to fail on save.
class _FakeRepo implements PantryRepository {
  _FakeRepo(this.items);

  List<PantryItem> items;
  bool failSaves = false;

  @override
  Future<List<PantryItem>> list() async => [...items];

  @override
  Future<AddResult> add(PantryItemDraft draft) async {
    final item = draft.toItem('new');
    items = [...items, item];
    return AddResult(item, merged: false);
  }

  @override
  Future<PantryItem> updateQuantity(String id, double quantity) async {
    if (failSaves) throw Exception('offline');
    final i = items.indexWhere((e) => e.id == id);
    items[i] = items[i].copyWith(quantity: quantity);
    return items[i];
  }

  @override
  Future<void> delete(String id) async =>
      items = items.where((e) => e.id != id).toList();
}

void main() {
  late _FakeRepo repo;
  late PantryController controller;

  setUp(() async {
    repo = _FakeRepo(demoPantry(_today));
    controller = PantryController(repo, clock: () => _today);
    await controller.load();
  });

  List<String> names() => controller.visibleItems.map((i) => i.name).toList();

  test('urgent items come first, then alphabetical', () {
    expect(names(), ['Spinach', 'Milk', 'Eggs', 'Rice', 'Tomatoes']);
  });

  test('search matches part of the name, case-insensitive', () {
    controller.setQuery('MIL');
    expect(names(), ['Milk']);
  });

  test('filters: expiring soon and low stock', () {
    controller.setFilter(PantryFilter.expiringSoon);
    expect(names(), ['Spinach', 'Milk']);
    controller.setFilter(PantryFilter.lowStock);
    expect(names(), ['Eggs']);
    controller.setFilter(PantryFilter.all);
    expect(names(), hasLength(5));
  });

  test('raising eggs to the minimum removes them from low stock', () async {
    await controller.changeQuantity('demo-eggs', 3);
    controller.setFilter(PantryFilter.lowStock);
    expect(names(), isEmpty);
    expect(repo.items.firstWhere((i) => i.id == 'demo-eggs').quantity, 3);
  });

  test('a failed save restores the previous quantity', () async {
    repo.failSaves = true;
    await expectLater(
      controller.changeQuantity('demo-eggs', 9),
      throwsA(isA<Exception>()),
    );
    expect(
      controller.allItems.firstWhere((i) => i.id == 'demo-eggs').quantity,
      2,
    );
  });

  test('delete removes the item from the list and the repository', () async {
    await controller.delete('demo-rice');
    expect(names(), isNot(contains('Rice')));
    expect(repo.items.where((i) => i.id == 'demo-rice'), isEmpty);
  });
}
