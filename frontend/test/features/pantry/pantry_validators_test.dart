import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/pantry/pantry_validators.dart';

void main() {
  test('parseAmount accepts dots and commas', () {
    expect(parseAmount('2'), 2);
    expect(parseAmount(' 0.5 '), 0.5);
    expect(parseAmount('0,5'), 0.5);
    expect(parseAmount('abc'), isNull);
    expect(parseAmount(''), isNull);
  });

  test('quantity must be a positive number', () {
    expect(PantryValidators.quantity('1'), isNull);
    expect(PantryValidators.quantity('0,5'), isNull);
    expect(PantryValidators.quantity(''), 'Quantity is required');
    expect(PantryValidators.quantity('0'), 'Quantity must be more than 0');
    expect(PantryValidators.quantity('-2'), 'Quantity must be more than 0');
    expect(PantryValidators.quantity('two'), isNotNull);
  });

  test('minimum stock is optional but never negative', () {
    expect(PantryValidators.minStock(''), isNull);
    expect(PantryValidators.minStock('0'), isNull);
    expect(PantryValidators.minStock('-1'), isNotNull);
  });

  test('name is required', () {
    expect(PantryValidators.name('  '), 'Food name is required');
    expect(PantryValidators.name('Milk'), isNull);
  });
}
