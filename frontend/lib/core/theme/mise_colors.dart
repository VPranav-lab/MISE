import 'package:material_ui/material_ui.dart';

/// MISE colour tokens.
///
/// Values come from the D3 handover (pages 2–3) and, for pressed/disabled
/// states the handover does not list, from the D2 "2 - Atoms.svg" sheet.
/// Widgets must use these names, never raw hex values.
abstract final class MiseColors {
  // Brand
  static const primary = Color(0xFF24583A); // main CTAs, selected nav, progress
  static const primaryPressed = Color(0xFF194329);
  // Sage: secondary actions, chips, icon surfaces.
  static const secondary = Color(0xFFDCE8D9);
  static const secondaryPressed = Color(0xFFC3D5C3);

  // Surfaces
  static const background = Color(0xFFEEF2EC); // full screen + root navigation
  static const surface = Color(0xFFF7F5EF); // cards, dialogs, forms

  // Text
  static const textPrimary = Color(0xFF292D29);
  static const textMuted = Color(0xFF626862);
  static const onPrimary = Color(0xFFFFFFFF);

  // Borders and controls
  static const border = Color(0xFFD1D5D1); // light border token
  // Stroke actually used in the exported screens.
  static const controlStroke = Color(0xFFC7C7CC);
  static const placeholder = Color(0xFF8E8E93);

  // Disabled
  static const disabled = Color(0xFFD1D5D1);
  static const disabledText = Color(0xFF929792);
  static const disabledField = Color(0xFFEBECE9);

  // Status (always shown with a text label, never colour alone)
  static const lowStockBg = Color(0xFFFBE7E5);
  static const lowStockText = Color(0xFFB5473C);
  static const expiringBg = Color(0xFFFFF0CC);
  static const expiringText = Color(0xFF805B10);

  // Errors and destructive actions
  static const error = Color(0xFFB5473C);
  static const errorPressed = Color(0xFF93372E); // not in D2: darkened error
}
