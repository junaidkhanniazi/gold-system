import 'package:flutter/material.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import 'mobile_subscription_management_screen.dart';

/// Modern Atelier mobile subscription-limit card. Shows used/allowed with
/// a progress bar; turns red and offers an upgrade CTA when limit is hit.
class MobileSubscriptionLimitCard extends StatelessWidget {
  const MobileSubscriptionLimitCard({
    super.key,
    required this.title,
    required this.used,
    required this.allowed,
  });

  final String title;
  final int used;
  final int? allowed;

  @override
  Widget build(BuildContext context) {
    final isUnlimited = allowed == null;
    final isLimitReached = !isUnlimited && used >= allowed!;
    final progress =
        isUnlimited ? 0.0 : (used / allowed!).clamp(0.0, 1.0);
    final tone = isLimitReached ? DsColors.danger : DsColors.gold600;

    return Container(
      margin: const EdgeInsets.only(bottom: DsSpacing.sm),
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: tone.withValues(alpha: .3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.bar_chart_rounded,
                size: 16,
                color: tone,
              ),
              const SizedBox(width: DsSpacing.sm),
              Expanded(
                child: Text(title, style: DsType.bodyStrong()),
              ),
              Text(
                isUnlimited ? 'Unlimited' : '$used / $allowed',
                style: DsType.smallStrong(
                  color: isLimitReached
                      ? DsColors.danger
                      : DsColors.textSecondary,
                ),
              ),
            ],
          ),
          if (!isUnlimited) ...[
            const SizedBox(height: DsSpacing.sm + 2),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: tone.withValues(alpha: .12),
                valueColor: AlwaysStoppedAnimation<Color>(tone),
              ),
            ),
          ],
          if (isLimitReached) ...[
            const SizedBox(height: DsSpacing.md),
            AppButton.danger(
              label: 'Upgrade plan',
              icon: Icons.workspace_premium_outlined,
              fullWidth: true,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const MobileSubscriptionManagementScreen(),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
