import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/tokens/tokens.dart';
import '../../models/custom_order.dart';
import '../../providers/customer_provider.dart';
import '../../providers/karigar_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Custom order details" bottom sheet.
class MobileViewCustomOrderModal extends StatelessWidget {
  const MobileViewCustomOrderModal({super.key, required this.order});

  final CustomOrderModel order;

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
    final karigarProvider = context.watch<KarigarProvider>();

    String customerName = '—';
    String karigarName = '—';
    try {
      customerName = customerProvider.customers
          .firstWhere((c) => c.id == order.customerId)
          .name;
    } catch (_) {}
    try {
      karigarName = karigarProvider.karigars
              .firstWhere((k) => k.id == order.karigarId)
              .name ??
          '—';
    } catch (_) {}

    return MobileSheetShell(
      title: 'Custom order',
      subtitle: 'Design brief, weights, advance and assignment.',
      icon: Icons.design_services_outlined,
      primaryLabel: null,
      secondaryLabel: 'Close',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Group(
            title: 'Parties',
            icon: Icons.people_outline_rounded,
            children: [
              _Row(label: 'Customer', value: customerName),
              _Row(label: 'Karigar', value: karigarName),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Design',
            icon: Icons.design_services_outlined,
            children: [
              _Row(label: 'Brief', value: order.designDetails ?? '—'),
              _Row(
                label: 'Estimated',
                value: '${order.estimatedWeight ?? 0} g',
              ),
              _Row(
                label: 'Actual',
                value: '${order.actualWeight ?? 0} g',
                bold: true,
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Schedule & payment',
            icon: Icons.calendar_today_rounded,
            children: [
              _Row(
                label: 'Advance',
                value: 'Rs ${order.advancePayment ?? 0}',
                bold: true,
                tone: DsColors.gold700,
              ),
              _Row(label: 'Delivery', value: _fmt(order.deliveryDate)),
              _Row(
                label: 'Status',
                value: order.status ?? 'Pending',
                bold: true,
                tone: _statusTone(order.status),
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
