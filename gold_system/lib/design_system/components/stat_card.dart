import 'package:flutter/material.dart';

import '../tokens/tokens.dart';
import 'app_card.dart';

enum StatTrend { up, down, flat }

/// Neutral, type-led KPI card. Replaces the legacy multi-color dashboard
/// stat cards (green/blue/orange/red/purple) with restrained typography
/// + a single tone strip + optional delta indicator.
///
/// Color use: the value is rendered in [DsColors.ink900], the optional
/// delta is the only semantically colored element. Use [tone] sparingly
/// for the most important card(s) only.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.delta,
    this.deltaTrend,
    this.deltaSuffix,
    this.tone,
    this.onTap,
    this.mono = false,
    this.minHeight,
    this.compact = false,
  });

  final String label;
  final String value;
  final IconData? icon;

  /// e.g. `"12%"` — rendered next to a directional arrow.
  final String? delta;

  /// Drives the arrow + color of the [delta] chip.
  final StatTrend? deltaTrend;

  /// Optional suffix after the delta, e.g. `"vs yesterday"`.
  final String? deltaSuffix;

  /// Top-edge accent. Pass [DsColors.gold500] for the most important card.
  final Color? tone;

  final VoidCallback? onTap;

  /// Render the value with tabular figures. Use for currency / numeric IDs.
  final bool mono;

  /// Override default height. When null, uses compact/comfortable default.
  final double? minHeight;

  /// Tighter padding + smaller type for dense dashboard grids.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pad = compact ? DsSpacing.md : DsSpacing.lg;
    final height = minHeight ?? (compact ? 76.0 : 108.0);
    final valueSize = compact ? 18.0 : 22.0;
    final iconBox = compact ? 24.0 : 28.0;
    final iconSize = compact ? 13.0 : 15.0;

    return AppCard(
      onTap: onTap,
      tone: tone,
      padding: EdgeInsets.all(pad),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    style: DsType.label(color: DsColors.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (icon != null)
                  Container(
                    width: iconBox,
                    height: iconBox,
                    decoration: BoxDecoration(
                      color: DsColors.gold50,
                      borderRadius: DsRadius.smR,
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: iconSize, color: DsColors.gold700),
                  ),
              ],
            ),
            SizedBox(height: compact ? DsSpacing.sm : DsSpacing.md),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: mono
                  ? DsType.mono(size: valueSize, weight: FontWeight.w600)
                      .copyWith(
                      color: DsColors.ink900,
                      height: 1.2,
                    )
                  : DsType.h1()
                      .copyWith(color: DsColors.ink900, fontSize: valueSize),
            ),
            if (delta != null) ...[
              SizedBox(height: compact ? 4 : DsSpacing.sm),
              _DeltaChip(
                value: delta!,
                trend: deltaTrend ?? StatTrend.flat,
                suffix: deltaSuffix,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DeltaChip extends StatelessWidget {
  const _DeltaChip({
    required this.value,
    required this.trend,
    this.suffix,
  });

  final String value;
  final StatTrend trend;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData arrow;
    switch (trend) {
      case StatTrend.up:
        color = DsColors.success;
        arrow = Icons.arrow_upward_rounded;
        break;
      case StatTrend.down:
        color = DsColors.danger;
        arrow = Icons.arrow_downward_rounded;
        break;
      case StatTrend.flat:
        color = DsColors.textSecondary;
        arrow = Icons.remove_rounded;
        break;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(arrow, size: 14, color: color),
        const SizedBox(width: 2),
        Text(
          value,
          style: DsType.smallStrong(color: color),
        ),
        if (suffix != null) ...[
          const SizedBox(width: DsSpacing.sm),
          Flexible(
            child: Text(
              suffix!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DsType.small(color: DsColors.textSecondary),
            ),
          ),
        ],
      ],
    );
  }
}
