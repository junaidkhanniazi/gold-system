import 'package:flutter/material.dart';

import '../../../design_system/tokens/tokens.dart';

/// Modern Atelier mobile finance-report card (expenses summary).
class MobileFinanceReportCard extends StatelessWidget {
  const MobileFinanceReportCard({super.key, required this.expenses});

  final double expenses;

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
              color: DsColors.danger.withValues(alpha: .14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.account_balance_wallet_outlined,
              color: DsColors.danger,
              size: 18,
            ),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FINANCE REPORT',
                  style: DsType.label(color: DsColors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text('Total expenses', style: DsType.bodyStrong()),
              ],
            ),
          ),
          Text(
            'Rs ${expenses.toStringAsFixed(0)}',
            style: DsType.h3(color: DsColors.danger),
          ),
        ],
      ),
    );
  }
}
