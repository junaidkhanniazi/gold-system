import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

/// Visual + interaction variants for [AppButton].
enum AppButtonVariant {
  /// Solid gold — at most one per screen.
  primary,

  /// White card surface with border — most common.
  secondary,

  /// No fill, no border — for tertiary actions in toolbars.
  ghost,

  /// Solid danger red — destructive confirmation.
  danger,

  /// Outlined danger — destructive but secondary.
  dangerGhost,
}

enum AppButtonSize { sm, md, lg }

/// The single source of truth for buttons across new design-system surfaces.
///
/// Replaces ad-hoc `ElevatedButton.styleFrom(...)` usages — gives consistent
/// height, radius, focus/hover/disabled behavior, optional leading/trailing
/// icon, and a loading state that swaps the leading slot for a spinner.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.secondary,
    this.size = AppButtonSize.md,
    this.icon,
    this.trailing,
    this.isLoading = false,
    this.fullWidth = false,
    this.tooltip,
  });

  /// Convenience: primary action (one per screen).
  const AppButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.md,
    this.icon,
    this.trailing,
    this.isLoading = false,
    this.fullWidth = false,
    this.tooltip,
  }) : variant = AppButtonVariant.primary;

  /// Convenience: outlined secondary.
  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.md,
    this.icon,
    this.trailing,
    this.isLoading = false,
    this.fullWidth = false,
    this.tooltip,
  }) : variant = AppButtonVariant.secondary;

  /// Convenience: no-chrome ghost.
  const AppButton.ghost({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.md,
    this.icon,
    this.trailing,
    this.isLoading = false,
    this.fullWidth = false,
    this.tooltip,
  }) : variant = AppButtonVariant.ghost;

  /// Convenience: destructive.
  const AppButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.md,
    this.icon,
    this.trailing,
    this.isLoading = false,
    this.fullWidth = false,
    this.tooltip,
  }) : variant = AppButtonVariant.danger;

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final IconData? trailing;
  final bool isLoading;
  final bool fullWidth;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final spec = _spec(variant);
    final dims = _dims(size);
    final disabled = onPressed == null || isLoading;

    final btn = _AppButtonCore(
      label: label,
      icon: icon,
      trailing: trailing,
      isLoading: isLoading,
      disabled: disabled,
      onPressed: disabled ? null : onPressed,
      spec: spec,
      dims: dims,
      fullWidth: fullWidth,
    );

    if (tooltip == null) return btn;
    return Tooltip(message: tooltip!, child: btn);
  }

  _ButtonSpec _spec(AppButtonVariant v) {
    switch (v) {
      case AppButtonVariant.primary:
        return _ButtonSpec(
          fill: DsColors.gold500,
          fillHover: DsColors.gold600,
          fillPressed: DsColors.gold700,
          fillDisabled: DsColors.ink100,
          fg: DsColors.ink900,
          fgDisabled: DsColors.ink300,
          border: null,
          borderHover: null,
          showBorder: false,
        );
      case AppButtonVariant.secondary:
        return _ButtonSpec(
          fill: DsColors.surface0,
          fillHover: DsColors.gold50,
          fillPressed: DsColors.gold100,
          fillDisabled: DsColors.surface2,
          fg: DsColors.ink700,
          fgDisabled: DsColors.ink300,
          border: DsColors.border,
          borderHover: DsColors.gold500,
          showBorder: true,
        );
      case AppButtonVariant.ghost:
        return _ButtonSpec(
          fill: Colors.transparent,
          fillHover: DsColors.ink900.withValues(alpha: .04),
          fillPressed: DsColors.ink900.withValues(alpha: .07),
          fillDisabled: Colors.transparent,
          fg: DsColors.ink700,
          fgDisabled: DsColors.ink300,
          border: null,
          borderHover: null,
          showBorder: false,
        );
      case AppButtonVariant.danger:
        return _ButtonSpec(
          fill: DsColors.danger,
          fillHover: const Color(0xFF9C3127),
          fillPressed: const Color(0xFF812620),
          fillDisabled: DsColors.ink100,
          fg: DsColors.surface0,
          fgDisabled: DsColors.ink300,
          border: null,
          borderHover: null,
          showBorder: false,
        );
      case AppButtonVariant.dangerGhost:
        return _ButtonSpec(
          fill: DsColors.surface0,
          fillHover: DsColors.dangerSoft,
          fillPressed: DsColors.dangerSoft,
          fillDisabled: DsColors.surface2,
          fg: DsColors.danger,
          fgDisabled: DsColors.ink300,
          border: DsColors.dangerSoft,
          borderHover: DsColors.danger,
          showBorder: true,
        );
    }
  }

  _ButtonDims _dims(AppButtonSize s) {
    switch (s) {
      case AppButtonSize.sm:
        // 36px: still compact in page headers, but a comfortable click
        // target (32px read as cramped across the app).
        return const _ButtonDims(
          height: 36,
          paddingH: DsSpacing.md,
          gap: DsSpacing.xs + 2,
          iconSize: 15,
          fontSize: 13,
        );
      case AppButtonSize.md:
        return const _ButtonDims(
          height: 40,
          paddingH: DsSpacing.lg,
          gap: DsSpacing.sm,
          iconSize: 16,
          fontSize: 14,
        );
      case AppButtonSize.lg:
        return const _ButtonDims(
          height: 48,
          paddingH: DsSpacing.xl,
          gap: DsSpacing.sm + 2,
          iconSize: 18,
          fontSize: 15,
        );
    }
  }
}

