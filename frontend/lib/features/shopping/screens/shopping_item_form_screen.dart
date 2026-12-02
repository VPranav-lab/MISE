import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_chip.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/atoms/quantity_stepper.dart';
import '../../../widgets/molecules/back_link.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../../widgets/molecules/mise_dialog.dart';
import '../../pantry/models/pantry_item.dart';
import '../../pantry/pantry_validators.dart';
import '../data/local_shopping_repository.dart';
import '../data/shopping_repository.dart';
import '../models/plan_month.dart';
import '../models/shopping_item.dart';
import '../shopping_controller.dart';

/// What the details form opens with (passed as the route's `extra`).
class ShoppingItemFormArgs {
  const ShoppingItemFormArgs({
    this.initialName = '',
    this.item,
    this.list = ShoppingListType.quick,
    this.month,
  });

  /// Name typed in the quick-add field.
  final String initialName;

  /// Set when editing an existing item.
  final ShoppingItem? item;
  final ShoppingListType list;

  /// Monthly plan the new item belongs to.
  final PlanMonth? month;
}

/// UI-06A Quick item details (and UI-07A for the Monthly plan, which adds
/// the priority): Item name, Quantity, Unit, Notes, Cancel / Save.
///
/// Pops with a confirmation message for the list's success banner, or
/// null when cancelled.
class ShoppingItemFormScreen extends StatefulWidget {
  const ShoppingItemFormScreen({super.key, required this.args});

  final ShoppingItemFormArgs args;

  @override
  State<ShoppingItemFormScreen> createState() => _ShoppingItemFormScreenState();
}

class _ShoppingItemFormScreenState extends State<ShoppingItemFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final ShoppingItem? _item = widget.args.item;
  late final _name = TextEditingController(
    text: _item?.name ?? widget.args.initialName,
  );
  late final _quantity = TextEditingController(
    text: _item == null ? '' : QuantityStepper.format(_item.quantity),
  );
  late final _notes = TextEditingController(text: _item?.notes ?? '');
  late PantryUnit _unit = _item?.unit ?? PantryUnit.pieces;
  late ShoppingPriority _priority =
      _item?.priority ?? ShoppingPriority.essential;
  bool _saving = false;
  String? _error;

  ShoppingListType get _list => _item?.list ?? widget.args.list;
  bool get _monthly => _list == ShoppingListType.monthly;
  bool get _editing => _item != null;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _notes.dispose();
    super.dispose();
  }

  static String? _validateName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Item name is required';
    if (v.length > LocalShoppingRepository.maxNameLength) {
      return 'Use 150 characters or fewer';
    }
    return null;
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    final shopping = context.read<ShoppingController>();
    final draft = ShoppingItemDraft(
      name: _name.text,
      quantity: parseAmount(_quantity.text)!,
      unit: _unit,
      notes: _notes.text,
      list: _list,
      month: _item?.month ?? widget.args.month,
      priority: _monthly ? _priority : null,
    );
    setState(() => _saving = true);
    try {
      final saved = _editing
          ? await shopping.updateItem(_item!, draft)
          : await shopping.add(draft);
      if (!mounted) return;
      context.pop(
        _editing
            ? '${saved.name} updated'
            : '${saved.name} added to ${_list.label}',
      );
    } on ShoppingException catch (e) {
      if (mounted) setState(() => _error = e.error.message);
    } on Object {
      if (mounted) setState(() => _error = 'Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final shopping = context.read<ShoppingController>();
    final item = _item!;
    final ok = await showConfirmDialog(
      context,
      message: 'Remove ${item.name} from the list?',
      confirmLabel: 'Remove',
    );
    if (!ok || !mounted) return;
    try {
      await shopping.delete(item);
      if (mounted) context.pop('${item.name} removed from the list');
    } on ShoppingException catch (e) {
      if (mounted) setState(() => _error = e.error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: MiseSpacing.lg);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.screenHorizontal,
            MiseSpacing.lg,
            MiseSpacing.screenHorizontal,
            MiseSpacing.xxl,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BackLink(
                  label: _monthly
                      ? 'Back to Monthly Plan'
                      : 'Back to Shopping list',
                ),
                const SizedBox(height: MiseSpacing.sm),
                Semantics(
                  header: true,
                  child: Text(
                    _editing ? 'Edit Shopping Item' : 'Add Shopping Item',
                    style: MiseText.h1,
                  ),
                ),
                if (_monthly && (_item?.month ?? widget.args.month) != null)
                  Text(
                    (_item?.month ?? widget.args.month)!.label,
                    style: MiseText.bodySmall,
                  ),
                const SizedBox(height: MiseSpacing.lg),
                if (_error != null) ...[ErrorBanner(message: _error!), gap],
                MiseTextField(
                  label: 'Item name',
                  isRequired: true,
                  controller: _name,
                  hint: 'Enter item name',
                  textInputAction: TextInputAction.next,
                  validator: _validateName,
                ),
                gap,
                MiseTextField(
                  label: 'Quantity',
                  isRequired: true,
                  controller: _quantity,
                  hint: 'Enter quantity',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: PantryValidators.quantity,
                ),
                gap,
                _ChoiceRow<PantryUnit>(
                  label: 'Unit *',
                  values: PantryUnit.values,
                  selected: _unit,
                  labelOf: (u) => u.label,
                  onSelected: (u) => setState(() => _unit = u),
                ),
                if (_monthly) ...[
                  gap,
                  _ChoiceRow<ShoppingPriority>(
                    label: 'Priority *',
                    values: ShoppingPriority.values,
                    selected: _priority,
                    labelOf: (p) => p.label,
                    onSelected: (p) => setState(() => _priority = p),
                  ),
                ],
                gap,
                MiseTextField(
                  label: 'Notes (optional)',
                  controller: _notes,
                  hint: 'Add notes...',
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(
                      LocalShoppingRepository.maxNotesLength,
                    ),
                  ],
                  onSubmitted: (_) => _save(),
                ),
                const SizedBox(height: MiseSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: MiseButton(
                        label: 'Cancel',
                        variant: MiseButtonVariant.secondary,
                        onPressed: () => context.pop(),
                      ),
                    ),
                    const SizedBox(width: MiseSpacing.md),
                    Expanded(
                      child: MiseButton(
                        label: 'Save',
                        loading: _saving,
                        onPressed: _save,
                      ),
                    ),
                  ],
                ),
                if (_editing) ...[
                  const SizedBox(height: MiseSpacing.lg),
                  Center(
                    // Red text action: destructive, always confirmed.
                    child: TextButton(
                      onPressed: _saving ? null : _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: MiseColors.error,
                        minimumSize: const Size(0, kMiseMinTouchTarget),
                        textStyle: MiseText.bodySmall.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      child: const Text('Remove from list'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Label + row of equally sized chips (Unit, Priority), as in Add Food.
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final String label;
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: MiseText.bodySmall),
        const SizedBox(height: MiseSpacing.sm),
        Row(
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: MiseSpacing.sm),
              Expanded(
                child: MiseChip(
                  label: labelOf(values[i]),
                  expand: true,
                  selected: values[i] == selected,
                  onTap: () => onSelected(values[i]),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
