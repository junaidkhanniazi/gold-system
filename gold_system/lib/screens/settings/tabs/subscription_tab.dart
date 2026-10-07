import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../models/plan_model.dart';
import '../../../models/subscription_model.dart';
import '../../../providers/subscription_provider.dart';
import '../../subcriptions/pricing_plans_screen.dart';
import '../../widgets/permission_guard.dart';

/// "Subscription" tab inside the Shop Settings screen. Shows the current
/// plan, usage versus limits, available upgrades, and history.
class SubscriptionTab extends StatefulWidget {
  const SubscriptionTab({super.key});

  @override
  State<SubscriptionTab> createState() => _SubscriptionTabState();
}

class _SubscriptionTabState extends State<SubscriptionTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<SubscriptionProvider>();
      provider.fetchPlans();
      provider.fetchSubscriptionHistory();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<SubscriptionProvider>();
    await provider.fetchPlans(forceRefresh: true);
    await provider.fetchSubscriptionHistory(forceRefresh: true);
    await provider.fetchCurrentSubscription();
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubscriptionProvider>();
    final current = _resolveCurrent(sub);
    final pending = _resolvePending(sub);
    final initialLoading =
        sub.isLoading && sub.plans.isEmpty && sub.subscriptionHistory.isEmpty;

    if (initialLoading) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    // NOTE: We deliberately use SingleChildScrollView + Column instead of
    // ListView here. The inner _HistoryCard used to render an AppTable,
    // which uses `Flexible(ListView)` internally and requires a bounded-
    // height parent. ListView gives children unbounded vertical
    // constraints → AppTable's Flexible couldn't measure → infinite layout
    // pass → frozen UI. SingleChildScrollView + Column is unambiguous: all
    // children determine their own height, and _HistoryCard is now a
    // self-sized Column-of-rows that doesn't need Flexible.
    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sub.isLoading && sub.plans.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: DsSpacing.sm),
              child: LinearProgressIndicator(
                minHeight: 2,
                color: DsColors.gold500,
                backgroundColor: DsColors.gold50,
              ),
            ),
          _StatusHero(
            subscription: current,
            provider: sub,
            onRefresh: _refresh,
          ),
          const SizedBox(height: DsSpacing.lg),
          if (pending != null) ...[
            _PendingBanner(pending: pending),
            const SizedBox(height: DsSpacing.lg),
          ],
          if (current != null) ...[
            _UsageStrip(subscription: current),
            const SizedBox(height: DsSpacing.xxl),
          ],
          _SectionTitle(
            title: 'Available plans',
            subtitle: 'Pick a plan that fits your shop.',
          ),
          const SizedBox(height: DsSpacing.md),
          _PlansGrid(
            plans: sub.plans,
            current: current,
            branchSetupFee: sub.branchSetupFee,
          ),
          const SizedBox(height: DsSpacing.xxl),
          _SectionTitle(
            title: 'Subscription history',
            subtitle: 'Past and pending plan changes.',
          ),
          const SizedBox(height: DsSpacing.md),
          _HistoryCard(history: sub.subscriptionHistory),
          const SizedBox(height: DsSpacing.xxl),
        ],
      ),
    );
  }

  SubscriptionModel? _resolveCurrent(SubscriptionProvider sub) {
    final history = sub.subscriptionHistory;
    SubscriptionModel? candidate;
    for (final s in history) {
      if (s.status == 'Active' || s.status == 'Grace') {
        candidate = s;
        break;
      }
    }
    if (candidate == null) {
      for (final s in history) {
        if (s.status == 'Expired') {
          candidate = s;
          break;
        }
      }
    }
    return candidate ?? sub.currentSubscription;
  }

  SubscriptionModel? _resolvePending(SubscriptionProvider sub) {
    for (final s in sub.subscriptionHistory) {
      if (s.status == 'Pending') return s;
    }
    return null;
  }
}

// ════════════════════════════════════════════════════════════════════════
// STATUS HERO
// ════════════════════════════════════════════════════════════════════════
class _StatusHero extends StatelessWidget {
  const _StatusHero({
    required this.subscription,
    required this.provider,
    required this.onRefresh,
  });

