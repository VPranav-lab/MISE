import '../pantry/models/pantry_item.dart';
import '../pantry/models/pantry_status.dart';
import '../shopping/shopping_controller.dart';

/// What the Home dashboard shows about the pantry (UI-08), computed from
/// the real items of the active workspace, never stored separately.
typedef PantryOverview = ({
  int total,
  List<PantryItem> lowStock,

  /// Expired or expiring soon, most urgent first.
  List<PantryItem> expiring,
});

PantryOverview pantryOverviewOf(List<PantryItem> items, DateTime now) {
  final lowStock = <PantryItem>[];
  final expiring = <PantryItem>[];
  for (final item in items) {
    final statuses = statusesOf(item, now);
    if (statuses.contains(PantryStatus.lowStock)) lowStock.add(item);
    if (statuses.contains(PantryStatus.expired) ||
        statuses.contains(PantryStatus.expiringSoon)) {
      expiring.add(item);
    }
  }
  lowStock.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  // Items here always have a date, so `!` is safe.
  expiring.sort(
    (a, b) => daysUntilExpiry(a, now)!.compareTo(daysUntilExpiry(b, now)!),
  );
  return (total: items.length, lowStock: lowStock, expiring: expiring);
}

/// "Good morning", "Good afternoon" or "Good evening".
String greetingFor(DateTime now) {
  if (now.hour >= 5 && now.hour < 12) return 'Good morning';
  if (now.hour >= 12 && now.hour < 18) return 'Good afternoon';
  return 'Good evening';
}

/// "24 pantry items", "1 pantry item".
String pantryCountLabel(int n) => '$n pantry ${n == 1 ? 'item' : 'items'}';

/// "2 low-stock · 3 expiring soon".
String overviewDetails(PantryOverview o) =>
    '${o.lowStock.length} low-stock · ${o.expiring.length} expiring soon';

/// "Low on Milk", "Low on Eggs and Milk", "Low on Eggs, Milk and 2 more".
/// No verb to agree with the name ("Eggs is" / "Milk are").
String lowStockSentence(List<PantryItem> items) {
  final names = items.map((i) => i.name).toList();
  return switch (names) {
    [] => 'Nothing is running low',
    [final one] => 'Low on $one',
    [final a, final b] => 'Low on $a and $b',
    [final a, final b, ...final rest] =>
      'Low on $a, $b and ${rest.length} more',
  };
}

/// "Spinach: expires tomorrow", "Yogurt: expired 2 days ago · please
/// check", followed by "· 2 more" when other items are also expiring.
String expiringSentence(List<PantryItem> items, DateTime now) {
  if (items.isEmpty) return 'Nothing is expiring soon';
  final first = items.first;
  // expiryLabel gives "Expires tomorrow": lower-case it after the name.
  final label = expiryLabel(first, now)!;
  final sentence =
      '${first.name}: ${label[0].toLowerCase()}${label.substring(1)}';
  final more = items.length - 1;
  return more == 0 ? sentence : '$sentence · $more more';
}

/// "8 items planned", "1 item planned".
String plannedCountLabel(int n) => '$n ${n == 1 ? 'item' : 'items'} planned';

/// Second line of Home's monthly card. Household: "3 items still need a
/// buyer"; Personal Use has no buyers: "3 items still to buy".
String stillToDoLabel(MonthSummary s, {required bool personal}) {
  if (personal) {
    return s.remaining == 0
        ? 'Everything is bought'
        : '${s.remaining} ${s.remaining == 1 ? 'item' : 'items'} still to buy';
  }
  return switch (s.unassigned) {
    0 => 'Every item has a buyer',
    1 => '1 item still needs a buyer',
    final n => '$n items still need a buyer',
  };
}
