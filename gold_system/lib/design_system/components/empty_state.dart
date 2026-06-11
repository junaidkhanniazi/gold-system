import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

/// Calm empty placeholder. Use whenever a list, table, or section has no
/// data — never leave the user staring at a blank box.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
    this.dense = false,
  });

  /// Compact one-line variant for use inside table cards.
  const EmptyState.inline({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
  }) : dense = true;

  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final double iconSize = dense ? 24 : 36;
    final double iconBox = dense ? 44 : 64;
    final EdgeInsets padding = dense
        ? const EdgeInsets.symmetric(
            horizontal: DsSpacing.lg, vertical: DsSpacing.lg)
        : const EdgeInsets.all(DsSpacing.xxl);

    return Padding(
      padding: padding,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: iconBox,
            height: iconBox,
            decoration: BoxDecoration(
              color: DsColors.gold50,
              borderRadius: DsRadius.lgR,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: iconSize, color: DsColors.gold700),
          ),
          SizedBox(height: dense ? DsSpacing.sm : DsSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: dense
                ? DsType.bodyStrong()
                : DsType.h3(color: DsColors.ink900),
          ),
          if (body != null) ...[
            const SizedBox(height: DsSpacing.xs),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: DsType.body(color: DsColors.textSecondary),
            ),
          ],
          if (action != null) ...[
            SizedBox(height: dense ? DsSpacing.sm : DsSpacing.lg),
            action!,
          ],
        ],
      ),
    );
  }
}