  final SubscriptionModel? subscription;
  final SubscriptionProvider provider;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final sub = subscription;
    final isReadOnly = provider.isReadOnly;
    final days = provider.daysUntilExpiry;

    final Color tone = isReadOnly ? DsColors.warning : DsColors.gold500;
    final String statusLabel = isReadOnly ? provider.readOnlyLabel : 'Active';

    return AppCard(
      variant: AppCardVariant.inverted,
      padding: const EdgeInsets.all(DsSpacing.xxl),
      tone: tone,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [DsColors.gold400, DsColors.gold700],
              ),
              borderRadius: DsRadius.lgR,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.workspace_premium_rounded,
              size: 32,
              color: DsColors.ink900,
            ),
          ),
          const SizedBox(width: DsSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'CURRENT PLAN',
                  style: DsType.label(color: DsColors.gold400),
                ),
                const SizedBox(height: DsSpacing.xs),
                Text(
                  sub?.planName ?? 'No active plan',
                  style: DsType.display(color: DsColors.onInkHigh)
                      .copyWith(fontSize: 28),
                ),
                const SizedBox(height: DsSpacing.sm),
                Row(
                  children: [
                    AppChip(
                      label: statusLabel,
                      tone: isReadOnly
                          ? AppChipTone.warning
                          : AppChipTone.success,
                      dense: true,
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    if (sub != null)
                      Text(
                        _expiryLabel(days, sub.endDate),
                        style: DsType.small(color: DsColors.onInkMedium),
                      ),
                  ],
                ),
                if (sub != null) ...[
                  const SizedBox(height: DsSpacing.lg),
                  Wrap(
                    spacing: DsSpacing.xl,
                    runSpacing: DsSpacing.sm,
                    children: [
                      _HeroStat(
                        label: 'Price',
                        value: 'Rs ${(sub.price ?? 0).toStringAsFixed(0)}',
                      ),
                      _HeroStat(
                        label: 'Cycle',
                        value: '${sub.durationDays ?? 30} days',
                      ),
                      _HeroStat(
                        label: 'Started',
                        value: DateFormat('d MMM yyyy').format(sub.startDate),
                      ),
                      _HeroStat(
                        label: 'Backup',
                        value: sub.hasOnlineBackup ? 'Cloud' : 'Local',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: DsSpacing.lg),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AppButton.primary(
                label: isReadOnly ? 'Renew now' : 'Manage',
                icon: isReadOnly
                    ? Icons.refresh_rounded
                    : Icons.settings_outlined,
                size: AppButtonSize.md,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PricingPlansScreen(),
                  ),
                ),
              ),
              const SizedBox(height: DsSpacing.sm),
              AppButton.ghost(
                label: 'Refresh',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: provider.isLoading,
                onPressed: onRefresh,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _expiryLabel(int? days, DateTime endDate) {
    final fmt = DateFormat('d MMM yyyy').format(endDate);
    if (days == null) return 'Ends $fmt';
    if (days < 0) return 'Expired $fmt';
    if (days == 0) return 'Ends today · $fmt';
    if (days == 1) return 'Ends tomorrow · $fmt';
    if (days <= 7) return 'Ends in $days days · $fmt';
    return 'Ends $fmt';
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: DsType.label(color: DsColors.onInkLow)
              .copyWith(fontSize: 10),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: DsType.bodyStrong(color: DsColors.onInkHigh),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// PENDING BANNER
// ════════════════════════════════════════════════════════════════════════
class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.pending});
  final SubscriptionModel pending;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      variant: AppCardVariant.outlined,
      tone: DsColors.info,
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: DsColors.infoSoft,
              borderRadius: DsRadius.smR,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.hourglass_top_rounded,
              size: 18,
              color: DsColors.info,
            ),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${pending.planName ?? 'A plan'} is pending approval',
                  style: DsType.bodyStrong(),
                ),
                const SizedBox(height: 2),
                Text(
                  "We've received your request — we'll switch you over as soon as the team verifies it.",
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// USAGE STRIP
// ════════════════════════════════════════════════════════════════════════
/// Compact plan-summary strip — plan name, expiry date, days-left pill,
/// and an "online backup" hint when the plan includes it. Quota meters
/// were removed when the per-resource plan limits were dropped because
/// they were never enforced anywhere.
class _UsageStrip extends StatelessWidget {
  const _UsageStrip({required this.subscription});
  final SubscriptionModel subscription;

  @override
  Widget build(BuildContext context) {
    final daysLeft = subscription.endDate.difference(DateTime.now()).inDays;
    final isExpired = daysLeft < 0;
    final isExpiringSoon = !isExpired && daysLeft <= 7;
    final tone = isExpired
        ? DsColors.danger
        : isExpiringSoon
            ? DsColors.warning
            : DsColors.success;
    final label = isExpired
        ? 'Expired'
        : isExpiringSoon
            ? '$daysLeft day${daysLeft == 1 ? "" : "s"} left'
            : '$daysLeft days left';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: DsColors.gold500.withValues(alpha: .14),
                  borderRadius: DsRadius.smR,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.event_available_outlined,
                  size: 18,
                  color: DsColors.gold700,
                ),
              ),
              const SizedBox(width: DsSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Subscription', style: DsType.h3()),
                    const SizedBox(height: 2),
                    Text(
                      'Plan + renewal at a glance.',
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.lg),
          Container(
            padding: const EdgeInsets.all(DsSpacing.md),
            decoration: BoxDecoration(
              color: tone.withValues(alpha: .10),
              borderRadius: DsRadius.mdR,
              border: Border.all(color: tone.withValues(alpha: .35)),
            ),
            child: Row(
              children: [
                Icon(
                  isExpired
                      ? Icons.error_outline_rounded
                      : Icons.event_available_outlined,
                  color: tone,
                  size: 20,
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        subscription.planName ?? 'Current plan',
                        style: DsType.bodyStrong(),
                      ),
                      Text(
                        'Expires '
                        '${DateFormat('dd MMM yyyy').format(subscription.endDate)}',
                        style: DsType.small(color: DsColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DsSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    label,
                    style:
                        DsType.label(color: tone).copyWith(letterSpacing: 1.1),
                  ),
                ),
              ],
            ),
          ),
          if (subscription.hasOnlineBackup) ...[
            const SizedBox(height: DsSpacing.sm),
            Row(
              children: [
                const Icon(
                  Icons.cloud_done_outlined,
                  size: 14,
                  color: DsColors.gold700,
                ),
                const SizedBox(width: DsSpacing.xs + 2),
                Text(
                  'Online backup included',
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// PLANS GRID
// ════════════════════════════════════════════════════════════════════════
class _PlansGrid extends StatelessWidget {
  const _PlansGrid({
    required this.plans,
    required this.current,
    required this.branchSetupFee,
  });

  final List<PlanModel> plans;
  final SubscriptionModel? current;
  final double branchSetupFee;

  @override
  Widget build(BuildContext context) {
    if (plans.isEmpty) {
      return const EmptyState(
        icon: Icons.workspace_premium_outlined,
        title: 'No plans available',
        body: 'Plans will appear here once the team publishes them.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 880;
        if (isWide) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < plans.length; i++) ...[
                  if (i > 0) const SizedBox(width: DsSpacing.lg),
                  Expanded(
                    child: _PlanCard(
                      plan: plans[i],
                      isCurrent: _isCurrent(plans[i], current),
                      branchSetupFee: branchSetupFee,
                    ),
                  ),
                ],
              ],
            ),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < plans.length; i++) ...[
              if (i > 0) const SizedBox(height: DsSpacing.lg),
              _PlanCard(
                plan: plans[i],
                isCurrent: _isCurrent(plans[i], current),
                branchSetupFee: branchSetupFee,
              ),
            ],
          ],
        );
      },
    );
  }

  bool _isCurrent(PlanModel plan, SubscriptionModel? current) {
    if (current == null) return false;
    final isActive = current.status == 'Active' || current.status == 'Grace';
    return isActive && current.planId == plan.id;
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.isCurrent,
    this.branchSetupFee = 0,
  });

  final PlanModel plan;
  final bool isCurrent;
  final double branchSetupFee;

  /// What the struck-through price saves the customer, or 0 when the admin set
  /// no compare-at price (or set one at or below the live price).
  double get _savings {
    final was = plan.compareAtPrice;
    if (was == null || was <= plan.price) return 0;
    return was - plan.price;
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      variant: isCurrent ? AppCardVariant.elevated : AppCardVariant.outlined,
      tone: isCurrent ? DsColors.gold500 : null,
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.name,
                  style: DsType.h3(),
                ),
              ),
              if (isCurrent)
                AppChip(
                  label: 'Current',
                  tone: AppChipTone.gold,
                  showDot: false,
                  dense: true,
                ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm),
          if (_savings > 0) ...[
            Row(
              children: [
                Text(
                  'Rs ${plan.compareAtPrice!.toStringAsFixed(0)}',
                  style: DsType.small(color: DsColors.textSecondary).copyWith(
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                AppChip(
                  label: 'Save Rs ${_savings.toStringAsFixed(0)}',
                  tone: AppChipTone.gold,
                  showDot: false,
                  dense: true,
                ),
              ],
            ),
            const SizedBox(height: 2),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Rs ${plan.price.toStringAsFixed(0)}',
                style: DsType.display().copyWith(
                  fontSize: 28,
                  color: DsColors.ink900,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '/ ${plan.durationDays} days',
                style: DsType.small(color: DsColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.lg),
          _Feature(
            icon: Icons.desktop_windows_rounded,
            label: 'Offline-first desktop POS',
            tone: AppChipTone.success,
          ),
          const SizedBox(height: DsSpacing.sm),
          _Feature(
            icon: Icons.phone_iphone_rounded,
            label: plan.hasMobileApp
                ? 'Online mobile app'
                : 'Online mobile app (desktop only)',
            tone: plan.hasMobileApp ? AppChipTone.success : AppChipTone.neutral,
          ),
          const SizedBox(height: DsSpacing.sm),
          _Feature(
            icon: Icons.cloud_done_rounded,
            label: plan.hasOnlineBackup
                ? 'Daily online cloud backup and sync'
                : 'Cloud backup and sync',
            tone: plan.hasOnlineBackup
                ? AppChipTone.success
                : AppChipTone.neutral,
          ),
          const SizedBox(height: DsSpacing.sm),
          _Feature(
            icon: Icons.storefront_rounded,
            label: plan.hasMultiBranch
                ? 'Main branch plus up to ${plan.maxBranches - 1} extra '
                    'branch${plan.maxBranches - 1 == 1 ? '' : 'es'}'
                : 'Single branch only',
            tone: plan.hasMultiBranch
                ? AppChipTone.success
                : AppChipTone.neutral,
          ),
          if (plan.hasMultiBranch && branchSetupFee > 0) ...[
            const SizedBox(height: DsSpacing.sm),
            _Feature(
              icon: Icons.add_circle_outline_rounded,
              label: 'Rs ${branchSetupFee.toStringAsFixed(0)} one-time setup, '
                  'charged per extra branch',
              tone: AppChipTone.neutral,
            ),
          ],
          const SizedBox(height: DsSpacing.xxl),
          if (isCurrent)
            AppButton.secondary(
              label: 'Currently active',
              icon: Icons.check_rounded,
              size: AppButtonSize.md,
              fullWidth: true,
              onPressed: null,
            )
          else
            PermissionGuard(
              module: 'Plan Management',
              action: PermissionAction.update,
              fallback: AppButton.secondary(
                label: 'Owner only',
                icon: Icons.lock_outline_rounded,
                size: AppButtonSize.md,
                fullWidth: true,
                onPressed: null,
              ),
              child: AppButton.primary(
                label: 'Choose plan',
                icon: Icons.arrow_forward_rounded,
                size: AppButtonSize.md,
                fullWidth: true,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => UpgradePlanDialog(plan: plan),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({
    required this.icon,
    required this.label,
    required this.tone,
  });
  final IconData icon;
  final String label;
  final AppChipTone tone;

  @override
  Widget build(BuildContext context) {
    final isSuccess = tone == AppChipTone.success;
    return Row(
      children: [
        Icon(
          isSuccess ? Icons.check_circle_outline_rounded : icon,
          size: 16,
          color: isSuccess ? DsColors.success : DsColors.textSecondary,
        ),
        const SizedBox(width: DsSpacing.sm),
        Expanded(
          child: Text(
            label,
            style: DsType.small(
              color: isSuccess ? DsColors.ink700 : DsColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// HISTORY
// ════════════════════════════════════════════════════════════════════════
/// Simple, self-sized history table. Renders rows directly inside a Column
/// (no inner scroll, no Flexible) so it composes safely inside any parent
/// — including the outer SingleChildScrollView of [SubscriptionTab].
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.history});
  final List<SubscriptionModel> history;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.symmetric(vertical: DsSpacing.xxl),
        child: const EmptyState.inline(
          icon: Icons.history_rounded,
          title: 'No subscription history yet',
          body: 'Past renewals and plan changes will appear here.',
        ),
      );
    }

    // Show newest first, cap at the most recent 30 entries — past that,
    // the user almost certainly wants reports, not raw history.
    final sorted = [...history]
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    final rows = sorted.take(30).toList();

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _HistoryHeader(),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: DsColors.divider),
            _HistoryRow(item: rows[i]),
          ],
          if (history.length > rows.length)
            Padding(
              padding: const EdgeInsets.all(DsSpacing.md),
              child: Text(
                'Showing the latest ${rows.length} of ${history.length} entries.',
                style: DsType.small(color: DsColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader();
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
      decoration: const BoxDecoration(
        color: DsColors.surface2,
        border: Border(
          bottom: BorderSide(color: DsColors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              'PLAN',
              style: DsType.label(color: DsColors.textSecondary),
            ),
          ),
          SizedBox(
            width: 130,
            child: Text(
              'START',
              style: DsType.label(color: DsColors.textSecondary),
            ),
          ),
          SizedBox(
            width: 130,
            child: Text(
              'END',
              style: DsType.label(color: DsColors.textSecondary),
            ),
          ),
          SizedBox(
            width: 110,
            child: Text(
              'PRICE',
              style: DsType.label(color: DsColors.textSecondary),
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: DsSpacing.lg),
          SizedBox(
            width: 100,
            child: Text(
              'STATUS',
              style: DsType.label(color: DsColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.item});
  final SubscriptionModel item;

  static final _dateFmt = DateFormat('d MMM yyyy');

  @override
  Widget build(BuildContext context) {
    final AppChipTone tone;
    switch (item.status) {
      case 'Active':
        tone = AppChipTone.success;
        break;
      case 'Pending':
        tone = AppChipTone.info;
        break;
      case 'Grace':
        tone = AppChipTone.warning;
        break;
      case 'Expired':
        tone = AppChipTone.danger;
        break;
      default:
        tone = AppChipTone.neutral;
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.lg,
        vertical: DsSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              item.planName ?? '—',
              style: DsType.bodyStrong(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 130,
            child: Text(
              _dateFmt.format(item.startDate),
              style: DsType.small(color: DsColors.textSecondary),
            ),
          ),
          SizedBox(
            width: 130,
            child: Text(
              _dateFmt.format(item.endDate),
              style: DsType.small(color: DsColors.textSecondary),
            ),
          ),
          SizedBox(
            width: 110,
            child: Text(
              'Rs ${(item.price ?? 0).toStringAsFixed(0)}',
              style: DsType.mono(),
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: DsSpacing.lg),
          SizedBox(
            width: 100,
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppChip(label: item.status, tone: tone, dense: true),
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// SECTION TITLE
// ════════════════════════════════════════════════════════════════════════
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: DsType.h2()),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(subtitle!, style: DsType.body(color: DsColors.textSecondary)),
        ],
      ],
    );
  }
}
