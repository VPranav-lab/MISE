import '../../../widgets/atoms/quantity_stepper.dart';
import 'pantry_item.dart';

/// Status shown on a pantry card. An item can have several at once
/// (e.g. low stock *and* expiring soon).
enum PantryStatus { expired, expiringSoon, lowStock }

/// "Expiring soon" means within this many days, today included
/// (D2: milk in 2 days is expiring, eggs in 5 days are not).
const int kExpiringSoonDays = 3;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole calendar days from [now] to the expiry date (negative if passed).
int? daysUntilExpiry(PantryItem item, DateTime now) {
  final expiry = item.expiryDate;
  if (expiry == null) return null;
  // Use UTC days so daylight-saving changes never shift the count.
  final a = _day(now), b = _day(expiry);
  return DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}

Set<PantryStatus> statusesOf(PantryItem item, DateTime now) {
  final result = <PantryStatus>{};
  final days = daysUntilExpiry(item, now);
  if (days != null && days < 0) {
    result.add(PantryStatus.expired);
  } else if (days != null && days <= kExpiringSoonDays) {
    result.add(PantryStatus.expiringSoon);
  }
  final min = item.minStock;
  if (min != null && item.quantity < min) result.add(PantryStatus.lowStock);
  return result;
}

/// "Expires in 5 days", "Expires tomorrow", "Expired 2 days ago"...
/// Wording for passed dates asks to check the item rather than saying it
/// is unsafe (D1, FR8).
String? expiryLabel(PantryItem item, DateTime now) {
  final days = daysUntilExpiry(item, now);
  if (days == null) return null;
  if (days < -1) return 'Expired ${-days} days ago · please check';
  if (days == -1) return 'Expired yesterday · please check';
  if (days == 0) return 'Expires today';
  if (days == 1) return 'Expires tomorrow';
  if (days < 30) return 'Expires in $days days';
  final months = days ~/ 30;
  return months == 1 ? 'Expires in 1 month' : 'Expires in $months months';
}

/// "2 Kg", "1.5 L", "3" (pieces), "2 packs".
String formatAmount(double quantity, PantryUnit unit) {
  final n = QuantityStepper.format(quantity);
  return unit.shortLabel.isEmpty ? n : '$n ${unit.shortLabel}';
}

/// Second line of the card: "Fridge · Min 3", "Cupboard · Min 2 Kg".
String storageLine(PantryItem item) {
  final min = item.minStock;
  if (min == null) return item.storage.label;
  return '${item.storage.label} · Min ${formatAmount(min, item.unit)}';
}
