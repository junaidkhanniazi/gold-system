import 'package:flutter/widgets.dart';

/// 4-pt spacing scale. Use these constants — never raw doubles —
/// when placing padding, gaps, or insets in new design-system code.
class DsSpacing {
  DsSpacing._();

  static const double xxs = 2;
  static const double xs  = 4;
  static const double sm  = 8;
  static const double md  = 12;
  static const double lg  = 16;
  static const double xl  = 20;
  static const double xxl = 24;
  static const double x3l = 32;
  static const double x4l = 40;
  static const double x5l = 48;
  static const double x6l = 64;

  // ── EdgeInsets shortcuts ────────────────────────────────────────────
  static const EdgeInsets pageInsets   = EdgeInsets.all(xxl);
  static const EdgeInsets cardInsets   = EdgeInsets.all(lg);
  static const EdgeInsets compactCard  = EdgeInsets.all(md);

  // ── SizedBox shortcuts for vertical gaps ────────────────────────────
  static const SizedBox gap2 = SizedBox(height: xxs, width: xxs);
  static const SizedBox gap4 = SizedBox(height: xs,  width: xs);
  static const SizedBox gap8 = SizedBox(height: sm,  width: sm);
  static const SizedBox gap12 = SizedBox(height: md,  width: md);
  static const SizedBox gap16 = SizedBox(height: lg,  width: lg);
  static const SizedBox gap20 = SizedBox(height: xl,  width: xl);
  static const SizedBox gap24 = SizedBox(height: xxl, width: xxl);
  static const SizedBox gap32 = SizedBox(height: x3l, width: x3l);
}
