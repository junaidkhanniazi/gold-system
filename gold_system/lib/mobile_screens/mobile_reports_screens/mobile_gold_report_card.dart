import 'package:flutter/material.dart';

import '../../../design_system/tokens/tokens.dart';

/// Modern Atelier mobile gold-report card (old-gold purchases summary).
class MobileGoldReportCard extends StatelessWidget {
  const MobileGoldReportCard({super.key, required this.oldGoldPurchase});

  final double oldGoldPurchase;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DsColors.gold500.withValues(alpha: .14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.account_balance_outlined,
              color: DsColors.gold700,
              size: 18,
            ),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GOLD REPORT',
                  style: DsType.label(color: DsColors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text('Old gold purchases', style: DsType.bodyStrong()),
              ],
            ),
          ),
          Text(
            'Rs ${oldGoldPurchase.toStringAsFixed(0)}',
            style: DsType.h3(color: DsColors.gold700),
          ),
        ],
      ),
    );
  }
}
