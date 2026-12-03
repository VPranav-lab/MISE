import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/mise_icons.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/atoms/quantity_stepper.dart';
import '../../../widgets/molecules/back_link.dart';
import '../../../widgets/molecules/choice_chip_row.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../pantry/models/pantry_item.dart';
import '../../pantry/pantry_controller.dart';
import '../../pantry/pantry_validators.dart';
import '../data/shopping_repository.dart';
import '../models/shopping_item.dart';
import '../shopping_controller.dart';

/// "Add details & save to Pantry" for a purchased item (handover p. 12):
/// confirms the real quantity, unit, storage and expiry, then saves to the
/// Pantry and completes the shopping task (RESTOCKED, off the list).
///
/// Cancel changes nothing: the item stays PURCHASED — ADD TO PANTRY.
/// Pops with a confirmation message for the list's banner.
class RestockFormScreen extends StatefulWidget {
  const RestockFormScreen({super.key, required this.item});

  final ShoppingItem item;

  @override
  State<RestockFormScreen> createState() => _RestockFormScreenState();
}

class _RestockFormScreenState extends State<RestockFormScreen> {
  static final _dateFormat = DateFormat('dd/MM/yyyy');

  final _formKey = GlobalKey<FormState>();
  // Prefilled from the list item; the user corrects what was really bought.
  late final _name = TextEditingController(text: widget.item.name);
  late final _quantity = TextEditingController(
    text: QuantityStepper.format(widget.item.quantity),
  );
  final _expiryText = TextEditingController();
  late PantryUnit _unit = widget.item.unit;
  StorageLocation _storage = StorageLocation.fridge;
  DateTime? _expiry;
  bool _saving = false;
  String? _error;

  /// Pantry line already saved by an earlier attempt whose second step
  /// (marking the item restocked) failed. A retry reuses it instead of
  /// adding the food to the Pantry a second time.
  String? _savedPantryItemId;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _expiryText.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      helpText: 'Date printed on the package',
      initialDate: _expiry ?? today,
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 5),
    );
    if (picked == null) return;
    setState(() {
      _expiry = picked;
      _expiryText.text = _dateFormat.format(picked);
    });
  }

  void _clearExpiry() => setState(() {
    _expiry = null;
    _expiryText.clear();
  });

  Future<void> _save() async {
    setState(() => _error = null);
    if (_savedPantryItemId == null && !_formKey.currentState!.validate()) {
      return;
    }
    final pantry = context.read<PantryController>();
    final shopping = context.read<ShoppingController>();
    setState(() => _saving = true);
    try {
      // Step 1, once: add the food to the Pantry (merged into the same
      // product line when it already exists).
      var message = '${widget.item.name} saved to Pantry';
      if (_savedPantryItemId == null) {
        final result = await pantry.add(
          PantryItemDraft(
            name: _name.text,
            quantity: parseAmount(_quantity.text)!,
            unit: _unit,
            storage: _storage,
            expiryDate: _expiry,
          ),
        );
        _savedPantryItemId = result.item.id;
        message = result.merged
            ? '${result.item.name} quantity updated in Pantry'
            : '${result.item.name} added to Pantry!';
      }
      // Step 2: complete the shopping task (safe to repeat).
      await shopping.markRestocked(widget.item, _savedPantryItemId!);
      if (mounted) context.pop(message);
    } on ShoppingException catch (e) {
      if (mounted) setState(() => _error = _afterPantry(e.error.message));
    } on Object {
      if (mounted) {
        setState(() => _error = _afterPantry('Could not save. Try again.'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Tells the user the food is already in the Pantry when only the second
  /// step failed, so they know Save will not add it twice.
  String _afterPantry(String message) => _savedPantryItemId == null
      ? message
      : 'Saved to Pantry, but the list was not updated. '
            'Tap Save to finish (nothing is added twice).';

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: MiseSpacing.lg);
    final item = widget.item;
    // Once in the Pantry, the details can no longer change.
    final locked = _savedPantryItemId != null;
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              MiseSpacing.screenHorizontal,
              MiseSpacing.lg,
              MiseSpacing.screenHorizontal,
              MiseSpacing.xxl,
            ),
            children: [
              BackLink(
                label: item.list == ShoppingListType.monthly
                    ? 'Back to Monthly Plan'
                    : 'Back to Shopping List',
              ),
              const SizedBox(height: MiseSpacing.sm),
              Semantics(
                header: true,
                child: const Text('Save to Pantry', style: MiseText.h1),
              ),
              const SizedBox(height: MiseSpacing.xs),
              const Text(
                'Check what you bought before it goes into the Pantry.',
                style: MiseText.bodySmall,
              ),
              const SizedBox(height: MiseSpacing.lg),
              if (_error != null) ...[ErrorBanner(message: _error!), gap],
              MiseTextField(
                label: 'Food name',
                isRequired: true,
                controller: _name,
                readOnly: locked,
                textInputAction: TextInputAction.next,
                validator: PantryValidators.name,
              ),
              gap,
              MiseTextField(
                label: 'Quantity bought',
                isRequired: true,
                controller: _quantity,
                readOnly: locked,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: PantryValidators.quantity,
              ),
              gap,
              ChoiceChipRow<PantryUnit>(
                label: 'Unit *',
                values: PantryUnit.values,
                selected: _unit,
                labelOf: (u) => u.label,
                onSelected: locked ? null : (u) => setState(() => _unit = u),
              ),
              gap,
              ChoiceChipRow<StorageLocation>(
                label: 'Storage *',
                values: StorageLocation.values,
                selected: _storage,
                labelOf: (s) => s.label,
                onSelected: locked ? null : (s) => setState(() => _storage = s),
              ),
              gap,
              MiseTextField(
                label: 'Expiry date',
                helper: 'Read the date printed on the package',
                controller: _expiryText,
                hint: 'DD/MM/YYYY',
                readOnly: true,
                onTap: locked ? null : _pickExpiry,
                suffixIcon: _expiry == null || locked
                    ? const Icon(Icons.calendar_today_outlined)
                    : IconButton(
                        tooltip: 'Clear expiry date',
                        icon: const Icon(MiseIcons.close),
                        onPressed: _clearExpiry,
                      ),
              ),
              const SizedBox(height: MiseSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: MiseButton(
                      label: 'Cancel',
                      variant: MiseButtonVariant.secondary,
                      onPressed: _saving ? null : () => context.pop(),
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
            ],
          ),
        ),
      ),
    );
  }
}
