import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import '../household/models/household_user.dart';
import '../recipes/data/shopping_handoff.dart';
import 'data/shopping_repository.dart';
import 'models/plan_month.dart';
import 'models/shopping_item.dart';

/// The three sections of the Quick list and of a Monthly plan (UI-06/07).
typedef ShoppingSections = ({
  List<ShoppingItem> toBuy,
  List<ShoppingItem> claimed,
  List<ShoppingItem> purchased,
});

/// Monthly Plan summary (UI-07).
typedef MonthSummary = ({
  int planned,
  int bought,
  int remaining,
  int unassigned,
  int essentialsLeft,
});

/// State of the shopping screens for the active workspace.
///
/// Created by `WorkspaceScope`, so each workspace (personal or household)
/// gets its own instance. It is also the Recipes → Shopping hand-off:
/// "Add missing items" writes to the real Quick list and the list screen
/// updates at once.
class ShoppingController extends ChangeNotifier implements ShoppingHandoff {
  ShoppingController({
    required this._repository,
    required this._session,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ShoppingRepository _repository;
  final SessionController _session;
  final DateTime Function() _clock;

  List<ShoppingItem> _items = const [];
  bool _loading = false;
  bool _busy = false;
  String? _loadError;
  bool _disposed = false;

  bool get loading => _loading;

  /// An action is running: screens disable their buttons.
  bool get busy => _busy;
  String? get loadError => _loadError;
  List<ShoppingItem> get allItems => _items;
  PlanMonth get currentMonth => PlanMonth.of(_clock());

  /// Read at every action, not stored: the role can change inside the same
  /// workspace (ownership transfer).
  ShoppingActor get actor {
    final account = _session.account!;
    final household = account.workspace.household;
    final role = !account.workspace.isHousehold || household == null
        ? ShoppingRole.personal
        : household.isAdmin
        ? ShoppingRole.admin
        : ShoppingRole.member;
    return ShoppingActor(HouseholdUser.fromAuth(account.user), role);
  }

  /// Personal Use hides ASSIGNED / CLAIMED (agreed shortcut).
  bool get isPersonal => !actor.role.inHousehold;

  // ---------------------------------------------------------------------
  // Views

  /// Pending items of the Quick list, or of [month]'s plan, by section.
  /// Restocked items are done and leave the list.
  ShoppingSections sectionsFor(ShoppingListType list, {PlanMonth? month}) {
    final items = _itemsOf(list, month).where((i) => i.isPending).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    List<ShoppingItem> withStatus(ShoppingStatus s) =>
        items.where((i) => i.status == s).toList();
    return (
      toBuy: withStatus(ShoppingStatus.toBuy),
      claimed: withStatus(ShoppingStatus.claimed),
      purchased: withStatus(ShoppingStatus.purchasedAwaitingPantry),
    );
  }

  /// Counts of [month]'s plan. Bought includes items already restocked.
  MonthSummary summaryFor(PlanMonth month) {
    final items = _itemsOf(ShoppingListType.monthly, month).toList();
    final bought = items
        .where(
          (i) =>
              i.status == ShoppingStatus.purchasedAwaitingPantry ||
              i.status == ShoppingStatus.restocked,
        )
        .length;
    final notBought = items.where(
      (i) =>
          i.status == ShoppingStatus.toBuy ||
          i.status == ShoppingStatus.claimed,
    );
    return (
      planned: items.length,
      bought: bought,
      remaining: items.length - bought,
      unassigned: notBought
          .where((i) => i.status == ShoppingStatus.toBuy)
          .length,
      essentialsLeft: notBought
          .where((i) => i.priority == ShoppingPriority.essential)
          .length,
    );
  }

  Iterable<ShoppingItem> _itemsOf(ShoppingListType list, PlanMonth? month) =>
      _items.where(
        (i) =>
            i.list == list &&
            (list == ShoppingListType.quick || i.month == month),
      );

  // ---------------------------------------------------------------------
  // Actions

  Future<void> load() async {
    _loading = true;
    _loadError = null;
    notifyListeners();
    try {
      _items = await _repository.list(actor);
    } on Object {
      _loadError = 'Could not load the shopping list.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<ShoppingItem> add(ShoppingItemDraft draft) =>
      _run(() => _repository.add(actor, draft));

  Future<ShoppingItem> updateItem(ShoppingItem item, ShoppingItemDraft draft) =>
      _run(() => _repository.update(actor, item.id, draft));

  Future<void> delete(ShoppingItem item) =>
      _run(() => _repository.delete(actor, item.id));

  /// "I'll buy this".
  Future<ShoppingItem> claim(ShoppingItem item) =>
      _run(() => _repository.claim(actor, item.id));

  /// Admin "Assign buyer".
  Future<ShoppingItem> assign(ShoppingItem item, HouseholdUser buyer) =>
      _run(() => _repository.assign(actor, item.id, buyer));

  Future<ShoppingItem> release(ShoppingItem item) =>
      _run(() => _repository.release(actor, item.id));

  /// "Mark bought": the Pantry is not changed.
  Future<ShoppingItem> markBought(ShoppingItem item) =>
      _run(() => _repository.markBought(actor, item.id));

  /// After the restock form saved [pantryItemId] to the Pantry.
  Future<ShoppingItem> markRestocked(ShoppingItem item, String pantryItemId) =>
      _run(() => _repository.markRestocked(actor, item.id, pantryItemId));

  /// [ShoppingHandoff] used by Recipes ("Add missing items").
  @override
  Future<int> addMissing(List<MissingIngredient> items) =>
      _run(() => _repository.addFromRecipe(actor, items));

  /// Runs an action and reloads the list. A [ShoppingException] is
  /// rethrown for the screen to show its message.
  Future<T> _run<T>(Future<T> Function() action) async {
    _busy = true;
    notifyListeners();
    try {
      final result = await action();
      _items = await _repository.list(actor);
      return result;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Ignores a late notification after the workspace was left.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }
}
