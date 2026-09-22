import 'package:assan_jewel/core/gold_calc.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/tokens/tokens.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../providers/customer_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Old gold purchase details" bottom sheet.
class MobileViewOldGoldPurchaseModal extends StatelessWidget {
  const MobileViewOldGoldPurchaseModal({super.key, required this.purchase});

  final OldGoldPurchaseModel purchase;

  String _fmt(String? d) {
    if (d == null || d.isEmpty) return '—';
    final p = DateTime.tryParse(d);
    if (p == null) return '—';
    return DateFormat('dd MMM yyyy  hh:mm a').format(p);
  }

  @override
  Widget build(BuildContext context) {
    final customerProvider = context.watch<CustomerProvider>();
    String customerName = '—';
    try {
      customerName = customerProvider.customers
          .firstWhere((c) => c.id == purchase.customerId)
          .name;
    } catch (_) {}

    return MobileSheetShell(
      title: 'Old gold purchase',
      subtitle: 'Weights, deduction and the amount paid.',
      icon: Icons.account_balance_outlined,
      primaryLabel: null,
      secondaryLabel: 'Close',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Group(
            title: 'Customer',
            icon: Icons.person_outline_rounded,
            children: [
              _Row(label: 'Name', value: customerName),
              _Row(label: 'Purchased on', value: _fmt(purchase.createdOn)),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Weights',
            icon: Icons.scale_outlined,
            children: [
              _Row(
                label: 'Gross',
                value: '${purchase.grossWeight?.toStringAsFixed(3) ?? "0"} g',
              ),
              _Row(
                label: 'Stone',
                value: '${purchase.stoneWeight?.toStringAsFixed(3) ?? "0"} g',
              ),
              _Row(
                label: 'Net',
                value: '${purchase.netWeight?.toStringAsFixed(3) ?? "0"} g',
                bold: true,
              ),
              _Row(
                label: 'Deduction / kat',
                value:
                    '${purchase.deductionPercent?.toStringAsFixed(2) ?? "0"} %',
              ),
              _Row(
                label: 'Pure gold',
                value: '${purchase.finalWeight?.toStringAsFixed(3) ?? "0"} g',
                bold: true,
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Pricing',
            icon: Icons.payments_outlined,
            children: [
              _Row(
                label:
                    '${GoldCalc.purityLabel(purchase.purity ?? "22k")} rate (per g)',
                value: 'Rs ${purchase.rateUsed?.toStringAsFixed(0) ?? "0"}',
              ),
              _Row(
                label: 'Total paid',
                value: 'Rs ${purchase.totalPaid?.toStringAsFixed(0) ?? "0"}',
                bold: true,
                tone: DsColors.gold700,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: DsColors.gold600),
              const SizedBox(width: 6),
              Text(
                title.toUpperCase(),
                style: DsType.label(color: DsColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm),
          ...children,
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    this.bold = false,
    this.tone,
  });
  final String label;
  final String value;
  final bool bold;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: DsType.label(color: DsColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: bold
                  ? DsType.bodyStrong(color: tone)
                  : DsType.body(color: tone),
            ),
          ),
        ],
      ),
    );
  }
}
