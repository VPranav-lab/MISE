import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/theme/mise_colors.dart';
import 'package:mise/core/theme/mise_text.dart';
import 'package:mise/core/theme/mise_theme.dart';

void main() {
  group('MiseTheme.light', () {
    final theme = MiseTheme.light();

    test('uses the handover brand colours', () {
      expect(theme.colorScheme.primary, const Color(0xFF24583A));
      expect(theme.colorScheme.secondary, const Color(0xFFDCE8D9));
      expect(theme.scaffoldBackgroundColor, const Color(0xFFEEF2EC));
      expect(theme.colorScheme.surface, const Color(0xFFF7F5EF));
    });

    test('maps Material text roles to MISE styles', () {
      expect(theme.textTheme.headlineSmall?.fontSize, MiseText.h1.fontSize);
      expect(theme.textTheme.bodyLarge?.fontSize, MiseText.body.fontSize);
      expect(theme.textTheme.bodySmall?.color, MiseColors.textMuted);
    });

    test('focused text fields use the primary green border', () {
      final focused = theme.inputDecorationTheme.focusedBorder;
      expect(focused?.borderSide.color, MiseColors.primary);
    });
  });
}
