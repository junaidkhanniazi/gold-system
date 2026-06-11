import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/custom_order.dart';
import '../../providers/customer_provider.dart';
import '../../providers/karigar_provider.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier read-only "Custom order details" dialog.
class ViewCustomOrderModal extends StatelessWidget {
  const ViewCustomOrderModal({super.key, required this.order});

  final CustomOrderModel order;

  String _fmt(String? d) {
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

    return AppDialogShell(
      title: 'Custom order',
      subtitle: 'Design brief, weights, advance and assignment.',
      icon: Icons.design_services_outlined,
      maxWidth: 580,
      primaryLabel: null,
      secondaryLabel: 'Close',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DetailGroup(
            title: 'Parties',
            icon: Icons.people_outline_rounded,
            children: [
              DetailRow(label: 'Customer', value: customerName),
              DetailRow(label: 'Karigar', value: karigarName),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Design',
            icon: Icons.design_services_outlined,
            children: [
              DetailRow(label: 'Brief', value: order.designDetails ?? '—'),
              DetailRow(
                label: 'Estimated',
                value: '${order.estimatedWeight ?? 0} g',
              ),
              DetailRow(
                label: 'Actual',
                value: '${order.actualWeight ?? 0} g',
                valueBold: true,
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Schedule & payment',
            icon: Icons.calendar_today_rounded,
            children: [
              DetailRow(
                label: 'Advance',
                value: 'Rs ${order.advancePayment ?? 0}',
                valueBold: true,
                valueTone: DsColors.gold700,
              ),
              DetailRow(label: 'Delivery', value: _fmt(order.deliveryDate)),
              DetailRow(
                label: 'Status',
                value: order.status ?? '—',
                valueBold: true,
                valueTone: _statusTone(order.status),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
