import 'package:material_ui/material_ui.dart';

import '../core/theme/mise_colors.dart';
import '../core/theme/mise_spacing.dart';
import '../core/theme/mise_text.dart';
import 'atoms_gallery_section.dart';
import 'molecules_gallery_section.dart';

/// Development-only page that shows every design token, to compare the
/// Flutter rendering with the D2 asset sheets. Atoms and molecules will be
/// added here as they are built. Not reachable in the release app.
class ThemeGalleryPage extends StatelessWidget {
  const ThemeGalleryPage({super.key});

  static const _swatches = <(String, Color)>[
    ('primary', MiseColors.primary),
    ('primaryPressed', MiseColors.primaryPressed),
    ('secondary', MiseColors.secondary),
    ('secondaryPressed', MiseColors.secondaryPressed),
    ('background', MiseColors.background),
    ('surface', MiseColors.surface),
    ('textPrimary', MiseColors.textPrimary),
    ('textMuted', MiseColors.textMuted),
    ('border', MiseColors.border),
    ('controlStroke', MiseColors.controlStroke),
    ('placeholder', MiseColors.placeholder),
    ('disabled', MiseColors.disabled),
    ('disabledText', MiseColors.disabledText),
    ('disabledField', MiseColors.disabledField),
    ('lowStockBg', MiseColors.lowStockBg),
    ('lowStockText', MiseColors.lowStockText),
    ('expiringBg', MiseColors.expiringBg),
    ('expiringText', MiseColors.expiringText),
  ];

  static const _textStyles = <(String, TextStyle, String)>[
    ('h1 · 22/600', MiseText.h1, 'My Pantry'),
    ('h2 · 18/600', MiseText.h2, 'Household Management'),
    ('h3 · 16/600', MiseText.h3, 'Spinach & Egg Omelette'),
    ('body · 16/400', MiseText.body, 'You have 12 items in your pantry.'),
    ('bodySmall · 14/400', MiseText.bodySmall, 'Uses 2 pantry items'),
    (
      'caption · 12/400',
      MiseText.caption,
      'Fridge · Min 3 · Expires in 5 days',
    ),
    ('section · 16/500', MiseText.section, 'PANTRY ITEMS'),
    ('button · 16/500', MiseText.button, 'Add To Pantry'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: MiseSpacing.screenHorizontal,
            vertical: MiseSpacing.xl,
          ),
          children: [
            const Text('Design tokens', style: MiseText.h1),
            const SizedBox(height: MiseSpacing.xl),
            const MoleculesGallerySection(),
            const AtomsGallerySection(),
            const Text('COLOURS', style: MiseText.section),
            const SizedBox(height: MiseSpacing.md),
            Wrap(
              spacing: MiseSpacing.md,
              runSpacing: MiseSpacing.md,
              children: [
                for (final (name, color) in _swatches)
                  _Swatch(name: name, color: color),
              ],
            ),
            const SizedBox(height: MiseSpacing.xl),
            const Text('TYPOGRAPHY', style: MiseText.section),
            const SizedBox(height: MiseSpacing.md),
            for (final (label, style, sample) in _textStyles) ...[
              Text(label, style: MiseText.caption),
              Text(sample, style: style),
              const SizedBox(height: MiseSpacing.md),
            ],
            const SizedBox(height: MiseSpacing.md),
            const Text('RADII', style: MiseText.section),
            const SizedBox(height: MiseSpacing.md),
            const Wrap(
              spacing: MiseSpacing.md,
              children: [
                _RadiusSample(radius: MiseRadius.sm),
                _RadiusSample(radius: MiseRadius.md),
                _RadiusSample(radius: MiseRadius.lg),
                _RadiusSample(radius: MiseRadius.xl),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hex = color.toARGB32().toRadixString(16).substring(2).toUpperCase();
    return SizedBox(
      width: 100,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: MiseRadius.smAll,
              border: Border.all(color: MiseColors.border),
            ),
          ),
          const SizedBox(height: MiseSpacing.xs),
          Text(name, style: MiseText.caption, overflow: TextOverflow.ellipsis),
          Text('#$hex', style: MiseText.caption),
        ],
      ),
    );
  }
}

class _RadiusSample extends StatelessWidget {
  const _RadiusSample({required this.radius});

  final double radius;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: MiseColors.secondary,
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
        const SizedBox(height: MiseSpacing.xs),
        Text('${radius.toInt()} px', style: MiseText.caption),
      ],
    );
  }
}
