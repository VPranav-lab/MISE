import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/household/models/household_user.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';
import 'package:mise/features/shopping/data/shopping_repository.dart';
import 'package:mise/features/shopping/models/shopping_item.dart';
import 'package:mise/features/shopping/shopping_format.dart';
import 'package:mise/features/shopping/widgets/shopping_item_card.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../helpers/host.dart';

const _me = HouseholdUser(
  id: '1',
  username: 'alex_morgan',
  firstName: 'Alex',
  lastName: 'Morgan',
);
const _kane = HouseholdUser(
  id: 'k',
  username: 'kane_mise',
  firstName: 'Kane',
  lastName: 'Walker',
);

const _personal = ShoppingActor(_me, ShoppingRole.personal);
const _member = ShoppingActor(_me, ShoppingRole.member);
const _admin = ShoppingActor(_me, ShoppingRole.admin);

ShoppingItem _bread({
  ShoppingStatus status = ShoppingStatus.toBuy,
  HouseholdUser? buyer,
  String? recipe,
}) => ShoppingItem(
  id: 's1',
  name: 'Bread',
  quantity: 0.5,
  unit: PantryUnit.kg,
  list: ShoppingListType.quick,
  status: status,
  source: recipe == null ? ShoppingSource.manual : ShoppingSource.recipe,
  recipeTitle: recipe,
  addedBy: _kane,
  assignedTo: buyer,
  createdAt: DateTime(2026, 12, 1),
);

void main() {
  group('labels', () {
    test('amounts keep fractions and name the unit', () {
      expect(shoppingAmountLabel(0.5, PantryUnit.kg), '0.5 Kg');
      expect(shoppingAmountLabel(1, PantryUnit.liters), '1 L');
      expect(shoppingAmountLabel(1, PantryUnit.packs), '1 pack');
      expect(shoppingAmountLabel(3, PantryUnit.packs), '3 packs');
      expect(shoppingAmountLabel(1, PantryUnit.pieces), '1 piece');
      expect(shoppingAmountLabel(2.5, PantryUnit.pieces), '2.5 pieces');
    });

    test('details line: contributor or recipe', () {
      expect(
        shoppingDetailsLine(_bread(), meId: _me.id, personal: false),
        '0.5 Kg · Added by Kane',
      );
      expect(
        shoppingDetailsLine(_bread(), meId: _kane.id, personal: false),
        '0.5 Kg · Added by you',
      );
      expect(
        shoppingDetailsLine(_bread(), meId: _me.id, personal: true),
        '0.5 Kg',
      );
      expect(
        shoppingDetailsLine(
          _bread(recipe: 'Creamy Spinach Pasta'),
          meId: _me.id,
          personal: false,
        ),
        '0.5 Kg · For Creamy Spinach Pasta',
      );
    });

    test('buyer line', () {
      expect(shoppingBuyerLine(_bread(), meId: _me.id), isNull);
      expect(
        shoppingBuyerLine(
          _bread(status: ShoppingStatus.claimed, buyer: _me),
          meId: _me.id,
        ),
        'Buyer: You',
      );
      expect(
        shoppingBuyerLine(
          _bread(status: ShoppingStatus.purchasedAwaitingPantry, buyer: _kane),
          meId: _me.id,
        ),
        'Purchased by Kane',
      );
    });
  });

  group('actions by status and role', () {
    test('to buy', () {
      expect(shoppingCardActions(_bread(), _personal), (
        claim: false,
        markBought: true,
        assign: false,
        restock: false,
      ));
      expect(shoppingCardActions(_bread(), _member), (
        claim: true,
        markBought: false,
        assign: false,
        restock: false,
      ));
      expect(shoppingCardActions(_bread(), _admin).assign, isTrue);
    });

    test('claimed: only the buyer marks bought, the admin reassigns', () {
      final mine = _bread(status: ShoppingStatus.claimed, buyer: _me);
      final kanes = _bread(status: ShoppingStatus.claimed, buyer: _kane);
      expect(shoppingCardActions(mine, _member).markBought, isTrue);
      expect(shoppingCardActions(kanes, _member), (
        claim: false,
        markBought: false,
        assign: false,
        restock: false,
      ));
      expect(shoppingCardActions(kanes, _admin).assign, isTrue);
      expect(shoppingCardActions(mine, _admin).assign, isFalse);
    });

    test('purchased: add to pantry', () {
      final bought = _bread(
        status: ShoppingStatus.purchasedAwaitingPantry,
        buyer: _me,
      );
      expect(shoppingCardActions(bought, _member).restock, isTrue);
    });
  });

  testWidgets('a member sees "I\'ll buy this" and reports the tap', (
    tester,
  ) async {
    var claimed = 0;
    await tester.pumpWidget(
      host(
        ShoppingItemCard(
          item: _bread(),
          actor: _member,
          onClaim: () => claimed++,
        ),
      ),
    );
    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('0.5 Kg · Added by Kane'), findsOneWidget);
    expect(find.text('Assign buyer'), findsNothing);
    await tester.tap(find.widgetWithText(MiseButton, "I'll buy this"));
    expect(claimed, 1);
  });

  testWidgets('buttons are disabled while an action runs', (tester) async {
    await tester.pumpWidget(
      host(
        ShoppingItemCard(
          item: _bread(),
          actor: _personal,
          enabled: false,
          onMarkBought: () {},
        ),
      ),
    );
    final button = tester.widget<MiseButton>(find.byType(MiseButton));
    expect(button.label, 'Mark bought');
    expect(button.onPressed, isNull);
  });

  testWidgets('a purchased item offers the pantry step', (tester) async {
    await tester.pumpWidget(
      host(
        ShoppingItemCard(
          item: _bread(
            status: ShoppingStatus.purchasedAwaitingPantry,
            buyer: _me,
          ),
          actor: _member,
          onRestock: () {},
        ),
      ),
    );
    expect(find.text('Purchased by you'), findsOneWidget);
    expect(
      find.widgetWithText(MiseButton, 'Add details & save to Pantry'),
      findsOneWidget,
    );
  });
}
