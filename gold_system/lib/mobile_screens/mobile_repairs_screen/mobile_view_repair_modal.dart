import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/tokens/tokens.dart';
import '../../models/repair_model.dart';
import '../../providers/customer_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Repair details" bottom sheet.
class MobileViewRepairModal extends StatelessWidget {
  const MobileViewRepairModal({super.key, required this.repair});

  final RepairModel repair;

  String _fmt(String? d) {
    if (d == null || d.isEmpty) return '—';
    final p = DateTime.tryParse(d);
    if (p == null) return '—';
    return DateFormat('dd MMM yyyy').format(p);
  }

  Color _statusTone(String? status) {
    switch (status?.toLowerCase()) {
      case 'completed':
      case 'delivered':
        return DsColors.success;
      case 'in progress':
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

    return MobileSheetShell(
      title: 'Repair details',
      subtitle: 'Logged item, charges and delivery target.',
      icon: Icons.build_outlined,
      primaryLabel: null,
      secondaryLabel: 'Close',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Group(
            title: 'Customer',
            icon: Icons.person_outline_rounded,
            children: [_Row(label: 'Name', value: customerName)],
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Piece',
            icon: Icons.inventory_2_outlined,
            children: [
              _Row(label: 'Item', value: repair.itemDescription ?? '—'),
              _Row(label: 'Weight', value: '${repair.weight ?? 0} g'),
              _Row(label: 'Problem', value: repair.problem ?? '—'),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Charges & schedule',
            icon: Icons.calendar_today_rounded,
            children: [
              _Row(
                label: 'Charges',
                value: 'Rs ${repair.charges ?? 0}',
                bold: true,
                tone: DsColors.gold700,
              ),
              _Row(label: 'Delivery', value: _fmt(repair.deliveryDate)),
              _Row(
                label: 'Status',
                value: repair.status ?? 'Pending',
                bold: true,
                tone: _statusTone(repair.status),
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
