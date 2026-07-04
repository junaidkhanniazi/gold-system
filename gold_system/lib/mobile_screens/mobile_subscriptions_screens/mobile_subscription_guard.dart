import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_routes.dart';
import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../providers/subscription_provider.dart';
import '../../../providers/user_provider.dart';
import '../../screens/widgets/trial_gate.dart';

/// Mobile equivalent of `SubscriptionGuard`. Wraps every authenticated
/// route. While the subscription provider is bootstrapping it shows a
/// calm loading screen. After that it always renders the underlying
/// [child] — even when the subscription is expired / pending / inactive.
///
/// Write actions are blocked elsewhere via [PermissionGuard] reading
/// `subscriptionProvider.isReadOnly`. This component is only responsible
/// for the loading state and the persistent read-only banner that sits
/// above the page content. Mobile is online-only so there is no offline
/// state to gate on.
class MobileSubscriptionGuard extends StatelessWidget {
  const MobileSubscriptionGuard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // TrialGate wraps EVERY branch (kept mounted across the read-only swap) so
    // its countdown + auto-logout watcher keeps running the instant the trial
    // lapses. It's a no-op (renders child as-is) when there's no active trial.
    return TrialGate(
      child: Consumer<SubscriptionProvider>(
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

          // Plan does not include the mobile app → block the app (BUG-05).
          if (sub.isMobileAppBlocked) return const _MobileAppBlockedScreen();

          if (!sub.isReadOnly) return child;

          return _ReadOnlyShell(child: child);
        },
      ),
    );
  }
}

/// Full-screen block shown on mobile when the active plan does not include
/// the mobile app (e.g. Basic). The user must upgrade (Pro/Enterprise) or
/// use the desktop app.
class _MobileAppBlockedScreen extends StatelessWidget {
  const _MobileAppBlockedScreen();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final isOwner = user.currentUser?.role == 'owner';
    return Scaffold(
      backgroundColor: DsColors.surface1,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(DsSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.phonelink_lock_outlined,
                    size: 64, color: DsColors.gold500),
                const SizedBox(height: DsSpacing.lg),
                Text('Mobile app not included',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: DsSpacing.sm),
                const Text(
                  'Your current plan does not include the mobile app. '
                  'Upgrade to Pro or Enterprise to use Jewellery Manager on '
                  'mobile, or continue on the desktop app.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: DsSpacing.xl),
                if (isOwner)
                  AppButton.primary(
                    label: 'View plans',
                    // Go to the PRICING screen, which is the only billing route
                    // NOT wrapped by this guard. Routing to the management
                    // screen would be re-intercepted here and just re-show this
                    // same blocked screen (a dead end).
                    onPressed: () => Navigator.of(context)
                        .pushNamed(AppRoutes.pricingPlansScreen),
                  ),
                const SizedBox(height: DsSpacing.sm),
                AppButton.ghost(
                  label: 'Log out',
                  onPressed: () async {
                    await context.read<UserProvider>().logout();
                    if (context.mounted) {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                          AppRoutes.login, (r) => false);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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

    return Material(
      color: DsColors.surface1,
      child: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MobileReadOnlyBanner(
              reason: reason,
              label: sub.readOnlyLabel,
              isOwner: isOwner,
              onRenew: () {
                Navigator.of(context).pushNamed(
                  AppRoutes.subscriptionManagementScreen,
                );
              },
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _MobileReadOnlyBanner extends StatelessWidget {
  const _MobileReadOnlyBanner({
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
    return Container(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.md,
        DsSpacing.sm,
        DsSpacing.md,
        DsSpacing.sm,
      ),
      decoration: const BoxDecoration(
        color: DsColors.warningSoft,
        border: Border(
          bottom: BorderSide(color: DsColors.warning, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: DsColors.warning.withValues(alpha: .18),
              borderRadius: DsRadius.smR,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.lock_clock_rounded,
              size: 14,
              color: DsColors.warning,
            ),
          ),
          const SizedBox(width: DsSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Read-only · $label',
                  style: DsType.smallStrong(color: DsColors.warning).copyWith(
                    color: const Color(0xFF6E4912),
                  ),
                ),
                Text(
                  reason,
                  style: DsType.small(color: DsColors.warning).copyWith(
                    color: const Color(0xFF6E4912),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: DsSpacing.sm),
          if (isOwner)
            AppButton.primary(
              label: 'Renew',
              icon: Icons.workspace_premium_rounded,
              size: AppButtonSize.sm,
              onPressed: onRenew,
            ),
        ],
      ),
    );
  }
}
