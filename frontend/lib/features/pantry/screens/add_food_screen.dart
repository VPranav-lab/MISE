import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_icons.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_chip.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/molecules/back_link.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../../widgets/molecules/section_header.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../data/product_lookup.dart';
import '../models/pantry_item.dart';
import '../widgets/barcode_result_dialog.dart';
import 'barcode_scanner_page.dart';
import '../pantry_controller.dart';
import '../pantry_validators.dart';

/// UI-02 Add Food. Pops with a confirmation message when the item is
/// saved, so the Pantry list can show it.
class AddFoodScreen extends StatefulWidget {
  const AddFoodScreen({super.key});

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  static final _dateFormat = DateFormat('dd/MM/yyyy');

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _quantity = TextEditingController();
  final _minStock = TextEditingController();
  final _expiryText = TextEditingController();

  PantryUnit _unit = PantryUnit.pieces;
  StorageLocation _storage = StorageLocation.fridge;
  DateTime? _expiry;
  String? _barcode;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _minStock.dispose();
    _expiryText.dispose();
    super.dispose();
  }

  /// Scan → look up → "Product found!" → prefill, until the user uses a
  /// product, chooses manual entry, or closes the scanner.
  Future<void> _scan() async {
    final lookup = context.read<ProductLookup>();
    final navigator = Navigator.of(context);
    while (mounted) {
      final code = await navigator.push<String>(
        MaterialPageRoute(builder: (_) => const BarcodeScannerPage()),
      );
      if (code == null || !mounted) return;

      final product = await lookup.find(code);
      if (!mounted) return;
      final action = product == null
          ? await showProductNotFoundDialog(context)
          : await showProductFoundDialog(context, product);

      switch (action) {
        case BarcodeResultAction.scanAgain:
          continue;
        case BarcodeResultAction.useProduct:
          _applyProduct(product!);
          return;
        case BarcodeResultAction.enterManually:
          setState(() => _barcode = code);
          return;
        case null:
          return;
      }
    }
  }

  /// Prefills the editable fields. Quantity starts at one package and the
  /// expiry stays empty: it must be read on this package.
  void _applyProduct(ProductInfo product) {
    setState(() {
      _barcode = product.barcode;
      _name.text = product.name;
      _quantity.text = '1';
      _unit = product.unit;
      _storage = product.storage;
    });
  }

  Future<void> _pickExpiry() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      helpText: 'Date printed on the package',
      initialDate: _expiry ?? today,
      // Already-passed dates are allowed: the item can still be recorded.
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
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final draft = PantryItemDraft(
        name: _name.text,
        quantity: parseAmount(_quantity.text)!,
        unit: _unit,
        storage: _storage,
        expiryDate: _expiry,
        minStock: parseAmount(_minStock.text),
        barcode: _barcode,
      );
      final result = await context.read<PantryController>().add(draft);
      if (!mounted) return;
      Navigator.of(context).pop(
        result.merged
            ? '${result.item.name} quantity updated in Pantry'
            : '${result.item.name} added to Pantry!',
      );
    } on Object {
      if (mounted) setState(() => _error = 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: MiseSpacing.lg);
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
              const BackLink(label: 'Back to Pantry list'),
              const SizedBox(height: MiseSpacing.sm),
              Semantics(
                header: true,
                child: const Text('Add Food', style: MiseText.h1),
              ),
              const SizedBox(height: MiseSpacing.lg),
              _ScanCard(onTap: _scan),
              const SizedBox(height: MiseSpacing.sm),
              const SectionHeader('Item details'),
              if (_error != null) ...[ErrorBanner(message: _error!), gap],
              MiseTextField(
                label: 'Food name',
                isRequired: true,
                controller: _name,
                hint: 'e.g. Milk',
                textInputAction: TextInputAction.next,
                validator: PantryValidators.name,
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
                textInputAction: TextInputAction.done,
                validator: PantryValidators.quantity,
              ),
              gap,
              _OptionRow<PantryUnit>(
                label: 'Unit *',
                values: PantryUnit.values,
                selected: _unit,
                labelOf: (u) => u.label,
                onSelected: (u) => setState(() => _unit = u),
              ),
              gap,
              _OptionRow<StorageLocation>(
                label: 'Storage *',
                values: StorageLocation.values,
                selected: _storage,
                labelOf: (s) => s.label,
                onSelected: (s) => setState(() => _storage = s),
              ),
              gap,
              MiseTextField(
                label: 'Expiry date',
                helper: 'Read the date printed on the package',
                controller: _expiryText,
                hint: 'DD/MM/YYYY',
                readOnly: true,
                onTap: _pickExpiry,
                suffixIcon: _expiry == null
                    ? const Icon(Icons.calendar_today_outlined)
                    : IconButton(
                        tooltip: 'Clear expiry date',
                        icon: const Icon(MiseIcons.close),
                        onPressed: _clearExpiry,
                      ),
              ),
              gap,
              MiseTextField(
                label: 'Minimum stock (optional)',
                helper: 'Shows "Low stock" below this amount',
                controller: _minStock,
                hint: 'e.g. 2',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: PantryValidators.minStock,
              ),
              const SizedBox(height: MiseSpacing.xl),
              MiseButton(
                label: 'Add to Pantry',
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label + row of equally sized chips (Unit, Storage).
class _OptionRow<T> extends StatelessWidget {
  const _OptionRow({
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

/// "Scan product barcode – Product lookup shortcut" card (UI-02).
class _ScanCard extends StatelessWidget {
  const _ScanCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: MiseCard(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: MiseColors.secondary,
                borderRadius: MiseRadius.mdAll,
              ),
              child: const Icon(MiseIcons.barcode, color: MiseColors.primary),
            ),
            const SizedBox(width: MiseSpacing.md),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Scan product barcode', style: MiseText.h3),
                  Text('Product lookup shortcut', style: MiseText.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
