import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

enum AppCardVariant {
  /// Hairline-bordered white card — the default for content blocks.
  outlined,

  /// Lightly shadowed card on top of [DsColors.surface1].
  elevated,

  /// Muted [DsColors.surface2] panel — for grouped or secondary content.
  muted,

  /// Inverted dark card for hero CTAs. Pair with light foreground content.
  inverted,
}

/// Canonical card surface. Replaces ~200 ad-hoc `Container(decoration: ...)`
/// blocks across the legacy screens.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.variant = AppCardVariant.outlined,
    this.padding = const EdgeInsets.all(DsSpacing.lg),
    this.onTap,
    this.borderRadius = DsRadius.lgR,
    this.clipBehavior = Clip.antiAlias,
    this.tone,
    this.width,
    this.height,
  });

  final Widget child;
  final AppCardVariant variant;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final Clip clipBehavior;

  /// Optional accent tint applied as a thin top-edge bar. Useful for
  /// status-flavored cards (success/warning/danger).
  final Color? tone;

  final double? width;
  final double? height;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isInteractive = widget.onTap != null;
    final spec = _specFor(widget.variant);

    final Color bg = isInteractive && _hover && spec.bgHover != null
        ? spec.bgHover!
        : spec.bg;

    final Border? border = spec.borderColor == null
        ? null
        : Border.all(color: spec.borderColor!, width: 1);

    final List<BoxShadow> shadow = isInteractive && _hover
        ? DsElevation.cardHover
        : spec.shadow;

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: widget.borderRadius,
        border: border,
        boxShadow: shadow,
      ),
      clipBehavior: widget.clipBehavior,
      child: Stack(
        children: [
          if (widget.tone != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(height: 3, color: widget.tone),
            ),
          Padding(padding: widget.padding, child: widget.child),
        ],
      ),
    );

    if (!isInteractive) return card;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(onTap: widget.onTap, child: card),
    );
  }

  _CardSpec _specFor(AppCardVariant v) {
    switch (v) {
      case AppCardVariant.outlined:
        return _CardSpec(
          bg: DsColors.surface0,
          bgHover: DsColors.surface0,
          borderColor: DsColors.border,
          shadow: const [],
        );
      case AppCardVariant.elevated:
        return _CardSpec(
          bg: DsColors.surface0,
          bgHover: DsColors.surface0,
          borderColor: DsColors.border,
          shadow: DsElevation.card,
        );
      case AppCardVariant.muted:
        return _CardSpec(
          bg: DsColors.surface2,
          bgHover: DsColors.surface2,
          borderColor: DsColors.border,
          shadow: const [],
        );
      case AppCardVariant.inverted:
        return _CardSpec(
          bg: DsColors.ink900,
          bgHover: DsColors.ink800,
          borderColor: DsColors.onInkDivider,
          shadow: const [],
        );
    }
  }
}

class _CardSpec {
  const _CardSpec({
    required this.bg,
    required this.bgHover,
    required this.borderColor,
    required this.shadow,
  });
  final Color bg;
  final Color? bgHover;
  final Color? borderColor;
  final List<BoxShadow> shadow;
}