class _AppButtonCore extends StatefulWidget {
  const _AppButtonCore({
    required this.label,
    required this.icon,
    required this.trailing,
    required this.isLoading,
    required this.disabled,
    required this.onPressed,
    required this.spec,
    required this.dims,
    required this.fullWidth,
  });

  final String label;
  final IconData? icon;
  final IconData? trailing;
  final bool isLoading;
  final bool disabled;
  final VoidCallback? onPressed;
  final _ButtonSpec spec;
  final _ButtonDims dims;
  final bool fullWidth;

  @override
  State<_AppButtonCore> createState() => _AppButtonCoreState();
}

class _AppButtonCoreState extends State<_AppButtonCore> {
  bool _hover = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final dims = widget.dims;

    final Color fill = widget.disabled
        ? spec.fillDisabled
        : _pressed
            ? spec.fillPressed
            : _hover
                ? spec.fillHover
                : spec.fill;

    final Color fg = widget.disabled ? spec.fgDisabled : spec.fg;

    final Color? borderColor = !spec.showBorder
        ? null
        : widget.disabled
            ? DsColors.border
            : _hover
                ? spec.borderHover
                : spec.border;

    final TextStyle labelStyle = DsType.bodyStrong(color: fg)
        .copyWith(fontSize: dims.fontSize, height: 1.0);

    return MouseRegion(
      cursor: widget.disabled
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          height: dims.height,
          width: widget.fullWidth ? double.infinity : null,
          padding: EdgeInsets.symmetric(horizontal: dims.paddingH),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: DsRadius.mdR,
            border: borderColor != null
                ? Border.all(color: borderColor, width: 1)
                : null,
          ),
          child: Row(
            mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.isLoading)
                SizedBox(
                  width: dims.iconSize,
                  height: dims.iconSize,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(fg),
                  ),
                )
              else if (widget.icon != null)
                Icon(widget.icon, size: dims.iconSize, color: fg),
              if (widget.isLoading || widget.icon != null)
                SizedBox(width: dims.gap),
              Flexible(
                child: Text(
                  widget.label,
                  overflow: TextOverflow.ellipsis,
                  style: labelStyle,
                ),
              ),
              if (widget.trailing != null) ...[
                SizedBox(width: dims.gap),
                Icon(widget.trailing, size: dims.iconSize, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ButtonSpec {
  const _ButtonSpec({
    required this.fill,
    required this.fillHover,
    required this.fillPressed,
    required this.fillDisabled,
    required this.fg,
    required this.fgDisabled,
    required this.border,
    required this.borderHover,
    required this.showBorder,
  });
  final Color fill;
  final Color fillHover;
  final Color fillPressed;
  final Color fillDisabled;
  final Color fg;
  final Color fgDisabled;
  final Color? border;
  final Color? borderHover;
  final bool showBorder;
}

class _ButtonDims {
  const _ButtonDims({
    required this.height,
    required this.paddingH,
    required this.gap,
    required this.iconSize,
    required this.fontSize,
  });
  final double height;
  final double paddingH;
  final double gap;
  final double iconSize;
  final double fontSize;
}
