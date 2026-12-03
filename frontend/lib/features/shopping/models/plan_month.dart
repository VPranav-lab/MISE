/// A calendar month of the Monthly Shopping Plan (backend `monthly_plans`
/// `plan_year` + `plan_month`).
///
/// Immutable value with `==`, so it can be compared and used as a map key.
class PlanMonth implements Comparable<PlanMonth> {
  const PlanMonth(this.year, this.month)
    : assert(month >= 1 && month <= 12, 'month is 1-12');

  factory PlanMonth.of(DateTime date) => PlanMonth(date.year, date.month);

  /// Parses the storage key "2027-01".
  factory PlanMonth.parse(String key) {
    final [year, month] = key.split('-');
    return PlanMonth(int.parse(year), int.parse(month));
  }

  /// Like [PlanMonth.parse], but null for a malformed key (e.g. a hand-typed
  /// `?month=` in a link) instead of throwing.
  static PlanMonth? tryParse(String key) {
    final match = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(key);
    if (match == null) return null;
    final month = int.parse(match.group(2)!);
    if (month < 1 || month > 12) return null;
    return PlanMonth(int.parse(match.group(1)!), month);
  }

  final int year;
  final int month;

  static const _names = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// Month arithmetic is delegated to [DateTime], which wraps December
  /// into January of the next year.
  PlanMonth get next => PlanMonth.of(DateTime(year, month + 1));
  PlanMonth get previous => PlanMonth.of(DateTime(year, month - 1));

  /// "January 2027".
  String get label => '${_names[month - 1]} $year';

  /// "2027-01": sorts chronologically as text.
  String get key => '$year-${month.toString().padLeft(2, '0')}';

  @override
  int compareTo(PlanMonth other) =>
      year != other.year ? year - other.year : month - other.month;

  @override
  bool operator ==(Object other) =>
      other is PlanMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => key;
}
