import 'package:flutter/material.dart';

import '../../../design_system/tokens/tokens.dart';

/// Modern Atelier mobile inventory-report card.
class MobileInventoryReportCard extends StatelessWidget {
  const MobileInventoryReportCard({super.key, required this.inventoryValue});

  final double inventoryValue;

  @override
  Widget build(BuildContext context) {
    return _ReportTile(
      icon: Icons.diamond_outlined,
      tone: DsColors.gold600,
      label: 'Inventory report',
      title: 'Stock valuation',
      value: 'Rs ${inventoryValue.toStringAsFixed(0)}',
      valueTone: DsColors.success,
    );
  }
}

/// Shared mini-report row used across mobile report cards.
class _ReportTile extends StatelessWidget {
  const _ReportTile({
    required this.icon,
    required this.tone,
    required this.label,
    required this.title,
    required this.value,
    required this.valueTone,
  });
  final IconData icon;
  final Color tone;
  final String label;
  final String title;
  final String value;
  final Color valueTone;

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
              color: tone.withValues(alpha: .14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: tone, size: 18),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: DsType.label(color: DsColors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(title, style: DsType.bodyStrong()),
              ],
            ),
          ),
          Text(value, style: DsType.h3(color: valueTone)),
        ],
      ),
    );
  }
}
