import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

/// A tab definition for [AppTabs].
class AppTabItem {
  const AppTabItem({
    required this.id,
    required this.label,
    this.icon,
    this.trailing,
    this.disabled = false,
  });

  final String id;
  final String label;
  final IconData? icon;

  /// Optional badge / chip shown after the label (e.g. a danger dot).
  final Widget? trailing;
  final bool disabled;
}

/// Modern Atelier horizontal tab bar.
///
/// Visually quieter than the Material default — uses a thin gold underline
/// on the active tab, ink-tone text colors, hover state. Designed to sit
/// at the top of a settings-style page where multiple sections share the
/// same surface.
class AppTabs extends StatelessWidget {
  const AppTabs({
    super.key,
    required this.tabs,
    required this.selectedId,
    required this.onSelected,
    this.padding = const EdgeInsets.only(bottom: DsSpacing.lg),
  });

  final List<AppTabItem> tabs;
  final String selectedId;
  final ValueChanged<String> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: DsColors.border, width: 1),
          ),
        ),
        child: Row(
          children: [
            for (final t in tabs)
              _AppTabButton(
                tab: t,
                selected: t.id == selectedId,
                onTap: t.disabled ? null : () => onSelected(t.id),
              ),
          ],
        ),
      ),
    );
  }
}

class _AppTabButton extends StatefulWidget {
  const _AppTabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AppTabItem tab;
  final bool selected;
  final VoidCallback? onTap;

  @override
  State<_AppTabButton> createState() => _AppTabButtonState();
}

class _AppTabButtonState extends State<_AppTabButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isInteractive = widget.onTap != null;
    final Color textColor;
    if (widget.tab.disabled) {
      textColor = DsColors.textDisabled;
    } else if (widget.selected) {
      textColor = DsColors.ink900;
    } else if (_hover) {
      textColor = DsColors.ink700;
    } else {
      textColor = DsColors.textSecondary;
    }
    final Color iconColor =
        widget.selected ? DsColors.gold700 : textColor;

    return MouseRegion(
      cursor: isInteractive
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DsSpacing.md,
                vertical: DsSpacing.sm + 2,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.tab.icon != null) ...[
                    Icon(widget.tab.icon, size: 16, color: iconColor),
                    const SizedBox(width: DsSpacing.sm),
                  ],
                  Text(
                    widget.tab.label,
                    style: widget.selected
                        ? DsType.bodyStrong(color: textColor)
                        : DsType.body(color: textColor),
                  ),
                  if (widget.tab.trailing != null) ...[
                    const SizedBox(width: DsSpacing.sm),
                    widget.tab.trailing!,
                  ],
                ],
              ),
            ),
            if (widget.selected)
              Positioned(
                left: DsSpacing.md,
                right: DsSpacing.md,
                bottom: 0,
                child: Container(
                  height: 2,
                  decoration: const BoxDecoration(
                    color: DsColors.gold500,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
