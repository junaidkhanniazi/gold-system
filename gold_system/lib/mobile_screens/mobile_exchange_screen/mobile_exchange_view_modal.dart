import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/tokens/tokens.dart';
import '../../models/exchange_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/exchange_provider.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Exchange details" bottom sheet with customer
/// history.
class MobileExchangeViewModal extends StatelessWidget {
  const MobileExchangeViewModal({super.key, required this.exchange});

  final ExchangeModel exchange;

  static String _fmt(String? d) {
    if (d == null || d.isEmpty) return '—';
    final p = DateTime.tryParse(d);
    if (p == null) return '—';
    return DateFormat('dd MMM yyyy').format(p);
  }

  @override
  Widget build(BuildContext context) {
    final customerProvider = context.watch<CustomerProvider>();
    final exchangeProvider = context.watch<ExchangeProvider>();

    String customerName = '—';
    String customerPhone = '—';
    String customerAddress = '—';
    try {
      final c = customerProvider.customers
          .firstWhere((c) => c.id == exchange.customerId);
      customerName = c.name;
      customerPhone = c.phone;
      customerAddress = c.address ?? '—';
    } catch (_) {}

    final history = exchangeProvider.exchanges
        .where((e) => e.customerId == exchange.customerId)
        .toList();

    return MobileSheetShell(
      title: 'Exchange details',
      subtitle: 'Old gold valuation, new piece, and history.',
      icon: Icons.swap_horiz_rounded,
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
              _Row(label: 'Phone', value: customerPhone),
              _Row(label: 'Address', value: customerAddress),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Old gold',
            icon: Icons.account_balance_outlined,
            children: [
              _Row(
                label: 'Weight',
                value: '${exchange.oldGoldWeight ?? 0} g',
              ),
              _Row(label: 'Purity', value: exchange.oldGoldPurity ?? '—'),
              _Row(
                label: 'Gold rate',
                value: 'Rs ${exchange.oldGoldRate ?? 0}',
              ),
              _Row(
                label: 'Gold value',
                value:
                    'Rs ${exchange.oldGoldValue?.toStringAsFixed(0) ?? "0"}',
                bold: true,
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'New piece & balance',
            icon: Icons.shopping_bag_outlined,
            children: [
              _Row(
                label: 'Item price',
                value:
                    'Rs ${exchange.newItemPrice?.toStringAsFixed(0) ?? "0"}',
              ),
              _Row(
                label: 'Balance',
                value:
                    'Rs ${exchange.balanceAmount?.toStringAsFixed(0) ?? "0"}',
                bold: true,
                tone: DsColors.gold700,
              ),
            ],
          ),
          if ((exchange.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: DsSpacing.md),
            _Group(
              title: 'Notes',
              icon: Icons.notes_outlined,
              children: [
                Text(exchange.notes!, style: DsType.body()),
              ],
            ),
          ],
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Customer history',
            icon: Icons.history_rounded,
            children: [
              if (history.isEmpty)
                Text(
                  'No exchange history.',
                  style: DsType.small(color: DsColors.textSecondary),
                )
              else
                Column(
                  children: [
                    for (final h in history)
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _fmt(h.createdOn),
                                style: DsType.small(
                                    color: DsColors.textSecondary),
                              ),
                            ),
                            Text(
                              'Bal Rs ${h.balanceAmount?.toStringAsFixed(0) ?? "0"}',
                              style: DsType.smallStrong(),
                            ),
                          ],
                        ),
                      ),
                  ],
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
