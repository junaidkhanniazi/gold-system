import 'package:flutter/material.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';

/// Mobile-flavored design primitives for the Modern Atelier system.
///
/// Mobile reuses the same `DsColors`/`DsType`/`DsSpacing` tokens and
/// `AppFormField`/`AppButton`/`AppCard` widgets from the desktop design
/// system — those are pixel-based and read perfectly on phones. The
/// mobile-only pieces are the page scaffold + bottom-sheet shell that
/// replace the ad-hoc `Scaffold`+`AppBar` boilerplate scattered across
/// the old mobile screens.

/// A Modern Atelier page scaffold for mobile: dark ink900 app bar with
/// a gold mark, optional back button, title + subtitle, trailing
/// actions, and an optional FAB. The body fills the available space
/// and uses [DsColors.surface1] by default.
class MobileScaffold extends StatelessWidget {
  const MobileScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.body,
    this.actions,
    this.leading,
    this.onBack,
    this.onMenu,
    this.fab,
    this.bottomBar,
    this.scaffoldKey,
    this.drawer,
    this.backgroundColor,
    this.resizeToAvoidBottomInset = true,
  });

  final String title;
  final String? subtitle;
  final Widget? body;
  final List<Widget>? actions;
  final Widget? leading;
  final VoidCallback? onBack;
  final VoidCallback? onMenu;
  final Widget? fab;
  final Widget? bottomBar;
  final GlobalKey<ScaffoldState>? scaffoldKey;
  final Widget? drawer;
  final Color? backgroundColor;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final hasLeading =
        leading != null || onBack != null || onMenu != null || drawer != null;
    return Scaffold(
      key: scaffoldKey,
      backgroundColor: backgroundColor ?? DsColors.surface1,
      drawer: drawer,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _MobileAppBar(
              title: title,
              subtitle: subtitle,
              actions: actions,
              leading: hasLeading
                  ? (leading ??
                      (onMenu != null
                          ? _BarIconButton(
                              icon: Icons.menu_rounded,
                              onTap: onMenu!,
                            )
                          : _BarIconButton(
                              icon: Icons.arrow_back_ios_new_rounded,
                              onTap: onBack ??
                                  () => Navigator.of(context).maybePop(),
                            )))
                  : null,
            ),
            Expanded(child: body ?? const SizedBox.shrink()),
          ],
        ),
      ),
      floatingActionButton: fab,
      bottomNavigationBar: bottomBar,
    );
  }
}

class _MobileAppBar extends StatelessWidget {
  const _MobileAppBar({
    required this.title,
    this.subtitle,
    this.actions,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: DsColors.ink900,
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.sm,
        DsSpacing.sm,
        DsSpacing.sm,
        DsSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: DsSpacing.xs),
          ] else
            const SizedBox(width: DsSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: DsType.h3(color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: DsType.small(color: Colors.white70),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          if (actions != null)
            ...actions!.expand(
              (w) => [const SizedBox(width: DsSpacing.xs), w],
            ),
        ],
      ),
    );
  }
}

class _BarIconButton extends StatelessWidget {
  const _BarIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}

/// Small circular icon button suited for [MobileScaffold]'s `actions`.
class MobileAppBarAction extends StatelessWidget {
  const MobileAppBarAction({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.badgeCount,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    final btn = _BarIconButton(icon: icon, onTap: onTap);
    final body = badgeCount == null || badgeCount! <= 0
        ? btn
        : Stack(
            clipBehavior: Clip.none,
            children: [
              btn,
              Positioned(
                right: 2,
                top: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: DsColors.gold500,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badgeCount! > 99 ? '99+' : '$badgeCount',
                    style: DsType.label(color: DsColors.ink900)
                        .copyWith(fontSize: 9),
                  ),
                ),
              ),
            ],
          );
    return tooltip == null
        ? body
        : Tooltip(message: tooltip!, child: body);
  }
}

