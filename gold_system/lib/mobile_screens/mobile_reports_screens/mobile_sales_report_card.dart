import 'package:flutter/material.dart';

import '../../../design_system/tokens/tokens.dart';

/// Modern Atelier mobile sales-overview report card.
class MobileSalesReportCard extends StatelessWidget {
  const MobileSalesReportCard({
    super.key,
    required this.todaySales,
    required this.todayExchanges,
  });

  final double todaySales;
  final int todayExchanges;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sales overview', style: DsType.bodyStrong()),
          const SizedBox(height: DsSpacing.md),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.show_chart_rounded,
                  tone: DsColors.gold600,
                  label: 'Today sales',
                  value: 'Rs ${todaySales.toStringAsFixed(0)}',
                ),
              ),
              const SizedBox(width: DsSpacing.sm),
              Expanded(
                child: _Stat(
                  icon: Icons.swap_horiz_rounded,
                  tone: DsColors.gold700,
                  label: 'Exchanges',
                  value: todayExchanges.toString(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final Color tone;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.sm + 2),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .08),
        borderRadius: DsRadius.smR,
        border: Border.all(color: tone.withValues(alpha: .2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: tone, size: 18),
          const SizedBox(height: 6),
          Text(
            label.toUpperCase(),
            style: DsType.label(color: DsColors.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(value, style: DsType.bodyStrong()),
        ],
      ),
    );
  }
}
