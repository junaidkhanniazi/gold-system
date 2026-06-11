import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/subscription_provider.dart';
import '../../providers/user_provider.dart';

/// Wraps every authenticated route. While the subscription provider is
/// bootstrapping it shows a calm loading screen. After that it always
/// renders the underlying [child] — even when the subscription is
/// expired / pending / inactive.
///
/// Write actions are blocked elsewhere via [PermissionGuard] reading
/// `subscriptionProvider.isReadOnly`. This component is only responsible
/// for the loading state and the persistent read-only banner that sits
/// above the page content.
class SubscriptionGuard extends StatelessWidget {
  const SubscriptionGuard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Consumer<SubscriptionProvider>(
      builder: (context, sub, _) {
        if (sub.isLoading && sub.currentSubscription == null) {
          return const Scaffold(
            backgroundColor: DsColors.surface1,
            body: Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: DsColors.gold500,
                ),
              ),
            ),
          );
        }

        if (!sub.isReadOnly) return child;

        return _ReadOnlyShell(child: child);
      },
    );
  }
}

/// Stacks a non-blocking banner above the regular page content while the
/// subscription is in read-only mode. The banner is owner-actionable
/// (sends them to Shop Settings → Subscription) and non-owners just see
/// the explanation.
class _ReadOnlyShell extends StatelessWidget {
  const _ReadOnlyShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubscriptionProvider>();
    final user = context.watch<UserProvider>();
    final isOwner = user.currentUser?.role == 'owner';
    final reason = sub.readOnlyReason ??
        'You can still browse data, but new entries are paused until renewal.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.max,
      children: [
        _ReadOnlyBanner(
          reason: reason,
          label: sub.readOnlyLabel,
          isOwner: isOwner,
          onRenew: () {
            // Owner-only navigation. Non-owners see a non-actionable banner
            // — they should ping the owner.
            Navigator.of(context).pushNamed(
              AppRoutes.subscriptionManagementScreen,
            );
          },
        ),
        Expanded(child: child),
      ],
    );
  }
}

class _ReadOnlyBanner extends StatelessWidget {
  const _ReadOnlyBanner({
    required this.reason,
    required this.label,
    required this.isOwner,
    required this.onRenew,
  });

  final String reason;
  final String label;
  final bool isOwner;
  final VoidCallback onRenew;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.xxl,
          vertical: DsSpacing.md,
        ),
        decoration: const BoxDecoration(
          color: DsColors.warningSoft,
          border: Border(
            bottom: BorderSide(color: DsColors.warning, width: 1),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: DsColors.warning.withValues(alpha: .15),
                borderRadius: DsRadius.smR,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.lock_clock_rounded,
                size: 16,
                color: DsColors.warning,
              ),
            ),
            const SizedBox(width: DsSpacing.md),
            AppChip(
              label: 'Read-only · $label',
              tone: AppChipTone.warning,
              dense: true,
            ),
            const SizedBox(width: DsSpacing.md),
            Expanded(
              child: Text(
                reason,
                style: DsType.small(color: DsColors.warning).copyWith(
                  color: const Color(0xFF6E4912),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: DsSpacing.lg),
            if (isOwner)
              AppButton.primary(
                label: 'Manage subscription',
                icon: Icons.workspace_premium_rounded,
                size: AppButtonSize.sm,
                onPressed: onRenew,
              )
            else
              AppChip(
                label: 'Ask the owner to renew',
                tone: AppChipTone.neutral,
                showDot: false,
                icon: Icons.info_outline_rounded,
              ),
          ],
        ),
      ),
    );
  }
}
