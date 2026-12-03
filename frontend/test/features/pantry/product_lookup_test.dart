import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/pantry/data/product_lookup.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';

void main() {
  const lookup = LocalProductLookup();

  test('finds a known product with suggested unit and storage', () async {
    final milk = await lookup.find(' 3428270003131 ');
    expect(milk?.name, 'Whole milk');
    expect(milk?.unit, PantryUnit.liters);
    expect(milk?.storage, StorageLocation.fridge);
  });

  test('returns null for an unknown code', () async {
    expect(await lookup.find('0000000000000'), isNull);
  });
}
