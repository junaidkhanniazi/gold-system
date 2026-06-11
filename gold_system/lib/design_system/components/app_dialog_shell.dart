import 'package:flutter/material.dart';

import '../tokens/tokens.dart';
import 'app_button.dart';

/// Standard "Modern Atelier" shell for add/edit/view modals. Provides:
///   • a header strip with an icon tile + title + subtitle + close button,
///   • a scrollable body slot,
///   • a footer with optional secondary + required primary action.
///
/// Use [AppDialogShell.show] for typical form modals. The shell handles
/// sizing, scroll, scrim and close behavior — child screens supply only
/// the form body and the action handlers.
class AppDialogShell extends StatelessWidget {
  const AppDialogShell({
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
    this.maxWidth = 520,
    this.dangerPrimary = false,
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  /// Icon-tile accent color. Defaults to gold.
  final Color? tone;

  final Widget body;

  /// Primary action label. When null, the primary button is hidden
  /// (useful for read-only "View" dialogs).
  final String? primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;
  final bool primaryLoading;

  final String secondaryLabel;
  final VoidCallback? onSecondary;

  final double maxWidth;

  /// Render the primary button in destructive red.
  final bool dangerPrimary;

  /// Convenience launcher. Returns the value passed to `Navigator.pop`.
  static Future<T?> show<T>(
    BuildContext context, {
    required Widget Function(BuildContext) builder,
    bool barrierDismissible = true,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierColor: DsColors.scrim,
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final iconTone = tone ?? DsColors.gold500;
    return Dialog(
      backgroundColor: DsColors.surface0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.xxl,
        vertical: DsSpacing.xxl,
      ),
      shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, iconTone),
            const Divider(height: 1, color: DsColors.divider),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(DsSpacing.xxl),
                child: body,
              ),
            ),
            if (primaryLabel != null || onSecondary != null)
              _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color iconTone) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.xxl,
        DsSpacing.xl,
        DsSpacing.lg,
        DsSpacing.lg,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconTone.withValues(alpha: .15),
              borderRadius: DsRadius.mdR,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: iconTone),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: DsType.h2()),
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
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.xxl,
        vertical: DsSpacing.lg,
      ),
      decoration: const BoxDecoration(
        color: DsColors.surface1,
        border: Border(top: BorderSide(color: DsColors.border, width: 1)),
      ),
      child: Row(
        children: [
          if (onSecondary != null || primaryLabel != null)
            AppButton.ghost(
              label: secondaryLabel,
              onPressed: onSecondary ?? () => Navigator.of(context).maybePop(),
            ),
          const Spacer(),
          if (primaryLabel != null)
            dangerPrimary
                ? AppButton.danger(
                    label: primaryLabel!,
                    icon: primaryIcon,
                    isLoading: primaryLoading,
                    onPressed: onPrimary,
                  )
                : AppButton.primary(
                    label: primaryLabel!,
                    icon: primaryIcon,
                    isLoading: primaryLoading,
                    onPressed: onPrimary,
                  ),
        ],
      ),
    );
  }
}
