import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/subscription_provider.dart';
import '../../providers/user_provider.dart';

/// Wraps the authenticated app shell while the owner is on the 3-day free
/// trial. Responsibilities:
///  • renders a persistent countdown banner above the content (so the time
///    left is always visible, including on the dashboard), and
///  • auto-logs-out the moment the trial lapses, sending the user back to the
///    login screen — on next sign-in they're routed to the buy-plans screen.
///
/// It keys the auto-logout off [SubscriptionProvider.mustPurchase], which is
/// only true when the trial is over AND there's no usable subscription, so a
/// paying customer (or one who already bought after the trial) is never
/// affected.
class TrialGate extends StatefulWidget {
  const TrialGate({super.key, required this.child});

  final Widget child;

  @override
  State<TrialGate> createState() => _TrialGateState();
}

class _TrialGateState extends State<TrialGate> {
  Timer? _ticker;
  bool _loggingOut = false;
  int _tick = 0;

  /// Cached in [didChangeDependencies] so the periodic timer never does
  /// `context.read` after this element has been deactivated (e.g. mid-logout
  /// route tear-down), which throws "Looking up a deactivated widget's ancestor".
  SubscriptionProvider? _sub;
  UserProvider? _user;

  @override
  void initState() {
    super.initState();
    _startTicker();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sub = context.read<SubscriptionProvider>();
    _user = context.read<UserProvider>();
  }

  void _startTicker() {
    _ticker?.cancel();
    // One tick a second drives the live countdown, the clock-rollback guard,
    // and (every ~60s) a server re-validation. Cheap for non-trial users.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  Future<void> _onTick() async {
    if (!mounted || _loggingOut) return;
    final sub = _sub;
    if (sub == null) return;

    // Anti clock-rollback: advance / verify the monotonic clock high-water.
    await sub.guardClock();
    if (!mounted || _loggingOut) return;

    // Periodic server re-validation (~every 60s) so a long-open session picks
    // up trial expiry even without a re-login. Best-effort; offline is fine.
    _tick++;
    if (_tick % 60 == 0) {
      await sub.refreshTrialSilently();
      if (!mounted || _loggingOut) return;
    }

    // Trial lapsed (or clock tampered) with no plan -> force logout, once.
    if (sub.shouldForceLogoutForTrial) {
      _loggingOut = true;
      _ticker?.cancel();
      _ticker = null;
      await _logoutAndRedirect();
      return;
    }

    // Otherwise just refresh the countdown label while the trial is live.
    if (sub.isTrialActive && mounted) setState(() {});
  }

  Future<void> _logoutAndRedirect() async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final user = _user;
    if (user != null) {
      await user.logout();
    }
    if (!mounted) return;
    messenger?.showSnackBar(
      const SnackBar(
        content: Text(
          'Your free trial has ended. Please choose a plan to continue.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  @override
  void deactivate() {
    // Stop ticks while this element is off-tree (route transition / rebuild)
    // so we never touch providers from a deactivated context.
    _ticker?.cancel();
    _ticker = null;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    if (_ticker == null && !_loggingOut) _startTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubscriptionProvider>();
    if (!sub.isTrialActive) return widget.child;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.max,
      children: [
        _TrialBanner(remaining: sub.trialRemaining),
        Expanded(child: widget.child),
      ],
    );
  }
}

class _TrialBanner extends StatelessWidget {
  const _TrialBanner({required this.remaining});

  final Duration remaining;

  String get _label {
    final d = remaining.inDays;
    final h = remaining.inHours % 24;
    final m = remaining.inMinutes % 60;
    final s = remaining.inSeconds % 60;
    if (d > 0) return '${d}d ${h}h ${m}m left';
    if (h > 0) return '${h}h ${m}m ${s}s left';
    return '${m}m ${s}s left';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.xl,
          vertical: DsSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: DsColors.gold500.withValues(alpha: .12),
          border: const Border(
            bottom: BorderSide(color: DsColors.gold500, width: 1),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: DsColors.gold500.withValues(alpha: .18),
                borderRadius: DsRadius.smR,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.hourglass_bottom_rounded,
                size: 16,
                color: DsColors.gold700,
              ),
            ),
            const SizedBox(width: DsSpacing.md),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: 'Free trial · ',
                  style: DsType.small(color: DsColors.gold700),
                  children: [
                    TextSpan(
                      text: _label,
                      style: DsType.smallStrong(color: DsColors.gold700),
                    ),
                    TextSpan(
                      text: '  —  buy a plan before it ends to keep your data.',
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: DsSpacing.md),
            TextButton(
              onPressed: () => Navigator.of(context).pushNamed(
                AppRoutes.pricingPlansScreen,
              ),
              child: Text(
                'View plans',
                style: DsType.smallStrong(color: DsColors.gold700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
