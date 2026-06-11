import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/report_models.dart';
import '../../providers/category_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/exchange_provider.dart';
import '../../providers/expense_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/old_gold_provider.dart';
import '../../providers/sale_provider.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_export_sheet.dart';
import '../widgets/mobile_kit.dart';
import '../widgets/mobile_screen_guide.dart';
import 'mobile_report_computer.dart';

enum _MobileReportKind {
  salesSummary,
  salesItems,
  payments,
  oldGold,
  exchanges,
  inventoryStock,
  inventoryMovement,
  expenses,
  customerPurchases,
  customerBalances,
}

/// Mobile reports screen. Computes all 10 desktop report kinds in-memory
/// from the loaded providers (mobile is online-only — there's no local
/// SQLite to query like desktop does).
class MobileReportsScreen extends StatefulWidget {
  const MobileReportsScreen({super.key});

  @override
  State<MobileReportsScreen> createState() => _MobileReportsScreenState();
}

class _MobileReportsScreenState extends State<MobileReportsScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  _MobileReportKind _selected = _MobileReportKind.salesSummary;

  DateTime _start = DateTime.now().subtract(const Duration(days: 30));
  DateTime _end = DateTime.now();
  bool _isLoading = false;

  static final _money = NumberFormat.decimalPattern();
  static final _shortDate = DateFormat('d MMM yyyy');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    final saleProvider = context.read<SaleProvider>();
    final inventoryProvider = context.read<InventoryProvider>();
    final categoryProvider = context.read<CategoryProvider>();
    final customerProvider = context.read<CustomerProvider>();
    final expenseProvider = context.read<ExpenseProvider>();
    final exchangeProvider = context.read<ExchangeProvider>();
    final oldGoldProvider = context.read<OldGoldProvider>();

    await Future.wait([
      saleProvider.loadSales(),
      saleProvider.loadPayments(),
      inventoryProvider.loadItems(),
      inventoryProvider.loadLogs(),
      categoryProvider.loadCategories(),
      customerProvider.loadCustomers(),
      expenseProvider.loadExpenses(),
      exchangeProvider.loadExchanges(),
      oldGoldProvider.loadPurchases(),
    ]);
    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  String _label(_MobileReportKind k) {
    switch (k) {
      case _MobileReportKind.salesSummary:
        return 'Sales summary';
      case _MobileReportKind.salesItems:
        return 'Sales items';
      case _MobileReportKind.payments:
        return 'Payments';
      case _MobileReportKind.oldGold:
        return 'Old gold purchases';
      case _MobileReportKind.exchanges:
        return 'Gold exchanges';
      case _MobileReportKind.inventoryStock:
        return 'Inventory stock';
      case _MobileReportKind.inventoryMovement:
        return 'Inventory movement';
      case _MobileReportKind.expenses:
        return 'Expenses';
      case _MobileReportKind.customerPurchases:
        return 'Customer purchases';
      case _MobileReportKind.customerBalances:
        return 'Customer balances';
    }
  }

  IconData _icon(_MobileReportKind k) {
    switch (k) {
      case _MobileReportKind.salesSummary:
        return Icons.receipt_long_outlined;
      case _MobileReportKind.salesItems:
        return Icons.diamond_outlined;
      case _MobileReportKind.payments:
        return Icons.payments_outlined;
      case _MobileReportKind.oldGold:
        return Icons.workspace_premium_outlined;
      case _MobileReportKind.exchanges:
        return Icons.swap_horiz_rounded;
      case _MobileReportKind.inventoryStock:
        return Icons.inventory_2_outlined;
      case _MobileReportKind.inventoryMovement:
        return Icons.history_rounded;
      case _MobileReportKind.expenses:
        return Icons.money_off_outlined;
      case _MobileReportKind.customerPurchases:
        return Icons.person_outline_rounded;
      case _MobileReportKind.customerBalances:
        return Icons.account_balance_wallet_outlined;
    }
  }

  String _fmtDate(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    try {
      return _shortDate.format(DateTime.parse(raw));
    } catch (_) {
      return raw.split('T').first;
    }
  }

  String _money2(num v) => 'Rs ${_money.format(v.round())}';

  MobileReportComputer _computer() {
    final saleProvider = context.read<SaleProvider>();
    final inventoryProvider = context.read<InventoryProvider>();
    final categoryProvider = context.read<CategoryProvider>();
    final customerProvider = context.read<CustomerProvider>();
    final expenseProvider = context.read<ExpenseProvider>();
    final exchangeProvider = context.read<ExchangeProvider>();
    final oldGoldProvider = context.read<OldGoldProvider>();
    return MobileReportComputer(
      sales: saleProvider.sales,
      saleItems: const [], // populated below per descriptor
      payments: saleProvider.allPayments,
      oldGold: oldGoldProvider.purchases,
      exchanges: exchangeProvider.exchanges,
      inventory: inventoryProvider.items,
      inventoryLogs: inventoryProvider.logs,
      expenses: expenseProvider.expenses,
      customers: customerProvider.customers,
      categories: categoryProvider.categories,
      start: _start,
      end: _end,
    );
  }

  Future<List<List<String>>> _descriptorRows(_MobileReportKind k) async {
    final c = _computer();
    switch (k) {
      case _MobileReportKind.salesSummary:
        return c.salesSummary().map<List<String>>((e) => [
              e.invoiceNumber ?? '—',
              e.customer ?? '—',
              _money2(e.totalAmount),
              _money2(e.finalAmount),
              (e.paymentStatus ?? '—').toUpperCase(),
              _fmtDate(e.createdOn),
            ]).toList();
      case _MobileReportKind.salesItems:
        // Sales items requires per-sale line items — load on demand.
        final saleProvider = context.read<SaleProvider>();
        final salesInRange = saleProvider.sales.where((s) {
          final raw = s.createdOn;
          if (raw == null) return false;
          DateTime? dt;
          try {
            dt = DateTime.parse(raw);
          } catch (_) {}
          if (dt == null) return false;
          return !dt.isBefore(_start) &&
              dt.isBefore(_end.add(const Duration(days: 1)));
        }).toList();
        final allItems = <List<String>>[];
        for (final s in salesInRange) {
          if (s.id == null) continue;
          final lines = await saleProvider.getSaleItems(s.id!);
          for (final line in lines) {
            final inv = c.inventory.firstWhere(
              (i) => i.id == line.itemId,
              orElse: () => c.inventory.isEmpty
                  ? c.inventory.first
                  : c.inventory.first,
            );
            allItems.add([
              s.invoiceNumber ?? '—',
              inv.name ?? '—',
              (line.weight ?? 0).toStringAsFixed(2),
              _money2(line.price ?? 0),
              (line.quantity ?? 1).toString(),
              _fmtDate(s.createdOn),
            ]);
          }
        }
        return allItems;
      case _MobileReportKind.payments:
        return c.paymentsReport().map<List<String>>((e) => [
              e.invoiceNumber ?? '—',
              e.customer ?? '—',
              (e.method ?? '—').toUpperCase(),
              _money2(e.amount),
              _fmtDate(e.paymentDate),
            ]).toList();
      case _MobileReportKind.oldGold:
        return c.oldGoldReport().map<List<String>>((e) => [
              e.customer ?? '—',
              e.netWeight.toStringAsFixed(2),
              e.finalWeight.toStringAsFixed(2),
              _money2(e.rateUsed),
              _money2(e.totalPaid),
              _fmtDate(e.createdOn),
            ]).toList();
      case _MobileReportKind.exchanges:
        return c.exchangeReport().map<List<String>>((e) => [
              e.customer ?? '—',
              e.oldGoldWeight.toStringAsFixed(2),
              _money2(e.oldGoldValue),
              _money2(e.newItemPrice),
              _money2(e.balanceAmount),
              _fmtDate(e.createdOn),
            ]).toList();
      case _MobileReportKind.inventoryStock:
        return c.inventoryStock().map<List<String>>((e) => [
              e.name ?? '—',
              e.category ?? '—',
              e.purity ?? '—',
              e.netWeight.toStringAsFixed(2),
              e.quantity.toString(),
              _money2(e.stockValue),
            ]).toList();
      case _MobileReportKind.inventoryMovement:
        return c.inventoryMovement().map<List<String>>((e) => [
              e.item ?? '—',
              (e.action ?? '—').toUpperCase(),
              e.quantity.toString(),
              e.weight.toStringAsFixed(2),
              _fmtDate(e.createdOn),
            ]).toList();
      case _MobileReportKind.expenses:
        return c.expensesReport().map<List<String>>((e) => [
              e.title ?? '—',
              e.category ?? '—',
              _money2(e.amount),
              _fmtDate(e.expenseDate),
            ]).toList();
      case _MobileReportKind.customerPurchases:
        return c.customerPurchases().map<List<String>>((e) => [
              e.name ?? '—',
              e.totalPurchases.toString(),
              _money2(e.totalAmount),
              _fmtDate(e.lastPurchase),
            ]).toList();
      case _MobileReportKind.customerBalances:
        return c.customerBalances().map<List<String>>((e) => [
              e.name ?? '—',
              _money2(e.totalSales),
              _money2(e.totalPaid),
              _money2(e.remainingBalance),
            ]).toList();
    }
  }

  List<String> _columnsFor(_MobileReportKind k) {
    switch (k) {
      case _MobileReportKind.salesSummary:
        return const [
          'Invoice', 'Customer', 'Total', 'Final', 'Status', 'Date',
        ];
      case _MobileReportKind.salesItems:
        return const [
          'Invoice', 'Item', 'Weight (g)', 'Price', 'Qty', 'Date',
        ];
      case _MobileReportKind.payments:
        return const ['Invoice', 'Customer', 'Method', 'Amount', 'Date'];
      case _MobileReportKind.oldGold:
        return const [
          'Customer',
          'Net weight (g)',
          'Final weight (g)',
          'Rate',
          'Paid',
          'Date',
        ];
      case _MobileReportKind.exchanges:
        return const [
          'Customer',
          'Old wt (g)',
          'Old value',
          'New price',
          'Balance',
          'Date',
        ];
      case _MobileReportKind.inventoryStock:
        return const [
          'Item', 'Category', 'Purity', 'Weight (g)', 'Qty', 'Stock value',
        ];
      case _MobileReportKind.inventoryMovement:
        return const ['Item', 'Action', 'Qty', 'Weight (g)', 'Date'];
      case _MobileReportKind.expenses:
        return const ['Title', 'Category', 'Amount', 'Date'];
      case _MobileReportKind.customerPurchases:
        return const ['Name', 'Purchases', 'Total', 'Last sale'];
      case _MobileReportKind.customerBalances:
        return const ['Name', 'Total sales', 'Paid', 'Remaining'];
    }
  }

  Future<void> _exportCurrent() async {
    final rows = await _descriptorRows(_selected);
    if (!mounted) return;
    final label = _label(_selected);
    MobileExportSheet.show(
      context: context,
      title: label.toLowerCase(),
      fileName:
          '${label.toLowerCase().replaceAll(" ", "_")}_${DateTime.now().millisecondsSinceEpoch}',
      headers: _columnsFor(_selected),
      rowsBuilder: () => rows,
    );
  }

  Future<DateTime?> _pickDate(DateTime initial) {
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keep providers subscribed so data refreshes flow in.
    context.watch<SaleProvider>();
    context.watch<InventoryProvider>();
    context.watch<CategoryProvider>();
    context.watch<CustomerProvider>();
    context.watch<ExpenseProvider>();
    context.watch<ExchangeProvider>();
    context.watch<OldGoldProvider>();
    final computer = _computer();
    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Reports'),
      title: 'Reports',
      subtitle:
          '${_shortDate.format(_start)} → ${_shortDate.format(_end)}',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      actions: [
        MobileAppBarAction(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh',
          onTap: _isLoading ? () {} : _refresh,
        ),
        MobileAppBarAction(
          icon: Icons.ios_share_rounded,
          tooltip: 'Export',
          onTap: _exportCurrent,
        ),
        MobileScreenGuide.actionFor(context, ScreenGuides.reports),
      ],
      body: Padding(
        padding: const EdgeInsets.all(DsSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _KpiStrip(profit: computer.profit()),
            const SizedBox(height: DsSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _DateTile(
                    label: 'From',
                    date: _start,
                    onTap: () async {
                      final p = await _pickDate(_start);
                      if (p != null) setState(() => _start = p);
                    },
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _DateTile(
                    label: 'To',
                    date: _end,
                    onTap: () async {
                      final p = await _pickDate(_end);
                      if (p != null) setState(() => _end = p);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: DsColors.surface0,
                borderRadius: DsRadius.smR,
                border: Border.all(color: DsColors.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<_MobileReportKind>(
                  value: _selected,
                  isExpanded: true,
                  style: DsType.bodyStrong(),
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                  ),
                  items: [
                    for (final k in _MobileReportKind.values)
                      DropdownMenuItem(
                        value: k,
                        child: Row(
                          children: [
                            Icon(_icon(k),
                                size: 16, color: DsColors.gold700),
                            const SizedBox(width: DsSpacing.sm),
                            Text(_label(k)),
                          ],
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selected = v);
                  },
                ),
              ),
            ),
            const SizedBox(height: DsSpacing.md),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : FutureBuilder<List<List<String>>>(
                      future: _descriptorRows(_selected),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState !=
                            ConnectionState.done) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final rows = snapshot.data ?? const [];
                        return _ReportTable(
                          label: _label(_selected),
                          columns: _columnsFor(_selected),
                          rows: rows,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiStrip extends StatelessWidget {
  const _KpiStrip({required this.profit});
  final ProfitReport profit;

  String _money(num v) =>
      'Rs ${NumberFormat.decimalPattern().format(v.round())}';

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _KpiTile(
            label: 'Revenue',
            value: _money(profit.revenue),
            icon: Icons.trending_up_rounded,
            tone: DsColors.success,
          ),
        ),
        const SizedBox(width: DsSpacing.sm),
        Expanded(
          child: _KpiTile(
            label: 'Expenses',
            value: _money(profit.expenses),
            icon: Icons.money_off_outlined,
            tone: DsColors.danger,
          ),
        ),
        const SizedBox(width: DsSpacing.sm),
        Expanded(
          child: _KpiTile(
            label: 'Profit',
            value: _money(profit.profit),
            icon: Icons.account_balance_wallet_outlined,
            tone: DsColors.gold700,
          ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.tone,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.sm + 2),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: tone),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: DsType.label(color: DsColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: DsType.bodyStrong(color: tone),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ReportTable extends StatelessWidget {
  const _ReportTable({
    required this.label,
    required this.columns,
    required this.rows,
  });
  final String label;
  final List<String> columns;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: DsColors.surface0,
          borderRadius: DsRadius.mdR,
          border: Border.all(color: DsColors.border),
        ),
        child: Center(
          child: EmptyState(
            icon: Icons.table_chart_outlined,
            title: 'No ${label.toLowerCase()} in range',
            body: 'Adjust the date range or pick another report.',
          ),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      clipBehavior: Clip.hardEdge,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(DsColors.surface1),
            headingTextStyle:
                DsType.smallStrong(color: DsColors.textPrimary)
                    .copyWith(letterSpacing: 1.1),
            dataTextStyle: DsType.small(),
            columnSpacing: DsSpacing.lg,
            horizontalMargin: DsSpacing.md,
            columns: [
              for (final c in columns) DataColumn(label: Text(c)),
            ],
            rows: [
              for (final r in rows)
                DataRow(
                  cells: [for (final cell in r) DataCell(Text(cell))],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.label,
    required this.date,
    required this.onTap,
  });
  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: DsRadius.smR,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.sm + 4,
          vertical: DsSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: DsColors.surface0,
          borderRadius: DsRadius.smR,
          border: Border.all(color: DsColors.border),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 14,
              color: DsColors.gold600,
            ),
            const SizedBox(width: DsSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: DsType.label(color: DsColors.textSecondary),
                ),
                Text(
                  DateFormat('dd MMM yyyy').format(date),
                  style: DsType.bodyStrong(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
