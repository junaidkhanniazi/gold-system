import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/exchange_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/exchange_provider.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier read-only "Exchange details" dialog.
class ExchangeViewModal extends StatelessWidget {
  const ExchangeViewModal({super.key, required this.exchange});

  final ExchangeModel exchange;

  static String _fmt(String? d) {
    if (d == null || d.isEmpty) return '—';
    final p = DateTime.tryParse(d);
    if (p == null) return '—';
    return DateFormat('dd MMM yyyy  hh:mm a').format(p);
  }

  @override
  Widget build(BuildContext context) {
    final customerProvider = context.watch<CustomerProvider>();
    final exchangeProvider = context.watch<ExchangeProvider>();

    String customerName = '—';
    String customerPhone = '—';
    String customerAddress = '—';
    try {
      final c = customerProvider.customers.firstWhere(
        (c) => c.id == exchange.customerId,
      );
      customerName = c.name;
      customerPhone = c.phone;
      customerAddress = c.address ?? '—';
    } catch (_) {}

    final history = exchangeProvider.exchanges
        .where((e) => e.customerId == exchange.customerId)
        .toList();

    return AppDialogShell(
      title: 'Exchange details',
      subtitle:
          'Old gold valuation, new piece price, balance and prior history.',
      icon: Icons.swap_horiz_rounded,
      maxWidth: 780,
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
              DetailRow(label: 'Phone', value: customerPhone),
              DetailRow(label: 'Address', value: customerAddress),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Old gold',
            icon: Icons.account_balance_outlined,
            children: [
              DetailRow(
                label: 'Weight',
                value: '${exchange.oldGoldWeight ?? 0} g',
              ),
              DetailRow(
                label: 'Purity',
                value: exchange.oldGoldPurity ?? '—',
              ),
              DetailRow(
                label: 'Gold rate',
                value: 'Rs ${exchange.oldGoldRate ?? 0}',
              ),
              DetailRow(
                label: 'Gold value',
                value:
                    'Rs ${exchange.oldGoldValue?.toStringAsFixed(0) ?? "0"}',
                valueBold: true,
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'New piece & balance',
            icon: Icons.shopping_bag_outlined,
            children: [
              DetailRow(
                label: 'Item price',
                value:
                    'Rs ${exchange.newItemPrice?.toStringAsFixed(0) ?? "0"}',
              ),
              DetailRow(
                label: 'Balance',
                value:
                    'Rs ${exchange.balanceAmount?.toStringAsFixed(0) ?? "0"}',
                valueBold: true,
                valueTone: DsColors.gold700,
              ),
            ],
          ),
          if ((exchange.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: DsSpacing.md),
            DetailGroup(
              title: 'Notes',
              icon: Icons.notes_outlined,
              children: [
                const SizedBox(height: DsSpacing.xs),
                Text(exchange.notes!, style: DsType.body()),
              ],
            ),
          ],
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Customer exchange history',
            icon: Icons.history_rounded,
            children: [
              const SizedBox(height: DsSpacing.xs),
              if (history.isEmpty)
                Text(
                  'No exchange history.',
                  style: DsType.small(color: DsColors.textSecondary),
                )
              else
                _HistoryTable(rows: history),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryTable extends StatelessWidget {
  const _HistoryTable({required this.rows});
  final List<ExchangeModel> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: DsRadius.smR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DsSpacing.sm,
              vertical: DsSpacing.xs,
            ),
            decoration: const BoxDecoration(
              color: DsColors.surface2,
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: Row(
              children: [
                _HCell('Gold value', flex: 3),
                _HCell('New item', flex: 3),
                _HCell('Balance', flex: 3),
                _HCell('Date', flex: 4),
              ],
            ),
          ),
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DsSpacing.sm,
                vertical: DsSpacing.xs + 2,
              ),
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : const Border(
                        top: BorderSide(color: DsColors.divider, width: 1),
                      ),
              ),
              child: Row(
                children: [
                  _DCell(
                    'Rs ${rows[i].oldGoldValue?.toStringAsFixed(0) ?? "0"}',
                    flex: 3,
                  ),
                  _DCell(
                    'Rs ${rows[i].newItemPrice?.toStringAsFixed(0) ?? "0"}',
                    flex: 3,
                  ),
                  _DCell(
                    'Rs ${rows[i].balanceAmount?.toStringAsFixed(0) ?? "0"}',
                    flex: 3,
                  ),
                  _DCell(
                    ExchangeViewModal._fmt(rows[i].createdOn),
                    flex: 4,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HCell extends StatelessWidget {
  const _HCell(this.label, {required this.flex});
  final String label;
  final int flex;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(label.toUpperCase(),
          style: DsType.label(color: DsColors.textSecondary)),
    );
  }
}

class _DCell extends StatelessWidget {
  const _DCell(this.value, {required this.flex});
  final String value;
  final int flex;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(value, style: DsType.small()),
    );
  }
}
