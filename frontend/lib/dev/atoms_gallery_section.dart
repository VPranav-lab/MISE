import 'package:material_ui/material_ui.dart';

import '../core/theme/mise_spacing.dart';
import '../core/theme/mise_text.dart';
import '../widgets/atoms/image_placeholder.dart';
import '../widgets/atoms/mise_button.dart';
import '../widgets/atoms/mise_chip.dart';
import '../widgets/atoms/mise_progress_bar.dart';
import '../widgets/atoms/mise_text_field.dart';
import '../widgets/atoms/quantity_stepper.dart';
import '../widgets/atoms/status_badge.dart';

/// Interactive atoms, laid out like the D2 "2 - Atoms.svg" sheet.
class AtomsGallerySection extends StatefulWidget {
  const AtomsGallerySection({super.key});

  @override
  State<AtomsGallerySection> createState() => _AtomsGallerySectionState();
}

class _AtomsGallerySectionState extends State<AtomsGallerySection> {
  String _unit = 'Pieces';
  double _quantity = 2;
  bool _vegetarian = false;
  bool _sms = true;
  double _progress = 0.2;
  final _filled = TextEditingController(text: 'Milk');

  @override
  void dispose() {
    _filled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: MiseSpacing.md);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('ATOMS', style: MiseText.section),
        gap,
        MiseButton(label: 'Add Food', onPressed: () {}),
        gap,
        const MiseButton(label: 'Add Food', onPressed: null),
        gap,
        MiseButton(
          label: 'Cancel',
          variant: MiseButtonVariant.secondary,
          onPressed: () {},
        ),
        gap,
        MiseButton(
          label: 'Delete',
          variant: MiseButtonVariant.danger,
          onPressed: () {},
        ),
        gap,
        Row(
          children: [
            MiseButton(
              label: "I'll buy this",
              size: MiseButtonSize.small,
              variant: MiseButtonVariant.secondary,
              expand: false,
              onPressed: () {},
            ),
            const SizedBox(width: MiseSpacing.sm),
            MiseButton(
              label: 'Mark bought',
              size: MiseButtonSize.small,
              expand: false,
              onPressed: () {},
            ),
            const SizedBox(width: MiseSpacing.sm),
            MiseButton(
              label: 'Saving',
              size: MiseButtonSize.small,
              expand: false,
              loading: true,
              onPressed: () {},
            ),
          ],
        ),
        const SizedBox(height: MiseSpacing.xl),
        const MiseTextField(
          label: 'Food name',
          isRequired: true,
          hint: 'e.g. Milk',
        ),
        gap,
        MiseTextField(label: 'Filled', controller: _filled),
        gap,
        const MiseTextField(
          label: 'With error',
          hint: 'Enter food name',
          errorText: 'Food name is required',
        ),
        gap,
        const MiseTextField(
          label: 'Disabled',
          hint: 'Enter food name',
          enabled: false,
        ),
        gap,
        const MiseTextField(
          label: 'Password',
          obscure: true,
          hint: 'At least 12 characters',
        ),
        const SizedBox(height: MiseSpacing.xl),
        Row(
          children: [
            for (final unit in const ['Pieces', 'Kg', 'Liters', 'Packs']) ...[
              Expanded(
                child: MiseChip(
                  label: unit,
                  expand: true,
                  selected: unit == _unit,
                  onTap: () => setState(() => _unit = unit),
                ),
              ),
              if (unit != 'Packs') const SizedBox(width: MiseSpacing.sm),
            ],
          ],
        ),
        gap,
        Row(
          children: [
            MiseChip(
              label: 'Vegetarian',
              selected: _vegetarian,
              onTap: () => setState(() => _vegetarian = !_vegetarian),
            ),
            const Spacer(),
            Switch(value: _sms, onChanged: (v) => setState(() => _sms = v)),
          ],
        ),
        const SizedBox(height: MiseSpacing.xl),
        const Wrap(
          spacing: MiseSpacing.sm,
          runSpacing: MiseSpacing.sm,
          children: [
            StatusBadge.available(),
            StatusBadge.expiringSoon(),
            StatusBadge.lowStock(),
            StatusBadge.inPantry(),
            StatusBadge.missing(),
          ],
        ),
        const SizedBox(height: MiseSpacing.xl),
        Row(
          children: [
            const ImagePlaceholder(),
            const Spacer(),
            QuantityStepper(
              value: _quantity,
              onChanged: (v) => setState(() => _quantity = v),
            ),
          ],
        ),
        const SizedBox(height: MiseSpacing.xl),
        GestureDetector(
          onTap: () => setState(
            () => _progress = _progress >= 1 ? 0.2 : _progress + 0.2,
          ),
          child: MiseProgressBar(value: _progress, semanticLabel: 'Progress'),
        ),
        const SizedBox(height: MiseSpacing.xxl),
      ],
    );
  }
}
