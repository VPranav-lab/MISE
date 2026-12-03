import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/household/models/household_user.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';
import 'package:mise/features/shopping/data/recipe_amount.dart';
import 'package:mise/features/shopping/models/plan_month.dart';
import 'package:mise/features/shopping/models/shopping_item.dart';

void main() {
  group('PlanMonth', () {
    test('moves across years', () {
      expect(const PlanMonth(2026, 12).next, const PlanMonth(2027, 1));
      expect(const PlanMonth(2027, 1).previous, const PlanMonth(2026, 12));
    });

    test('label, key and parsing', () {
      const month = PlanMonth(2027, 1);
      expect(month.label, 'January 2027');
      expect(month.key, '2027-01');
      expect(PlanMonth.parse('2027-01'), month);
    });

    test('tryParse returns null for a malformed key', () {
      expect(PlanMonth.tryParse('2027-01'), const PlanMonth(2027, 1));
      expect(PlanMonth.tryParse('2027-13'), isNull);
      expect(PlanMonth.tryParse('2027-1'), isNull);
      expect(PlanMonth.tryParse('january'), isNull);
    });

    test('compares chronologically', () {
      final months = [
        const PlanMonth(2027, 2),
        const PlanMonth(2026, 12),
        const PlanMonth(2027, 1),
      ]..sort();
      expect(months.map((m) => m.key), ['2026-12', '2027-01', '2027-02']);
    });
  });

  group('parseRecipeAmount', () {
    test('exact units and conversions', () {
      expect(parseRecipeAmount('2 pieces'), (
        quantity: 2.0,
        unit: PantryUnit.pieces,
      ));
      expect(parseRecipeAmount('2'), (quantity: 2.0, unit: PantryUnit.pieces));
      expect(parseRecipeAmount('0.5 Kg'), (quantity: 0.5, unit: PantryUnit.kg));
      expect(parseRecipeAmount('200 g'), (quantity: 0.2, unit: PantryUnit.kg));
      expect(parseRecipeAmount('1 L'), (
        quantity: 1.0,
        unit: PantryUnit.liters,
      ));
      expect(parseRecipeAmount('100 ml'), (
        quantity: 0.1,
        unit: PantryUnit.liters,
      ));
      expect(parseRecipeAmount('1 pack'), (
        quantity: 1.0,
        unit: PantryUnit.packs,
      ));
      expect(parseRecipeAmount('1,5 kg'), (quantity: 1.5, unit: PantryUnit.kg));
    });

    test('no guess for kitchen measures', () {
      expect(parseRecipeAmount('2 cloves'), isNull);
      expect(parseRecipeAmount('1 tablespoon'), isNull);
      expect(parseRecipeAmount('a handful'), isNull);
    });
  });

  test('a ShoppingItem survives a JSON round trip', () {
    final item = ShoppingItem(
      id: 's1',
      name: 'Bread',
      quantity: 0.5,
      unit: PantryUnit.kg,
      notes: 'Whole grain',
      list: ShoppingListType.monthly,
      month: const PlanMonth(2027, 1),
      priority: ShoppingPriority.essential,
      status: ShoppingStatus.claimed,
      source: ShoppingSource.manual,
      addedBy: const HouseholdUser(
        id: 'k',
        username: 'kane_mise',
        firstName: 'Kane',
        lastName: 'Walker',
      ),
      assignedTo: const HouseholdUser(
        id: '1',
        username: 'alex_morgan',
        firstName: 'Alex',
        lastName: 'Morgan',
      ),
      createdAt: DateTime(2026, 12, 1),
      claimedAt: DateTime(2026, 12, 2),
    );
    expect(ShoppingItem.fromJson(item.toJson()).toJson(), item.toJson());
  });
}
