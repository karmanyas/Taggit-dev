import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/theme/app_tokens.dart';

/// TAGGIT light theme. The product design is light-only.
abstract final class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: TaggitColors.red,
      primary: TaggitColors.ink,
      onPrimary: Colors.white,
      secondary: TaggitColors.red,
      onSecondary: Colors.white,
      error: TaggitColors.red,
      surface: TaggitColors.surface,
      onSurface: TaggitColors.ink,
    );
    final base = ThemeData(colorScheme: scheme);

    return base.copyWith(
      scaffoldBackgroundColor: TaggitColors.surface,
      textTheme: base.textTheme
          .apply(bodyColor: TaggitColors.ink, displayColor: TaggitColors.ink)
          .copyWith(
            headlineLarge: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: TaggitColors.ink,
            ),
            headlineMedium: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: TaggitColors.ink,
            ),
            titleLarge: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: TaggitColors.ink,
            ),
          ),
      appBarTheme: const AppBarThemeData(
        backgroundColor: TaggitColors.surface,
        foregroundColor: TaggitColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: TaggitColors.surface,
        hintStyle: const TextStyle(
          color: TaggitColors.textSecondary,
          fontSize: 18,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.lg + 2,
        ),
        border: _outline(TaggitColors.border),
        enabledBorder: _outline(TaggitColors.border),
        focusedBorder: _outline(TaggitColors.ink, width: 1.4),
        errorBorder: _outline(TaggitColors.red),
        focusedErrorBorder: _outline(TaggitColors.red, width: 1.4),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: TaggitColors.ink,
          foregroundColor: Colors.white,
          disabledBackgroundColor: TaggitColors.disabledFill,
          disabledForegroundColor: TaggitColors.disabledText,
          minimumSize: const Size.fromHeight(58),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: TaggitColors.red,
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: TaggitColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: const BorderSide(color: TaggitColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: TaggitColors.border,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      // Plain white surfaces: Material 3 would otherwise tint dialogs and
      // sheets pink from the red brand seed.
      dialogTheme: DialogThemeData(
        backgroundColor: TaggitColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: TaggitColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: TaggitColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    );
  }

  static OutlineInputBorder _outline(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg + 2),
        borderSide: BorderSide(color: color, width: width),
      );
}
