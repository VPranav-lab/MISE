import 'package:material_ui/material_ui.dart';

import 'data/pantry_repository.dart';
import 'models/pantry_item.dart';
import 'models/pantry_status.dart';

/// Pantry filters of the "Filter pantry items" dialog.
enum PantryFilter {
  all('All'),
  expiringSoon('Expiring soon'),
  lowStock('Low stock');

  const PantryFilter(this.label);

  final String label;
}

/// State of the Pantry screen: items, search, filter and edits.
///
/// Screens never change the list directly: they call these methods, which
/// save through the repository, and the screen rebuilds on
/// [notifyListeners].
class PantryController extends ChangeNotifier {
  PantryController(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final PantryRepository _repository;
  final DateTime Function() _clock;

  List<PantryItem> _items = const [];
  bool _loading = false;
  String? _loadError;
  String _query = '';
  PantryFilter _filter = PantryFilter.all;

  bool get loading => _loading;
  String? get loadError => _loadError;
  String get query => _query;
  PantryFilter get filter => _filter;
  List<PantryItem> get allItems => _items;
  DateTime get now => _clock();

  Set<PantryStatus> statusesFor(PantryItem item) => statusesOf(item, now);

  /// Items matching the search and filter, most urgent first: expired and
  /// expiring items by date, then the others by name (D1: "expiring items
  /// on top").
  List<PantryItem> get visibleItems {
    final q = _query.trim().toLowerCase();
    final result = _items.where((item) {
      if (q.isNotEmpty && !item.name.toLowerCase().contains(q)) return false;
      final s = statusesFor(item);
      return switch (_filter) {
        PantryFilter.all => true,
        PantryFilter.expiringSoon =>
          s.contains(PantryStatus.expiringSoon) ||
              s.contains(PantryStatus.expired),
        PantryFilter.lowStock => s.contains(PantryStatus.lowStock),
      };
    }).toList();

    int urgency(PantryItem i) {
      final s = statusesFor(i);
      final urgent =
          s.contains(PantryStatus.expired) ||
          s.contains(PantryStatus.expiringSoon);
      return urgent ? daysUntilExpiry(i, now)! : 1 << 30;
    }

    result.sort((a, b) {
      final byUrgency = urgency(a).compareTo(urgency(b));
      return byUrgency != 0
          ? byUrgency
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return result;
  }

  Future<void> load() async {
    _loading = true;
    _loadError = null;
    notifyListeners();
    try {
      _items = await _repository.list();
    } on Object {
      _loadError = 'Could not load your pantry.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  void setFilter(PantryFilter value) {
    _filter = value;
    notifyListeners();
  }

  /// Updates the screen immediately, then saves. If saving fails the old
  /// quantity comes back and the error is rethrown for the screen to show.
  Future<void> changeQuantity(String id, double quantity) async {
    final index = _items.indexWhere((i) => i.id == id);
    if (index < 0) return;
    final previous = _items[index];
    _replace(index, previous.copyWith(quantity: quantity < 0 ? 0 : quantity));
    try {
      final saved = await _repository.updateQuantity(id, quantity);
      final i = _items.indexWhere((item) => item.id == id);
      if (i >= 0) _replace(i, saved);
    } on Object {
      final i = _items.indexWhere((item) => item.id == id);
      if (i >= 0) _replace(i, previous);
      rethrow;
    }
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    _items = _items.where((i) => i.id != id).toList();
    notifyListeners();
  }

  Future<AddResult> add(PantryItemDraft draft) async {
    final result = await _repository.add(draft);
    _items = await _repository.list();
    notifyListeners();
    return result;
  }

  void _replace(int index, PantryItem item) {
    _items = [..._items]..[index] = item;
    notifyListeners();
  }
}
