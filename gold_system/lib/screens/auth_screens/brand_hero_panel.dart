import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design_system/tokens/tokens.dart';

/// The right-hand "brand" side of the auth screens. Pure Flutter — no
/// image asset, no PNG, just gradients, gold geometry and the wordmark.
///
/// If you ever swap in a real photograph, replace the [_GeometricBackdrop]
/// with a [DecorationImage] inside the outer container.
class BrandHeroPanel extends StatelessWidget {
  const BrandHeroPanel({
    super.key,
    this.tagline = 'Premium jewelry operations,\nrun beautifully.',
    this.tagDetails = const [
      'Sales, repairs and custom orders in one place',
      'Offline-first desktop, online mobile',
      'Receipts, reports and exports ready to go',
    ],
  });

  final String tagline;
  final List<String> tagDetails;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            DsColors.ink900,
            Color(0xFF1A1B22),
            Color(0xFF211F18),
          ],
          stops: [0.0, 0.55, 1.0],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: _GeometricBackdrop()),
          // Soft gold glow blob in the top right — gives the panel warmth
          // without an actual image.
          Positioned(
            top: -120,
            right: -120,
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    DsColors.gold500.withValues(alpha: .25),
                    DsColors.gold500.withValues(alpha: .0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(DsSpacing.x4l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BrandMark(),
                const Spacer(),
                Text(
                  tagline,
                  style: DsType.wordmark(
                    size: 40,
                    color: DsColors.onInkHigh,
                    weight: FontWeight.w500,
                  ).copyWith(height: 1.15),
                ),
                const SizedBox(height: DsSpacing.lg),
                Container(
                  width: 48,
                  height: 2,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [DsColors.gold500, DsColors.gold700],
                    ),
                  ),
                ),
                const SizedBox(height: DsSpacing.xxl),
                for (final detail in tagDetails)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DsSpacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Container(
                            width: 4,
                            height: 4,
                            decoration: const BoxDecoration(
                              color: DsColors.gold500,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: DsSpacing.md),
                        Expanded(
                          child: Text(
                            detail,
                            style: DsType.body(color: DsColors.onInkMedium),
                          ),
                        ),
                      ],
                    ),
                  ),
                const Spacer(),
                Text(
                  '© 2026 GOFTECH · Crafted for jewelers',
                  style: DsType.small(color: DsColors.onInkLow)
                      .copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [DsColors.gold300, DsColors.gold700],
            ),
            borderRadius: DsRadius.mdR,
            boxShadow: [
              BoxShadow(
                color: DsColors.gold500.withValues(alpha: .35),
                blurRadius: 24,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            'A',
            style: DsType.wordmark(size: 26, color: DsColors.ink900),
          ),
        ),
        const SizedBox(width: DsSpacing.md),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Assan Jewel',
              style: DsType.wordmark(
                size: 22,
                color: DsColors.onInkHigh,
                weight: FontWeight.w500,
              ),
            ),
            Text(
              'JEWELRY MANAGEMENT',
              style: DsType.label(color: DsColors.gold400)
                  .copyWith(fontSize: 10, letterSpacing: 1.8),
            ),
          ],
        ),
      ],
    );
  }
}

/// Subtle geometric pattern painted behind the hero copy — gold diamond
/// lattice that fades from upper-right to lower-left. Pure CustomPaint, so
/// it scales crisply at any resolution and never asks the device to load
/// an image.
class _GeometricBackdrop extends StatelessWidget {
  const _GeometricBackdrop();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DiamondLatticePainter(),
    );
  }
}

class _DiamondLatticePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = DsColors.gold500.withValues(alpha: .07);

    const cell = 36.0;
    final cols = (size.width / cell).ceil() + 2;
    final rows = (size.height / cell).ceil() + 2;

    for (var i = -1; i < cols; i++) {
      for (var j = -1; j < rows; j++) {
        // Fade based on distance from upper-right
        final distFromHero = math.sqrt(
          math.pow(i * cell - size.width, 2) +
              math.pow(j * cell, 2),
        );
        final maxDist =
            math.sqrt(size.width * size.width + size.height * size.height);
        final alphaFactor = (1 - distFromHero / maxDist).clamp(0.0, 1.0);
        if (alphaFactor < 0.05) continue;

        paint.color = DsColors.gold500
            .withValues(alpha: 0.04 + alphaFactor * 0.08);

        final cx = i * cell;
        final cy = j * cell;
        final path = Path()
          ..moveTo(cx, cy + cell / 2)
          ..lineTo(cx + cell / 2, cy)
          ..lineTo(cx + cell, cy + cell / 2)
          ..lineTo(cx + cell / 2, cy + cell)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DiamondLatticePainter oldDelegate) => false;
}
