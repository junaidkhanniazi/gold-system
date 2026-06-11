import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/subscription_model.dart';

/// Compact subscription health card for the mobile subscription screen.
/// Shows plan name, expiry date, days remaining and a colour-coded
/// status pill. Quota meters were removed when the per-resource plan
/// limits were dropped — they were never enforced anywhere.
class MobileSubscriptionUsageCard extends StatelessWidget {
  const MobileSubscriptionUsageCard({super.key, required this.subscription});
  final SubscriptionModel subscription;

  @override
  Widget build(BuildContext context) {
    final daysLeft = subscription.endDate.difference(DateTime.now()).inDays;
    final isExpired = daysLeft < 0;
    final isExpiringSoon = !isExpired && daysLeft <= 7;

    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Subscription', style: DsType.h3()),
                    Text(
                      'Plan + renewal at a glance.',
                      style:
                          DsType.small(color: DsColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          _ExpiryStrip(
            planName: subscription.planName ?? 'Current plan',
            endDate: subscription.endDate,
            daysLeft: daysLeft,
            isExpired: isExpired,
            isExpiringSoon: isExpiringSoon,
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

class _ExpiryStrip extends StatelessWidget {
  const _ExpiryStrip({
    required this.planName,
    required this.endDate,
    required this.daysLeft,
    required this.isExpired,
    required this.isExpiringSoon,
  });
  final String planName;
  final DateTime endDate;
  final int daysLeft;
  final bool isExpired;
  final bool isExpiringSoon;

  @override
  Widget build(BuildContext context) {
    final tone = isExpired
        ? DsColors.danger
        : isExpiringSoon
            ? DsColors.warning
            : DsColors.success;
    final softTone = tone.withValues(alpha: .12);
    final label = isExpired
        ? 'Expired'
        : isExpiringSoon
            ? '$daysLeft day${daysLeft == 1 ? "" : "s"} left'
            : '$daysLeft days left';
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: softTone,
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
            size: 18,
          ),
          const SizedBox(width: DsSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(planName, style: DsType.bodyStrong()),
                Text(
                  'Expires ${DateFormat('dd MMM yyyy').format(endDate)}',
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: tone.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: DsType.label(color: tone)
                  .copyWith(letterSpacing: 1.1),
            ),
          ),
        ],
      ),
    );
  }
}
