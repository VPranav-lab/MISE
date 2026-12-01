import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';
import 'package:mise/features/pantry/models/pantry_status.dart';

final _now = DateTime(2026, 11, 30, 21, 45);

PantryItem _item({
  double quantity = 2,
  double? min,
  int? inDays,
  PantryUnit unit = PantryUnit.pieces,
}) => PantryItem(
  id: '1',
  name: 'Eggs',
  quantity: quantity,
  unit: unit,
  storage: StorageLocation.fridge,
  minStock: min,
  expiryDate: inDays == null ? null : DateTime(2026, 11, 30 + inDays),
);

void main() {
  group('statusesOf', () {
    test('D2 examples: eggs low, milk expiring, rice available', () {
      expect(statusesOf(_item(quantity: 2, min: 3, inDays: 5), _now), {
        PantryStatus.lowStock,
      });
      expect(statusesOf(_item(quantity: 2, min: 1, inDays: 2), _now), {
        PantryStatus.expiringSoon,
      });
      expect(statusesOf(_item(quantity: 4, min: 2, inDays: 60), _now), isEmpty);
    });

    test('expiring soon includes today and day 3, not day 4', () {
      expect(statusesOf(_item(inDays: 0), _now), {PantryStatus.expiringSoon});
      expect(statusesOf(_item(inDays: 3), _now), {PantryStatus.expiringSoon});
      expect(statusesOf(_item(inDays: 4), _now), isEmpty);
    });

    test('a passed date is expired, and statuses can combine', () {
      expect(statusesOf(_item(quantity: 1, min: 3, inDays: -1), _now), {
        PantryStatus.expired,
        PantryStatus.lowStock,
      });
    });

    test('equal to the minimum is not low stock', () {
      expect(statusesOf(_item(quantity: 3, min: 3), _now), isEmpty);
    });
  });

  test('expiryLabel wording', () {
    expect(expiryLabel(_item(), _now), isNull);
    expect(expiryLabel(_item(inDays: 0), _now), 'Expires today');
    expect(expiryLabel(_item(inDays: 1), _now), 'Expires tomorrow');
    expect(expiryLabel(_item(inDays: 5), _now), 'Expires in 5 days');
    expect(expiryLabel(_item(inDays: 61), _now), 'Expires in 2 months');
    expect(
      expiryLabel(_item(inDays: -3), _now),
      'Expired 3 days ago · please check',
    );
  });

  test('storageLine shows the minimum with its unit', () {
    expect(storageLine(_item(min: 3)), 'Fridge · Min 3');
    expect(
      storageLine(_item(min: 2, unit: PantryUnit.kg)),
      'Fridge · Min 2 Kg',
    );
    expect(storageLine(_item()), 'Fridge');
  });

  test('formatAmount keeps fractions', () {
    expect(formatAmount(0.5, PantryUnit.kg), '0.5 Kg');
    expect(formatAmount(3, PantryUnit.pieces), '3');
  });
}
