import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../models/plan_model.dart';
import '../../../models/subscription_model.dart';
import '../../../providers/subscription_provider.dart';
import '../../../screens/widgets/permission_guard.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import 'mobile_pricing_plans_screen.dart';
import 'mobile_subscription_usage_card.dart';

/// Modern Atelier mobile subscription management screen.
class MobileSubscriptionManagementScreen extends StatefulWidget {
  const MobileSubscriptionManagementScreen({super.key});

  @override
  State<MobileSubscriptionManagementScreen> createState() =>
      _MobileSubscriptionManagementScreenState();
}

class _MobileSubscriptionManagementScreenState
    extends State<MobileSubscriptionManagementScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<SubscriptionProvider>();
      await Future.wait([
        if (provider.plans.isEmpty) provider.fetchPlans(),
        if (provider.subscriptionHistory.isEmpty)
          provider.fetchSubscriptionHistory(),
      ]);
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<SubscriptionProvider>();
    await provider.fetchPlans(forceRefresh: true);
    await provider.fetchSubscriptionHistory(forceRefresh: true);
  }

  String _fmt(DateTime? d) {
    if (d == null) return '—';
    return DateFormat('dd MMM yyyy').format(d);
  }

  Color _statusTone(String? status) {
    switch (status) {
      case 'Active':
      case 'Grace':
        return DsColors.success;
      case 'Pending':
        return DsColors.warning;
      case 'Expired':
        return DsColors.danger;
      default:
        return DsColors.textSecondary;
    }
  }

  void _openUpgrade(PlanModel plan) {
    MobileSheetShell.show(
      context,
      isDismissible: false,
      builder: (_) => MobileUpgradePlanDialog(plan: plan),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Plan Management'),
      title: 'Subscription',
      subtitle: 'Manage your plan',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      body: Consumer<SubscriptionProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading &&
              provider.plans.isEmpty &&
              provider.subscriptionHistory.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          SubscriptionModel? currentSub;
          SubscriptionModel? pendingSub;
          final history = provider.subscriptionHistory;

          final activeList = history
              .where((s) => s.status == 'Active' || s.status == 'Grace')
              .toList();
          if (activeList.isNotEmpty) {
            currentSub = activeList.first;
          } else {
            final expiredList =
                history.where((s) => s.status == 'Expired').toList();
            if (expiredList.isNotEmpty) currentSub = expiredList.first;
          }
          final pendingList =
              history.where((s) => s.status == 'Pending').toList();
          if (pendingList.isNotEmpty) pendingSub = pendingList.first;

          return RefreshIndicator(
            color: DsColors.gold500,
            onRefresh: _refresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                DsSpacing.md,
                DsSpacing.md,
                DsSpacing.md,
                DsSpacing.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (pendingSub != null) ...[
                    _PendingAlert(planName: pendingSub.planName ?? 'Plan'),
                    const SizedBox(height: DsSpacing.md),
                  ],
                  Text(
                    'YOUR CURRENT PLAN',
                    style: DsType.label(color: DsColors.textSecondary),
                  ),
                  const SizedBox(height: DsSpacing.sm),
                  if (currentSub != null)
                    _CurrentPlanCard(
                      sub: currentSub,
                      dateText: _fmt(currentSub.endDate),
                      statusTone: _statusTone(currentSub.status),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(DsSpacing.md),
                      decoration: BoxDecoration(
                        color: DsColors.surface0,
                        borderRadius: DsRadius.mdR,
                        border: Border.all(color: DsColors.border),
                      ),
                      child: Text(
                        'No active subscription found.',
                        style:
                            DsType.body(color: DsColors.textSecondary),
                      ),
                    ),
                  if (currentSub != null) ...[
                    const SizedBox(height: DsSpacing.md),
                    MobileSubscriptionUsageCard(subscription: currentSub),
                  ],
                  const SizedBox(height: DsSpacing.xl),
                  Text('Available upgrades', style: DsType.h3()),
                  const SizedBox(height: DsSpacing.sm),
                  if (provider.isLoading && provider.plans.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: DsSpacing.md),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    for (final plan in provider.plans) ...[
                      _PlanRow(
                        plan: plan,
                        isCurrent: currentSub != null &&
                            currentSub.planId == plan.id &&
                            currentSub.status != 'Expired',
                        onUpgrade: () => _openUpgrade(plan),
                      ),
                      const SizedBox(height: DsSpacing.sm),
                    ],
                  const SizedBox(height: DsSpacing.xl),
                  Text('Subscription history', style: DsType.h3()),
                  const SizedBox(height: DsSpacing.sm),
                  if (history.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(DsSpacing.md),
                      decoration: BoxDecoration(
                        color: DsColors.surface0,
                        borderRadius: DsRadius.mdR,
                        border: Border.all(color: DsColors.border),
                      ),
                      child: Text(
                        'No history found.',
                        style:
                            DsType.body(color: DsColors.textSecondary),
                      ),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: DsColors.surface0,
                        borderRadius: DsRadius.mdR,
                        border: Border.all(color: DsColors.border),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < history.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                color: DsColors.divider,
                                height: 1,
                              ),
                            _HistoryRow(
                              sub: history[i],
                              startText: _fmt(history[i].startDate),
                              endText: _fmt(history[i].endDate),
                              statusTone:
                                  _statusTone(history[i].status),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PendingAlert extends StatelessWidget {
  const _PendingAlert({required this.planName});
  final String planName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.warning.withValues(alpha: .12),
        borderRadius: DsRadius.mdR,
        border: Border(
          left: BorderSide(color: DsColors.warning, width: 3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.access_time_rounded,
            color: DsColors.warning,
            size: 18,
          ),
          const SizedBox(width: DsSpacing.sm),
          Expanded(
            child: Text(
              'Upgrade to $planName is pending admin approval.',
              style: DsType.smallStrong(color: DsColors.warning),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentPlanCard extends StatelessWidget {
  const _CurrentPlanCard({
    required this.sub,
    required this.dateText,
    required this.statusTone,
  });
  final SubscriptionModel sub;
  final String dateText;
  final Color statusTone;

  @override
  Widget build(BuildContext context) {
    final isExpired = sub.status == 'Expired';
    return Container(
      padding: const EdgeInsets.all(DsSpacing.lg),
      decoration: BoxDecoration(
        color: isExpired
            ? DsColors.danger.withValues(alpha: .06)
            : DsColors.gold500.withValues(alpha: .1),
        borderRadius: DsRadius.lgR,
        border: Border.all(
          color: isExpired ? DsColors.danger : DsColors.gold500,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  sub.planName ?? 'Basic plan',
                  style: DsType.h3(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusTone.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  sub.status.toUpperCase(),
                  style: DsType.label(color: statusTone),
                ),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.xs),
          Text(
            isExpired
                ? 'Plan expired on $dateText'
                : 'Renewing on $dateText',
            style: DsType.small(color: DsColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({
    required this.plan,
    required this.isCurrent,
    required this.onUpgrade,
  });
  final PlanModel plan;
  final bool isCurrent;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(
          color: isCurrent ? DsColors.gold500 : DsColors.border,
          width: isCurrent ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(plan.name, style: DsType.bodyStrong()),
                const SizedBox(height: 2),
                Text(
                  'Rs ${plan.price.toStringAsFixed(0)} / ${plan.durationDays} days',
                  style: DsType.small(color: DsColors.gold700),
                ),
              ],
            ),
          ),
          if (isCurrent)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: DsColors.gold500.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'ACTIVE',
                style: DsType.label(color: DsColors.gold700),
              ),
            )
          else
            PermissionGuard(
              module: 'Settings',
              action: PermissionAction.update,
              fallback: const SizedBox(),
              child: AppButton.primary(
                label: 'Upgrade',
                size: AppButtonSize.sm,
                onPressed: onUpgrade,
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.sub,
    required this.startText,
    required this.endText,
    required this.statusTone,
  });
  final SubscriptionModel sub;
  final String startText;
  final String endText;
  final Color statusTone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.md,
        vertical: DsSpacing.sm + 2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sub.planName ?? 'Plan', style: DsType.bodyStrong()),
                const SizedBox(height: 2),
                Text(
                  '$startText – $endText',
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusTone.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              sub.status.toUpperCase(),
              style: DsType.label(color: statusTone),
            ),
          ),
        ],
      ),
    );
  }
}