/// Modern Atelier bottom-sheet shell for mobile add/edit/view dialogs.
/// Mirrors `AppDialogShell` from desktop but slides up from the bottom
/// with a drag handle, a header strip (icon + title + close), a
/// scrollable body slot, and a sticky footer with secondary + primary
/// buttons.
class MobileSheetShell extends StatelessWidget {
  const MobileSheetShell({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.edit_outlined,
    this.tone,
    required this.body,
    this.primaryLabel,
    this.primaryIcon,
    this.onPrimary,
    this.primaryLoading = false,
    this.secondaryLabel = 'Cancel',
    this.onSecondary,
    this.dangerPrimary = false,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color? tone;
  final Widget body;
  final String? primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;
  final bool primaryLoading;
  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final bool dangerPrimary;

  /// Convenience launcher. Pushes a scrollable, modal bottom sheet
  /// pinned ~92 % of viewport height with the Modern Atelier scrim.
  static Future<T?> show<T>(
    BuildContext context, {
    required Widget Function(BuildContext) builder,
    bool isDismissible = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      isDismissible: isDismissible,
      backgroundColor: Colors.transparent,
      barrierColor: DsColors.scrim,
      useSafeArea: true,
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final iconTone = tone ?? DsColors.gold500;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      maxChildSize: 0.96,
      minChildSize: 0.5,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: DsColors.surface0,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: DsSpacing.sm),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: DsColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              _SheetHeader(
                title: title,
                subtitle: subtitle,
                icon: icon,
                iconTone: iconTone,
              ),
              const Divider(height: 1, color: DsColors.divider),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: EdgeInsets.fromLTRB(
                    DsSpacing.lg,
                    DsSpacing.lg,
                    DsSpacing.lg,
                    DsSpacing.lg + bottomInset,
                  ),
                  child: body,
                ),
              ),
              if (primaryLabel != null || onSecondary != null)
                _SheetFooter(
                  primaryLabel: primaryLabel,
                  primaryIcon: primaryIcon,
                  onPrimary: onPrimary,
                  primaryLoading: primaryLoading,
                  secondaryLabel: secondaryLabel,
                  onSecondary: onSecondary,
                  dangerPrimary: dangerPrimary,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconTone,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color iconTone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.lg,
        DsSpacing.md,
        DsSpacing.sm,
        DsSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconTone.withValues(alpha: .15),
              borderRadius: DsRadius.mdR,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: iconTone),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: DsType.h3()),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: DsType.small(color: DsColors.textSecondary),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}

class _SheetFooter extends StatelessWidget {
  const _SheetFooter({
    required this.primaryLabel,
    required this.primaryIcon,
    required this.onPrimary,
    required this.primaryLoading,
    required this.secondaryLabel,
    required this.onSecondary,
    required this.dangerPrimary,
  });

  final String? primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;
  final bool primaryLoading;
  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final bool dangerPrimary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.lg,
        DsSpacing.md,
        DsSpacing.lg,
        DsSpacing.lg,
      ),
      decoration: const BoxDecoration(
        color: DsColors.surface1,
        border: Border(top: BorderSide(color: DsColors.border, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: AppButton.ghost(
              label: secondaryLabel,
              fullWidth: true,
              onPressed:
                  onSecondary ?? () => Navigator.of(context).maybePop(),
            ),
          ),
          if (primaryLabel != null) ...[
            const SizedBox(width: DsSpacing.sm),
            Expanded(
              child: dangerPrimary
                  ? AppButton.danger(
                      label: primaryLabel!,
                      icon: primaryIcon,
                      isLoading: primaryLoading,
                      onPressed: onPrimary,
                      fullWidth: true,
                    )
                  : AppButton.primary(
                      label: primaryLabel!,
                      icon: primaryIcon,
                      isLoading: primaryLoading,
                      onPressed: onPrimary,
                      fullWidth: true,
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
