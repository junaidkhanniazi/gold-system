import 'package:flutter/widgets.dart';

import 'ds_colors.dart';

/// Three-step shadow scale. Used for elevation, not for decoration —
/// resting cards use [card], interactive surfaces use [cardHover] on hover,
/// modals/popovers use [modal].
class DsElevation {
  DsElevation._();

  static final List<BoxShadow> none = const [];

  /// Resting card — barely visible.
  static final List<BoxShadow> card = [
    BoxShadow(
      color: DsColors.ink900.withValues(alpha: .04),
      blurRadius: 2,
      offset: const Offset(0, 1),
    ),
  ];

  /// Hover / focused card.
  static final List<BoxShadow> cardHover = [
    BoxShadow(
      color: DsColors.ink900.withValues(alpha: .06),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];

  /// Modals, command palette, popovers.
  static final List<BoxShadow> modal = [
    BoxShadow(
      color: DsColors.ink900.withValues(alpha: .10),
      blurRadius: 32,
      offset: const Offset(0, 12),
    ),
  ];

  /// Sticky table header / app header — a hair-line edge rather than a glow.
  static final List<BoxShadow> hairlineBottom = [
    BoxShadow(
      color: DsColors.ink900.withValues(alpha: .04),
      blurRadius: 0,
      offset: const Offset(0, 1),
    ),
  ];
}
