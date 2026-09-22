import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

enum AppChipTone { neutral, success, warning, danger, info, gold }

/// Status / metadata pill. Small, low-saturation, dot-indicator by default.
/// Replaces the ad-hoc `Container(color: green.withOpacity...)` chips.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.tone = AppChipTone.neutral,
    this.showDot = true,
    this.icon,
    this.onTap,
    this.dense = false,
  });

  final String label;
  final AppChipTone tone;
  final bool showDot;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final spec = _spec(tone);

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: spec.fg),
          const SizedBox(width: 4),
        ] else if (showDot) ...[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: spec.dot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: DsSpacing.xs + 2),
        ],
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: DsType.smallStrong(color: spec.fg).copyWith(
            fontSize: dense ? 11 : 12,
            height: 1.0,
          ),
        ),
      ],
    );

    final pill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? DsSpacing.sm : DsSpacing.md,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: spec.bg,
        borderRadius: DsRadius.pillR,
        border: Border.all(color: spec.border, width: 1),
      ),
      // Scale down in tight table cells instead of overflowing.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: content,
      ),
    );

    if (onTap == null) return pill;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: pill),
    );
  }

  _ChipSpec _spec(AppChipTone t) {
    switch (t) {
      case AppChipTone.neutral:
        return const _ChipSpec(
          bg: DsColors.surface2,
          border: DsColors.border,
          fg: DsColors.ink700,
          dot: DsColors.ink400,
        );
      case AppChipTone.success:
        return const _ChipSpec(
          bg: DsColors.successSoft,
          border: DsColors.successSoft,
          fg: DsColors.success,
          dot: DsColors.success,
        );
      case AppChipTone.warning:
        return const _ChipSpec(
          bg: DsColors.warningSoft,
          border: DsColors.warningSoft,
          fg: DsColors.warning,
          dot: DsColors.warning,
        );
      case AppChipTone.danger:
        return const _ChipSpec(
          bg: DsColors.dangerSoft,
          border: DsColors.dangerSoft,
          fg: DsColors.danger,
          dot: DsColors.danger,
        );
      case AppChipTone.info:
        return const _ChipSpec(
          bg: DsColors.infoSoft,
          border: DsColors.infoSoft,
          fg: DsColors.info,
          dot: DsColors.info,
        );
      case AppChipTone.gold:
        return const _ChipSpec(
          bg: DsColors.gold50,
          border: DsColors.gold100,
          fg: DsColors.gold800,
          dot: DsColors.gold500,
        );
    }
  }
}

class _ChipSpec {
  const _ChipSpec({
    required this.bg,
    required this.border,
    required this.fg,
    required this.dot,
  });
  final Color bg;
  final Color border;
  final Color fg;
  final Color dot;
}
