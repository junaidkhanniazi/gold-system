import 'package:flutter/widgets.dart';

/// Border radius scale. Pick exactly one of these per role —
/// chip uses sm, inputs/buttons use md, cards use lg, modals use xl,
/// status pills use [pill].
class DsRadius {
  DsRadius._();

  static const double sm   = 6;
  static const double md   = 10;
  static const double lg   = 14;
  static const double xl   = 20;
  static const double pill = 999;

  static const BorderRadius smR   = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdR   = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgR   = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlR   = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius pillR = BorderRadius.all(Radius.circular(pill));
}
