import 'package:material_ui/material_ui.dart';

import 'mise_colors.dart';

/// MISE text styles (font: Inter, bundled in assets/fonts/inter).
///
/// Sizes are measured on the D2 screens (402 × 874 frames), which are the
/// visual authority. The typography sheet in "our assets" uses bigger sample
/// sizes, so it was only used for the hierarchy and weights.
abstract final class MiseText {
  static const fontFamily = 'Inter';

  /// Screen titles: "My Pantry", "Recipes", "Shopping List", "Home".
  static const h1 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.25,
    color: MiseColors.textPrimary,
  );

  /// Secondary page titles: "Household Management", "Add Shopping Item".
  static const h2 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: MiseColors.textPrimary,
  );

  /// Card titles: "Eggs", "Spinach & Egg Omelette".
  static const h3 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: MiseColors.textPrimary,
  );

  /// Readable body text and input values.
  static const body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: MiseColors.textPrimary,
  );

  /// Field labels, badges, secondary lines.
  static const bodySmall = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: MiseColors.textPrimary,
  );

  /// Metadata and helper text: "Fridge · Min 3", "Expires in 5 days".
  static const caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: MiseColors.textMuted,
  );

  /// Uppercase section captions: "PANTRY ITEMS", "TO BUY".
  /// The text itself must be written in uppercase by the widget using it.
  static const section = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: MiseColors.textPrimary,
  );

  /// Text inside buttons and chips.
  static const button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 1.25,
  );
}
