import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/repair_model.dart';
import '../../providers/customer_provider.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier read-only "Repair details" dialog.
class ViewRepairModal extends StatelessWidget {
  const ViewRepairModal({super.key, required this.repair});

  final RepairModel repair;

  String _fmtDate(String? d) {
    if (d == null || d.isEmpty) return '—';
    final p = DateTime.tryParse(d);
    if (p == null) return '—';
    return DateFormat('dd MMM yyyy').format(p);
  }

  Color _statusTone(String? status) {
    switch (status) {
      case 'Completed':
      case 'Delivered':
        return DsColors.success;
      case 'In Progress':
        return DsColors.gold700;
      default:
        return DsColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final customerProvider = context.watch<CustomerProvider>();
    String customerName = '—';
    try {
      customerName = customerProvider.customers
          .firstWhere((c) => c.id == repair.customerId)
          .name;
    } catch (_) {}

    return AppDialogShell(
      title: 'Repair details',
      subtitle: 'Logged item, charges and delivery schedule.',
      icon: Icons.build_outlined,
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
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Piece',
            icon: Icons.inventory_2_outlined,
            children: [
              DetailRow(
                label: 'Item',
                value: repair.itemDescription ?? '—',
              ),
              DetailRow(label: 'Weight', value: '${repair.weight ?? 0} g'),
              DetailRow(label: 'Problem', value: repair.problem ?? '—'),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Charges & schedule',
            icon: Icons.calendar_today_rounded,
            children: [
              DetailRow(
                label: 'Charges',
                value: 'Rs ${repair.charges ?? 0}',
                valueBold: true,
                valueTone: DsColors.gold700,
              ),
              DetailRow(
                label: 'Delivery',
                value: _fmtDate(repair.deliveryDate),
              ),
              DetailRow(
                label: 'Status',
                value: repair.status ?? '—',
                valueBold: true,
                valueTone: _statusTone(repair.status),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
