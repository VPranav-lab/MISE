import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';

void main() {
  test('JSON round trip keeps fractions and stores the expiry as a day', () {
    final item = PantryItem(
      id: '1',
      name: 'Bread',
      quantity: 0.5,
      unit: PantryUnit.kg,
      storage: StorageLocation.cupboard,
      expiryDate: DateTime(2026, 12, 3, 18, 30),
      minStock: 1,
    );

    final json = item.toJson();
    expect(json['expiryDate'], '2026-12-03');
    expect(json['unit'], 'kg');

    final back = PantryItem.fromJson(json);
    expect(back.quantity, 0.5);
    expect(back.unit, PantryUnit.kg);
    expect(back.storage, StorageLocation.cupboard);
    expect(back.expiryDate, DateTime(2026, 12, 3));
    expect(back.minStock, 1);
    expect(back.barcode, isNull);
  });

  test('copyWith changes only the quantity', () {
    const item = PantryItem(
      id: '1',
      name: 'Eggs',
      quantity: 2,
      unit: PantryUnit.pieces,
      storage: StorageLocation.fridge,
      minStock: 3,
    );
    final updated = item.copyWith(quantity: 3);
    expect(updated.quantity, 3);
    expect(updated.name, 'Eggs');
    expect(updated.minStock, 3);
  });

  test('a draft trims the name when it becomes an item', () {
    const draft = PantryItemDraft(
      name: '  Milk ',
      quantity: 1,
      unit: PantryUnit.liters,
      storage: StorageLocation.fridge,
    );
    expect(draft.toItem('7').name, 'Milk');
  });
}
