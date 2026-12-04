import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/home/home_overview.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';

final _now = DateTime(2026, 12, 4, 9);

PantryItem _item(
  String name, {
  double quantity = 5,
  double? minStock,
  int? expiresInDays,
}) => PantryItem(
  id: name,
  name: name,
  quantity: quantity,
  unit: PantryUnit.pieces,
  storage: StorageLocation.fridge,
  minStock: minStock,
  expiryDate: expiresInDays == null
      ? null
      : DateTime(_now.year, _now.month, _now.day + expiresInDays),
);

void main() {
  group('pantryOverviewOf', () {
    test('counts every item and sorts what needs attention', () {
      final o = pantryOverviewOf([
        _item('Rice', expiresInDays: 60),
        _item('Milk', expiresInDays: 2),
        _item('Eggs', quantity: 2, minStock: 3),
        _item('Yogurt', expiresInDays: -1),
        _item('Apples', quantity: 0, minStock: 1, expiresInDays: 1),
      ], _now);

      expect(o.total, 5);
      expect(o.lowStock.map((i) => i.name), ['Apples', 'Eggs']);
      // Expired first, then by date.
      expect(o.expiring.map((i) => i.name), ['Yogurt', 'Apples', 'Milk']);
    });

    test('an empty pantry needs no attention', () {
      final o = pantryOverviewOf(const [], _now);
      expect(o.total, 0);
      expect(o.lowStock, isEmpty);
      expect(o.expiring, isEmpty);
    });
  });

  test('greeting follows the time of day', () {
    expect(greetingFor(DateTime(2026, 12, 4, 7)), 'Good morning');
    expect(greetingFor(DateTime(2026, 12, 4, 13)), 'Good afternoon');
    expect(greetingFor(DateTime(2026, 12, 4, 21)), 'Good evening');
    expect(greetingFor(DateTime(2026, 12, 4, 2)), 'Good evening');
  });

  test('labels use singular and plural', () {
    expect(pantryCountLabel(1), '1 pantry item');
    expect(pantryCountLabel(24), '24 pantry items');
    expect(plannedCountLabel(1), '1 item planned');
    expect(plannedCountLabel(8), '8 items planned');
  });

  test('low stock sentence names up to two items', () {
    expect(lowStockSentence([_item('Milk')]), 'Low on Milk');
    expect(
      lowStockSentence([_item('Eggs'), _item('Milk')]),
      'Low on Eggs and Milk',
    );
    expect(
      lowStockSentence([
        _item('Eggs'),
        _item('Milk'),
        _item('Rice'),
        _item('Salt'),
      ]),
      'Low on Eggs, Milk and 2 more',
    );
  });

  test('expiring sentence names the most urgent item', () {
    expect(
      expiringSentence([_item('Spinach', expiresInDays: 1)], _now),
      'Spinach: expires tomorrow',
    );
    expect(
      expiringSentence([
        _item('Yogurt', expiresInDays: -2),
        _item('Milk', expiresInDays: 2),
      ], _now),
      'Yogurt: expired 2 days ago · please check · 1 more',
    );
  });

  test('monthly card line depends on the mode', () {
    const s = (
      planned: 4,
      bought: 1,
      remaining: 3,
      unassigned: 2,
      essentialsLeft: 1,
    );
    expect(stillToDoLabel(s, personal: false), '2 items still need a buyer');
    expect(stillToDoLabel(s, personal: true), '3 items still to buy');
    const done = (
      planned: 2,
      bought: 2,
      remaining: 0,
      unassigned: 0,
      essentialsLeft: 0,
    );
    expect(stillToDoLabel(done, personal: false), 'Every item has a buyer');
    expect(stillToDoLabel(done, personal: true), 'Everything is bought');
  });
}
