import 'package:flutter/material.dart';

import '../design_system/tokens/ds_colors.dart';

/// Legacy color surface kept for backwards compatibility with the existing
/// ~160+ screens that import `AppColors.*`. New code should use
/// [DsColors] from `lib/design_system/tokens/` directly.
///
/// Existing field names are preserved 1-to-1 so no screen needs to change
/// to pick up the new "Modern Atelier" palette.
class AppColors {
  AppColors._();

  // Brand
  static const Color primary     = DsColors.gold500;
  static const Color primaryDark = DsColors.gold700;

  // Page chrome
  static const Color background = DsColors.surface1;
  static const Color scaffold   = DsColors.surface0;

  // Text
  static const Color textPrimary   = DsColors.ink700;
  static const Color textSecondary = DsColors.ink500;

  // Lines
  static const Color border = DsColors.ink100;

  // Semantic
  static const Color success = DsColors.success;
  static const Color error   = DsColors.danger;
  static const Color warning = DsColors.warning;
}
