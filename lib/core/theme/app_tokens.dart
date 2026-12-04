import 'package:material_ui/material_ui.dart';

/// TAGGIT brand palette, sampled from the product design.
/// Widgets reference these tokens, never raw hex values.
abstract final class TaggitColors {
  /// Brand red: logo accent, "CONNECT.", links, Add TAGGIT buttons.
  static const red = Color(0xFFE5252A);

  /// Tinted circle behind permission icons.
  static const redSoft = Color(0xFFFCEBEC);

  /// Primary text and black call-to-action buttons.
  static const ink = Color(0xFF121212);
  static const textSecondary = Color(0xFF66666B);
  static const textTertiary = Color(0xFF8C8C92);

  static const surface = Color(0xFFFFFFFF);

  /// Background of the authenticated area (My TAGGITs).
  static const background = Color(0xFFF5F6FA);

  /// Background behind the login hero.
  static const backgroundAuth = Color(0xFFF2F2F2);
  static const border = Color(0xFFE4E4E8);

  static const disabledFill = Color(0xFFDDDADF);
  static const disabledText = Color(0xFF9E9AA1);

  static const nearby = Color(0xFF15A043);
  static const notDetected = Color(0xFF6B7280);

  /// Device tile and location accents.
  static const blue = Color(0xFF1E7BD6);
  static const blueSoft = Color(0xFFE8EFF8);
}

/// Kept for code that only needs a seed colour.
abstract final class AppColors {
  static const brandSeed = TaggitColors.red;
}

/// 4-pt spacing scale.
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Default horizontal padding for full-width page content.
  static const EdgeInsets pagePadding = EdgeInsets.symmetric(horizontal: xl);
}

abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 18;
  static const double xl = 24;
  static const double xxl = 32;
  static const double pill = 999;
}

/// Width breakpoints for adaptive layouts (phones vs tablets).
abstract final class AppBreakpoints {
  static const double compact = 600;
  static const double medium = 840;

  /// Max width of form-like content on tablets.
  static const double contentMaxWidth = 560;
}

/// Optional brand image assets. Set a path once the official file is added
/// under `assets/` (and listed in pubspec.yaml); until then the app draws
/// faithful code-based stand-ins.
abstract final class BrandAssets {
  /// Official TAGGIT wordmark (transparent PNG), e.g. 'assets/brand/taggit_logo.png'.
  static const String? logo = null;

  /// Login hero photo, e.g. 'assets/images/login_hero.jpg'.
  static const String? loginHero = null;
}
