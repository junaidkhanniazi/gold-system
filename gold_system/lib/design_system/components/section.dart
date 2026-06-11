import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

/// In-screen section grouping with a label-style title + optional inline
/// action (e.g. "View all"). Replaces the inline `_sectionTitle()` helpers
/// scattered across legacy screens.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    required this.child,
    this.action,
    this.padding = const EdgeInsets.only(bottom: DsSpacing.xxl),
    this.titleStyle,
  });

  final String title;
  final Widget child;
  final Widget? action;
  final EdgeInsetsGeometry padding;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: titleStyle ?? DsType.h3(),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          child,
        ],
      ),
    );
  }
}
