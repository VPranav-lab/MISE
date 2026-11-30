import 'package:material_ui/material_ui.dart';

/// The MISE icon set (D2 Atoms sheet), mapped to the closest Material icons.
/// Screens use these names so the icon set can be swapped in one place.
abstract final class MiseIcons {
  static const add = Icons.add;
  static const remove = Icons.remove;
  static const back = Icons.arrow_back;
  static const forward = Icons.arrow_forward;
  static const search = Icons.search;
  static const filter = Icons.tune;
  static const barcode = Icons.qr_code_scanner;
  static const bell = Icons.notifications_none;
  static const mic = Icons.mic_none;
  static const play = Icons.play_arrow_outlined;
  static const pause = Icons.pause;
  static const check = Icons.check;
  static const close = Icons.close;
  static const image = Icons.image_outlined;
  static const visibility = Icons.visibility_outlined;
  static const visibilityOff = Icons.visibility_off_outlined;
  static const person = Icons.person_outline;
  static const settings = Icons.settings_outlined;

  // Bottom navigation (Pantry, Recipes, List, Home)
  static const navPantry = Icons.kitchen_outlined;
  static const navRecipes = Icons.menu_book_outlined;
  static const navList = Icons.checklist_outlined;
  static const navHome = Icons.person_outline;
}
