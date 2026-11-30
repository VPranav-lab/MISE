import 'package:material_ui/material_ui.dart';

import 'mise_colors.dart';
import 'mise_spacing.dart';
import 'mise_text.dart';

/// Builds the app-wide [ThemeData].
///
/// MISE widgets (atoms/molecules) style themselves from the tokens directly.
/// This theme makes the *stock* Flutter widgets we still use (text fields,
/// switches, dialogs, snack bars, date picker...) match the same tokens.
abstract final class MiseTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: MiseColors.primary,
      onPrimary: MiseColors.onPrimary,
      secondary: MiseColors.secondary,
      onSecondary: MiseColors.primary,
      surface: MiseColors.surface,
      onSurface: MiseColors.textPrimary,
      onSurfaceVariant: MiseColors.textMuted,
      outline: MiseColors.controlStroke,
      outlineVariant: MiseColors.border,
      error: MiseColors.error,
      onError: MiseColors.onPrimary,
    );

    const fieldBorder = OutlineInputBorder(
      borderRadius: MiseRadius.smAll,
      borderSide: BorderSide(color: MiseColors.placeholder),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: MiseText.fontFamily,
      scaffoldBackgroundColor: MiseColors.background,
      textTheme: const TextTheme(
        headlineSmall: MiseText.h1,
        titleLarge: MiseText.h2,
        titleMedium: MiseText.h3,
        bodyLarge: MiseText.body,
        bodyMedium: MiseText.bodySmall,
        bodySmall: MiseText.caption,
        labelLarge: MiseText.button,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MiseColors.surface,
        hintStyle: MiseText.body.copyWith(color: MiseColors.placeholder),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: MiseSpacing.xl - 2,
          vertical: MiseSpacing.md,
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: MiseColors.primary, width: 2),
        ),
        errorBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: MiseColors.error, width: 2),
        ),
        focusedErrorBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: MiseColors.error, width: 2),
        ),
        disabledBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: MiseColors.border),
        ),
        errorStyle: MiseText.caption.copyWith(color: MiseColors.error),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(MiseColors.onPrimary),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? MiseColors.primary
              : MiseColors.disabled,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: MiseColors.surface,
        shape: RoundedRectangleBorder(borderRadius: MiseRadius.lgAll),
        titleTextStyle: MiseText.h2,
        contentTextStyle: MiseText.bodySmall,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: MiseColors.primary,
        contentTextStyle: MiseText.bodySmall.copyWith(
          color: MiseColors.onPrimary,
        ),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: MiseRadius.mdAll),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: MiseColors.primary,
        linearTrackColor: MiseColors.secondary,
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: MiseColors.surface,
        headerBackgroundColor: MiseColors.primary,
        headerForegroundColor: MiseColors.onPrimary,
      ),
      dividerTheme: const DividerThemeData(color: MiseColors.border),
    );
  }
}
