import 'package:assan_jewel/core/gold_calc.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../providers/customer_provider.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier read-only "Old gold purchase details" dialog.
class ViewOldGoldPurchaseModal extends StatelessWidget {
  const ViewOldGoldPurchaseModal({super.key, required this.purchase});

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

    return AppDialogShell(
      title: 'Old gold purchase',
      subtitle: 'Weights, deduction and the amount paid.',
      icon: Icons.account_balance_outlined,
      maxWidth: 560,
      primaryLabel: null,
      secondaryLabel: 'Close',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DetailGroup(
            title: 'Customer',
            icon: Icons.person_outline_rounded,
            children: [
              DetailRow(label: 'Name', value: customerName),
              DetailRow(label: 'Purchased on', value: _fmt(purchase.createdOn)),
              DetailRow(
                label: 'Karat / purity',
                value: GoldCalc.purityLabel(purchase.purity ?? '22k'),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Weights',
            icon: Icons.scale_outlined,
            children: [
              DetailRow(
                label: 'Gross',
                value: '${purchase.grossWeight?.toStringAsFixed(3) ?? "0"} g',
              ),
              DetailRow(
                label: 'Stone',
                value: '${purchase.stoneWeight?.toStringAsFixed(3) ?? "0"} g',
              ),
              DetailRow(
                label: 'Net',
                value: '${purchase.netWeight?.toStringAsFixed(3) ?? "0"} g',
                valueBold: true,
              ),
              DetailRow(
                label: 'Deduction / kat',
                value:
                    '${purchase.deductionPercent?.toStringAsFixed(2) ?? "0"} %',
              ),
              DetailRow(
                label: 'Pure gold',
                value: GoldCalc.describeWeight(
                  purchase.finalWeight ?? 0,
                  purchase.weightUnit,
                ),
                valueBold: true,
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Payout',
            icon: Icons.payments_outlined,
            children: [
              DetailRow(
                label:
                    '${GoldCalc.purityLabel(purchase.purity ?? "22k")} rate (per g)',
                value: 'Rs ${purchase.rateUsed?.toStringAsFixed(0) ?? "0"}',
              ),
              DetailRow(
                label: 'Total due',
                value: 'Rs ${purchase.totalPaid?.toStringAsFixed(0) ?? "0"}',
                valueBold: true,
                valueTone: DsColors.gold700,
              ),
              DetailRow(
                label: 'Paid to customer',
                value: 'Rs ${(purchase.amountPaid ?? 0).toStringAsFixed(0)}',
              ),
              DetailRow(
                label: 'Still to pay',
                value:
                    'Rs ${(purchase.remainingAmount ?? 0).toStringAsFixed(0)}',
                valueBold: true,
                valueTone: (purchase.remainingAmount ?? 0) > 0
                    ? DsColors.warning
                    : DsColors.success,
              ),
              DetailRow(
                label: 'Status',
                value: (purchase.paymentStatus ?? 'unpaid').toUpperCase(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
