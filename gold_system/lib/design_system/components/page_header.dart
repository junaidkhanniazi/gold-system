import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

/// Consistent page-level header used at the top of every list/detail screen.
///
/// Replaces inline `Row(children: [Text("Title"), Spacer(), ...])` blocks.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.bottom,
    this.padding = const EdgeInsets.only(bottom: DsSpacing.xl),
  });

  final String title;

  /// Optional secondary line under the title. Use to surface counts,
  /// last-updated timestamps, or workflow status.
  final String? subtitle;

  /// Optional leading widget (icon, badge, back chip).
  final Widget? leading;

  /// Right-aligned action widgets (typically [AppButton]s).
  final List<Widget> actions;

  /// Optional widget below the title row (filters, search, toolbar).
  final Widget? bottom;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: DsSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(title, style: DsType.h1()),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: DsType.body(color: DsColors.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
              if (actions.isNotEmpty)
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: DsSpacing.sm,
                  runSpacing: DsSpacing.sm,
                  children: actions,
                ),
            ],
          ),
          if (bottom != null) ...[
            const SizedBox(height: DsSpacing.lg),
            bottom!,
          ],
        ],
      ),
    );
  }
}
