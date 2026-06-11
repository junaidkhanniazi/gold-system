import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

/// Subtle shimmer placeholder. Use for table rows, stat cards, or list
/// items while data is loading — better perceived speed than a centered
/// spinner and a much calmer visual.
class LoadingSkeleton extends StatefulWidget {
  const LoadingSkeleton({
    super.key,
    this.width,
    this.height = 14,
    this.borderRadius,
  });

  /// Convenience: a fixed-height bar.
  const LoadingSkeleton.bar({
    super.key,
    this.width,
    this.height = 14,
  }) : borderRadius = null;

  /// Convenience: a circle.
  factory LoadingSkeleton.circle({Key? key, double size = 32}) {
    return LoadingSkeleton(
      key: key,
      width: size,
      height: size,
      borderRadius: BorderRadius.circular(size),
    );
  }

  final double? width;
  final double height;
  final BorderRadius? borderRadius;

  @override
  State<LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value; // 0 → 1
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius ?? DsRadius.smR,
            gradient: LinearGradient(
              begin: Alignment(-1.0 + (t * 2), 0),
              end: Alignment(0.0 + (t * 2), 0),
              colors: const [
                DsColors.ink50,
                DsColors.ink100,
                DsColors.ink50,
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// Convenience block: a row of N bars on a card background, used to
/// stand in for a "rows of a table" placeholder.
class SkeletonRows extends StatelessWidget {
  const SkeletonRows({
    super.key,
    this.rowCount = 5,
    this.rowHeight = 14,
    this.gap = DsSpacing.md,
  });

  final int rowCount;
  final double rowHeight;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: List<Widget>.generate(
        rowCount,
        (i) => Padding(
          padding: EdgeInsets.only(bottom: i == rowCount - 1 ? 0 : gap),
          child: LoadingSkeleton(
            height: rowHeight,
            width: i.isEven ? null : 220,
          ),
        ),
      ),
    );
  }
}
