import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';

/// MISE identity block: sage icon surface and the app name.
class MiseLogo extends StatelessWidget {
  const MiseLogo({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'MISE',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              color: MiseColors.secondary,
              borderRadius: MiseRadius.xlAll,
            ),
            child: Icon(
              Icons.kitchen_outlined,
              size: size * 0.5,
              color: MiseColors.primary,
            ),
          ),
          const SizedBox(height: MiseSpacing.lg),
          Text(
            'MISE',
            style: MiseText.h1.copyWith(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: 4,
              color: MiseColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
