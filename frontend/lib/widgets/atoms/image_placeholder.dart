import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_icons.dart';
import '../../core/theme/mise_spacing.dart';

/// Sage square with an image icon, used where a food or recipe photo will
/// go (dummy images are allowed by the D3 brief).
class ImagePlaceholder extends StatelessWidget {
  const ImagePlaceholder({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: MiseColors.secondary,
          borderRadius: MiseRadius.mdAll,
        ),
        child: Icon(
          MiseIcons.image,
          size: size * 0.45,
          color: MiseColors.primary,
        ),
      ),
    );
  }
}
