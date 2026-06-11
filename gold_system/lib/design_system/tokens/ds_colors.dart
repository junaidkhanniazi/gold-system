import 'package:flutter/material.dart';

/// "Modern Atelier" color tokens for Assan Jewel.
///
/// Source of truth for every color used in new design-system components and
/// migrated screens. Legacy `AppColors` in [lib/core/app_colors.dart] is kept
/// as a thin alias layer for backwards compatibility and will be migrated
/// away from gradually.
///
/// Naming uses a scale-suffix convention (gold/100, ink/700) intended to map
/// 1-to-1 to a future dark mode palette with the same names.
class DsColors {
  DsColors._();

  // ── Brand: champagne gold ───────────────────────────────────────────
  static const Color gold50  = Color(0xFFFAF5EB);
  static const Color gold100 = Color(0xFFF1E6CC);
  static const Color gold200 = Color(0xFFE6D4A8);
  static const Color gold300 = Color(0xFFDCC28A);
  static const Color gold400 = Color(0xFFD0AE70);
  static const Color gold500 = Color(0xFFC6A15A); // primary brand
  static const Color gold600 = Color(0xFFA8853F);
  static const Color gold700 = Color(0xFF8A6B2D);
  static const Color gold800 = Color(0xFF6C5320);
  static const Color gold900 = Color(0xFF4E3B16);

  // ── Ink: warm charcoal ──────────────────────────────────────────────
  static const Color ink900 = Color(0xFF0F1115); // sidebar / header
  static const Color ink800 = Color(0xFF181A20);
  static const Color ink700 = Color(0xFF2A2D33); // headings on light
  static const Color ink600 = Color(0xFF3F4248);
  static const Color ink500 = Color(0xFF5C6068); // body
  static const Color ink400 = Color(0xFF80848C);
  static const Color ink300 = Color(0xFFA2A6AC); // disabled / placeholder
  static const Color ink200 = Color(0xFFC8CACF);
  static const Color ink100 = Color(0xFFE7E8EA); // borders / dividers
  static const Color ink50  = Color(0xFFF3F4F5);

  // ── Surface: warm off-white ─────────────────────────────────────────
  static const Color surface0 = Color(0xFFFFFFFF); // raised cards, modals
  static const Color surface1 = Color(0xFFFBFAF7); // page background
  static const Color surface2 = Color(0xFFF4F1EA); // muted card / hover

  // ── On-ink surface tints (for use over ink900 sidebar) ──────────────
  static const Color onInkHigh   = Color(0xFFF5F5F6); // primary text
  static const Color onInkMedium = Color(0xFFB7BAC1); // secondary text
  static const Color onInkLow    = Color(0xFF6D7079); // disabled
  static const Color onInkDivider = Color(0x14FFFFFF); // 8% white

  // ── Semantic (muted, not bootstrap-bright) ──────────────────────────
  static const Color success      = Color(0xFF2F8F5E);
  static const Color successSoft  = Color(0xFFE3F1EA);
  static const Color warning      = Color(0xFFB97C1F);
  static const Color warningSoft  = Color(0xFFFAEDD6);
  static const Color danger       = Color(0xFFB23A2F);
  static const Color dangerSoft   = Color(0xFFF5DDD9);
  static const Color info         = Color(0xFF3B6FA8);
  static const Color infoSoft     = Color(0xFFDFEAF5);

  // ── Convenience aliases for legibility ──────────────────────────────
  static const Color brand          = gold500;
  static const Color brandDark      = gold700;
  static const Color brandSoft      = gold50;
  static const Color textPrimary    = ink700;
  static const Color textSecondary  = ink500;
  static const Color textMuted      = ink400;
  static const Color textDisabled   = ink300;
  static const Color border         = ink100;
  static const Color borderStrong   = ink200;
  static const Color divider        = ink100;
  static const Color pageBackground = surface1;
  static const Color cardSurface    = surface0;

  // ── Overlay / scrim ─────────────────────────────────────────────────
  static const Color scrim = Color(0x80101115);
}
