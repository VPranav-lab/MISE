/// Parses a typed amount. Accepts "2", "0.5" and "0,5" (comma keyboards).
/// Returns null when the text is not a number.
double? parseAmount(String? text) {
  final t = (text ?? '').trim().replaceAll(',', '.');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

abstract final class PantryValidators {
  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Food name is required';
    if (v.length > 80) return 'Use 80 characters or fewer';
    return null;
  }

  /// Required, positive (handover: "Name and positive quantity validated").
  static String? quantity(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Quantity is required';
    final n = parseAmount(value);
    if (n == null) return 'Enter a number, e.g. 2 or 0.5';
    if (n <= 0) return 'Quantity must be more than 0';
    if (n > 10000) return 'Quantity is too large';
    return null;
  }

  /// Optional; when given it must be zero or more.
  static String? minStock(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    final n = parseAmount(value);
    if (n == null) return 'Enter a number, e.g. 2 or 0.5';
    if (n < 0) return 'Minimum cannot be negative';
    return null;
  }
}
