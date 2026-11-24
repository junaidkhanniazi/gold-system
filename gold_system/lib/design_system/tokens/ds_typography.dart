import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'ds_colors.dart';

/// "Modern Atelier" typography tokens.
///
/// • Inter — UI sans-serif. Sharp at small sizes, excellent for data tables
///   and forms.
/// • Cormorant Garamond — used only for the brand wordmark / hero display
///   moments. Gives a quiet luxury serif accent without sacrificing the
///   readability of the rest of the UI.
/// • JetBrains Mono — for numeric-monospace cases (barcodes, invoice IDs,
///   weights aligned in tables).
///
/// Urdu / Arabic text falls back to the system's regional sans by design —
/// Inter does not ship Arabic glyphs, and forcing a Naskh font on every
/// label would break visual consistency for the 95% English UI. Pages that
/// need bilingual blocks should opt-in by calling [DsType.urdu] explicitly.
class DsType {
  DsType._();

  // ── Wordmark / brand display (serif) ────────────────────────────────
  static TextStyle wordmark({
    double size = 24,
    Color color = DsColors.gold500,
    FontWeight weight = FontWeight.w600,
  }) =>
      GoogleFonts.cormorantGaramond(
        fontSize: size,
        height: 1.1,
        color: color,
        fontWeight: weight,
        letterSpacing: 0.2,
      );

  // ── UI sans (Inter) base ────────────────────────────────────────────
  static TextStyle _sans({
    required double size,
    required double height,
    required FontWeight weight,
    Color? color,
    double? tracking,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        height: height / size, // height token is in px; convert to ratio
        fontWeight: weight,
        color: color ?? DsColors.textPrimary,
        letterSpacing: tracking,
      );

  // Display / hero
  static TextStyle display({Color? color}) =>
      _sans(size: 32, height: 40, weight: FontWeight.w600, color: color);

  // Page titles
  static TextStyle h1({Color? color}) =>
      _sans(size: 24, height: 32, weight: FontWeight.w600, color: color);

  static TextStyle h2({Color? color}) =>
      _sans(size: 20, height: 28, weight: FontWeight.w600, color: color);

  static TextStyle h3({Color? color}) =>
      _sans(size: 16, height: 24, weight: FontWeight.w600, color: color);

  // Body
  static TextStyle body({Color? color}) =>
      _sans(size: 14, height: 20, weight: FontWeight.w400, color: color);

  static TextStyle bodyStrong({Color? color}) =>
      _sans(size: 14, height: 20, weight: FontWeight.w500, color: color);

  static TextStyle bodyLarge({Color? color}) =>
      _sans(size: 16, height: 24, weight: FontWeight.w400, color: color);

  static TextStyle small({Color? color}) =>
      _sans(size: 12, height: 16, weight: FontWeight.w400, color: color);

  static TextStyle smallStrong({Color? color}) =>
      _sans(size: 12, height: 16, weight: FontWeight.w500, color: color);

  /// Uppercase 11px label — sidebar groups, table column headers, captions.
  static TextStyle label({Color? color}) => _sans(
        size: 11,
        height: 14,
        weight: FontWeight.w600,
        color: color ?? DsColors.textSecondary,
        tracking: 0.6,
      );

  /// Monospace for numbers in tables (weights, prices, invoice IDs).
  /// Inter with tabular figures rather than a monospace face: digits still
  /// line up in columns, but zero is not slashed ("Rs 0" read as "Rs Ø").
  static TextStyle mono({double size = 13, Color? color, FontWeight weight = FontWeight.w400}) =>
      GoogleFonts.inter(
        fontSize: size,
        height: 18 / size,
        fontWeight: weight,
        color: color ?? DsColors.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Opt-in for Urdu / Arabic snippets — uses Noto Naskh Arabic for proper
  /// script support. Mix sparingly with [body] when bilingual.
  static TextStyle urdu({double size = 14, Color? color, FontWeight weight = FontWeight.w400}) =>
      GoogleFonts.notoNaskhArabic(
        fontSize: size,
        height: 22 / size,
        fontWeight: weight,
        color: color ?? DsColors.textPrimary,
      );

  /// Material [TextTheme] mapped from our scale so that
  /// `Theme.of(context).textTheme.titleMedium` etc. picks up our type.
  static TextTheme materialTextTheme() {
    final base = GoogleFonts.interTextTheme();
    return base.copyWith(
      displayLarge:    display(),
      displayMedium:   h1(),
      displaySmall:    h2(),
      headlineMedium:  h2(),
      headlineSmall:   h3(),
      titleLarge:      h2(),
      titleMedium:     h3(),
      titleSmall:      bodyStrong(),
      bodyLarge:       bodyLarge(),
      bodyMedium:      body(),
      bodySmall:       small(),
      labelLarge:      bodyStrong(),
      labelMedium:     small(),
      labelSmall:      label(),
    );
  }
}
