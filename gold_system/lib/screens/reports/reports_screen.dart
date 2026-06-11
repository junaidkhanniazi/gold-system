import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/report_models.dart';
import '../../providers/report_provider.dart';

/// Modern Atelier Reports & Analytics screen.
///
/// At-a-glance KPI strip up top (revenue / expenses / profit / gold movement),
/// then a date-range + report-type toolbar, then an `AppTable` with the
/// selected report. All 10 report types from `ReportProvider` are enabled.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _exporter = ReportExportService();
  static final _numberFmt = NumberFormat.decimalPattern();
  static final _shortDate = DateFormat('d MMM yyyy');

  _ReportKind _selected = _ReportKind.salesSummary;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ReportProvider>().loadAllReports();
    });
  }

  // ── Build ──────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final descriptor = _selected.descriptorFor(provider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Reports & analytics',
          subtitle:
              '${_shortDate.format(provider.startDate)} → ${_shortDate.format(provider.endDate)}',
          actions: [
            ScreenGuides.reports,
            AppButton.secondary(
              label: 'Refresh',
              icon: Icons.refresh_rounded,
              size: AppButtonSize.sm,
              isLoading: provider.isLoading,
              onPressed:
                  provider.isLoading ? null : provider.loadAllReports,
            ),
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () =>
                  _exportCsv(descriptor.label, descriptor.columns, descriptor.rows),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () =>
                  _exportPdf(descriptor.label, descriptor.columns, descriptor.rows),
            ),
          ],
        ),

        // ── KPI strip ─────────────────────────────────────────────
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: StatCard(
                  label: 'Revenue',
                  value: 'Rs ${_numberFmt.format(provider.profit.revenue.round())}',
                  icon: Icons.trending_up_rounded,
                  mono: true,
                  tone: DsColors.gold500,
                ),
              ),
              const SizedBox(width: DsSpacing.md),
              Expanded(
                child: StatCard(
                  label: 'Expenses',
                  value:
                      'Rs ${_numberFmt.format(provider.profit.expenses.round())}',
                  icon: Icons.money_off_rounded,
                  mono: true,
                ),
              ),
              const SizedBox(width: DsSpacing.md),
              Expanded(
                child: StatCard(
                  label: 'Profit',
                  value: 'Rs ${_numberFmt.format(provider.profit.profit.round())}',
                  icon: provider.profit.profit < 0
                      ? Icons.trending_down_rounded
                      : Icons.savings_rounded,
                  mono: true,
                  tone: provider.profit.profit < 0
                      ? DsColors.danger
                      : DsColors.success,
                ),
              ),
              const SizedBox(width: DsSpacing.md),
              Expanded(
                child: StatCard(
                  label: 'Gold sold',
                  value: '${provider.goldMovement.sold.toStringAsFixed(1)} g',
                  icon: Icons.shopping_bag_outlined,
                  mono: true,
                ),
              ),
              const SizedBox(width: DsSpacing.md),
              Expanded(
                child: StatCard(
                  label: 'Gold purchased',
                  value:
                      '${provider.goldMovement.purchased.toStringAsFixed(1)} g',
                  icon: Icons.workspace_premium_outlined,
                  mono: true,
                ),
              ),
              const SizedBox(width: DsSpacing.md),
              Expanded(
                child: StatCard(
                  label: 'Gold exchanged',
                  value:
                      '${provider.goldMovement.exchanged.toStringAsFixed(1)} g',
                  icon: Icons.swap_horiz_rounded,
                  mono: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: DsSpacing.xxl),

        // ── Toolbar ────────────────────────────────────────────────
        _Toolbar(
          selected: _selected,
          onSelected: (k) => setState(() => _selected = k),
          startDate: provider.startDate,
          endDate: provider.endDate,
          onDateRangeChanged: (s, e) {
            provider.setDateRange(s, e);
          },
        ),
        const SizedBox(height: DsSpacing.md),

        // ── Table ──────────────────────────────────────────────────
        Expanded(
          child: AppTable<List<dynamic>>(
            rows: descriptor.rows,
            isLoading: provider.isLoading,
            pageSize: 25,
            emptyState: EmptyState(
              icon: Icons.find_in_page_outlined,
              title: 'No data for this range',
              body:
                  'Try widening the date range or pick a different report.',
            ),
            columns: [
              for (var i = 0; i < descriptor.columns.length; i++)
                AppTableColumn<List<dynamic>>(
                  label: descriptor.columns[i],
                  flex: descriptor.columnFlexes != null &&
                          i < descriptor.columnFlexes!.length
                      ? descriptor.columnFlexes![i]
                      : 1,
                  align: descriptor.columnAlignments != null &&
                          i < descriptor.columnAlignments!.length
                      ? descriptor.columnAlignments![i]
                      : TextAlign.left,
                  cell: (row) {
                    final v = i < row.length ? row[i] : null;
                    final isNum = descriptor.columnAlignments != null &&
                        i < descriptor.columnAlignments!.length &&
                        descriptor.columnAlignments![i] == TextAlign.right;
                    return Text(
                      v?.toString() ?? '—',
                      style: isNum
                          ? DsType.mono()
                          : (i == 0
                              ? DsType.bodyStrong()
                              : DsType.body()),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Export ─────────────────────────────────────────────────────────
  Future<void> _exportCsv(
    String name,
    List<String> columns,
    List<List<dynamic>> rows,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportCSV(
      '${name.replaceAll(' ', '_')}_Report',
      [columns, ...rows],
    );
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('CSV saved · ${file.path}')),
    );
  }

  Future<void> _exportPdf(
    String name,
    List<String> columns,
    List<List<dynamic>> rows,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportPDF(
      '${name.replaceAll(' ', '_')}_Report',
      [columns, ...rows],
    );
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('PDF saved · ${file.path}')),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// TOOLBAR (report picker + date range)
// ════════════════════════════════════════════════════════════════════════
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.selected,
    required this.onSelected,
    required this.startDate,
    required this.endDate,
    required this.onDateRangeChanged,
  });

  final _ReportKind selected;
  final ValueChanged<_ReportKind> onSelected;
  final DateTime startDate;
  final DateTime endDate;
  final void Function(DateTime, DateTime) onDateRangeChanged;

  static final _fmt = DateFormat('d MMM yyyy');

  Future<void> _pickRange(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: startDate, end: endDate),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) onDateRangeChanged(picked.start, picked.end);
  }

  void _applyPreset(_DatePreset preset) {
    final now = DateTime.now();
    final DateTime start;
    switch (preset) {
      case _DatePreset.today:
        start = DateTime(now.year, now.month, now.day);
        break;
      case _DatePreset.last7Days:
        start = now.subtract(const Duration(days: 6));
        break;
      case _DatePreset.last30Days:
        start = now.subtract(const Duration(days: 29));
        break;
      case _DatePreset.thisMonth:
        start = DateTime(now.year, now.month, 1);
        break;
      case _DatePreset.thisYear:
        start = DateTime(now.year, 1, 1);
        break;
    }
    onDateRangeChanged(start, now);
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'REPORT',
                      style: DsType.label(color: DsColors.textSecondary),
                    ),
                    const SizedBox(height: DsSpacing.sm),
                    _ReportPicker(
                      selected: selected,
                      onSelected: onSelected,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: DsSpacing.xxl),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DATE RANGE',
                    style: DsType.label(color: DsColors.textSecondary),
                  ),
                  const SizedBox(height: DsSpacing.sm),
                  AppButton.secondary(
                    label:
                        '${_fmt.format(startDate)} → ${_fmt.format(endDate)}',
                    icon: Icons.calendar_today_rounded,
                    size: AppButtonSize.md,
                    onPressed: () => _pickRange(context),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          Wrap(
            spacing: DsSpacing.sm,
            runSpacing: DsSpacing.xs,
            children: [
              for (final p in _DatePreset.values)
                _PresetChip(
                  label: p.label,
                  onTap: () => _applyPreset(p),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppChip(
      label: label,
      tone: AppChipTone.neutral,
      showDot: false,
      dense: true,
      onTap: onTap,
    );
  }
}

class _ReportPicker extends StatelessWidget {
  const _ReportPicker({required this.selected, required this.onSelected});
  final _ReportKind selected;
  final ValueChanged<_ReportKind> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 280),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: DsSpacing.md),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<_ReportKind>(
          value: selected,
          isDense: true,
          isExpanded: true,
          borderRadius: DsRadius.mdR,
          icon: const Icon(
            Icons.expand_more_rounded,
            color: DsColors.textSecondary,
          ),
          style: DsType.body(),
          items: [
            for (final group in _kindGroups) ...[
              DropdownMenuItem<_ReportKind>(
                enabled: false,
                child: Padding(
                  padding: const EdgeInsets.only(top: DsSpacing.sm),
                  child: Text(
                    group.label.toUpperCase(),
                    style: DsType.label(color: DsColors.textSecondary),
                  ),
                ),
              ),
              for (final kind in group.kinds)
                DropdownMenuItem<_ReportKind>(
                  value: kind,
                  child: Row(
                    children: [
                      Icon(kind.icon, size: 14, color: DsColors.textSecondary),
                      const SizedBox(width: DsSpacing.sm),
                      Text(kind.label),
                    ],
                  ),
                ),
            ],
          ],
          onChanged: (v) {
            if (v != null) onSelected(v);
          },
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// REPORT KINDS + descriptors
// ════════════════════════════════════════════════════════════════════════
enum _ReportKind {
  // Sales group
  salesSummary,
  salesItems,
  payments,
  oldGold,
  exchanges,
  // Inventory group
  inventoryStock,
  inventoryMovement,
  // Finance group
  expenses,
  // Customers group
  customerPurchases,
  customerBalances,
}

extension _ReportKindUI on _ReportKind {
  String get label {
    switch (this) {
      case _ReportKind.salesSummary:
        return 'Sales summary';
      case _ReportKind.salesItems:
        return 'Sales items';
      case _ReportKind.payments:
        return 'Payments';
      case _ReportKind.oldGold:
        return 'Old gold purchases';
      case _ReportKind.exchanges:
        return 'Gold exchanges';
      case _ReportKind.inventoryStock:
        return 'Inventory stock';
      case _ReportKind.inventoryMovement:
        return 'Inventory movement';
      case _ReportKind.expenses:
        return 'Expenses';
      case _ReportKind.customerPurchases:
        return 'Customer purchases';
      case _ReportKind.customerBalances:
        return 'Customer balances';
    }
  }

  IconData get icon {
    switch (this) {
      case _ReportKind.salesSummary:
        return Icons.receipt_long_outlined;
      case _ReportKind.salesItems:
        return Icons.diamond_outlined;
      case _ReportKind.payments:
        return Icons.payments_outlined;
      case _ReportKind.oldGold:
        return Icons.workspace_premium_outlined;
      case _ReportKind.exchanges:
        return Icons.swap_horiz_rounded;
      case _ReportKind.inventoryStock:
        return Icons.inventory_2_outlined;
      case _ReportKind.inventoryMovement:
        return Icons.history_rounded;
      case _ReportKind.expenses:
        return Icons.money_off_outlined;
      case _ReportKind.customerPurchases:
        return Icons.person_outline_rounded;
      case _ReportKind.customerBalances:
        return Icons.account_balance_wallet_outlined;
    }
  }

  _ReportDescriptor descriptorFor(ReportProvider p) {
    final numFmt = NumberFormat.decimalPattern();
    String fmtDate(String? raw) {
      if (raw == null || raw.isEmpty) return '—';
      try {
        return DateFormat('d MMM yyyy').format(DateTime.parse(raw));
      } catch (_) {
        return raw.split('T').first;
      }
    }

    String money(num v) => 'Rs ${numFmt.format(v.round())}';

    switch (this) {
      case _ReportKind.salesSummary:
        return _ReportDescriptor(
          label: 'Sales summary',
          columns: const [
            'Invoice', 'Customer', 'Total', 'Discount', 'Final',
            'Status', 'Method', 'Date',
          ],
          columnFlexes: const [2, 3, 2, 2, 2, 2, 2, 2],
          columnAlignments: const [
            TextAlign.left, TextAlign.left,
            TextAlign.right, TextAlign.right, TextAlign.right,
            TextAlign.left, TextAlign.left, TextAlign.left,
          ],
          rows: p.salesSummary
              .map<List<dynamic>>((SalesSummaryReport e) => [
                    e.invoiceNumber ?? '—',
                    e.customer ?? '—',
                    money(e.totalAmount),
                    money(e.discount),
                    money(e.finalAmount),
                    (e.paymentStatus ?? '—').toUpperCase(),
                    (e.paymentMethod ?? '—').toUpperCase(),
                    fmtDate(e.createdOn),
                  ])
              .toList(),
        );
      case _ReportKind.salesItems:
        return _ReportDescriptor(
          label: 'Sales items',
          columns: const [
            'Invoice', 'Item', 'Category', 'Weight (g)', 'Price', 'Qty', 'Date',
          ],
          columnFlexes: const [2, 3, 2, 2, 2, 1, 2],
          columnAlignments: const [
            TextAlign.left, TextAlign.left, TextAlign.left,
            TextAlign.right, TextAlign.right, TextAlign.right,
            TextAlign.left,
          ],
          rows: p.salesItems
              .map<List<dynamic>>((SalesItemReport e) => [
                    e.invoiceNumber ?? '—',
                    e.itemName ?? '—',
                    e.category ?? '—',
                    e.weight.toStringAsFixed(2),
                    money(e.price),
                    e.quantity,
                    fmtDate(e.createdOn),
                  ])
              .toList(),
        );
      case _ReportKind.payments:
        return _ReportDescriptor(
          label: 'Payments',
          columns: const ['Invoice', 'Customer', 'Method', 'Amount', 'Date'],
          columnFlexes: const [2, 3, 2, 2, 2],
          columnAlignments: const [
            TextAlign.left, TextAlign.left, TextAlign.left,
            TextAlign.right, TextAlign.left,
          ],
          rows: p.payments
              .map<List<dynamic>>((PaymentReport e) => [
                    e.invoiceNumber ?? '—',
                    e.customer ?? '—',
                    (e.method ?? '—').toUpperCase(),
                    money(e.amount),
                    fmtDate(e.paymentDate),
                  ])
              .toList(),
        );
      case _ReportKind.oldGold:
        return _ReportDescriptor(
          label: 'Old gold purchases',
          columns: const [
            'Customer', 'Gross (g)', 'Net (g)', 'Final (g)',
            'Rate', 'Total paid', 'Date',
          ],
          columnFlexes: const [3, 2, 2, 2, 2, 2, 2],
          columnAlignments: const [
            TextAlign.left,
            TextAlign.right, TextAlign.right, TextAlign.right,
            TextAlign.right, TextAlign.right,
            TextAlign.left,
          ],
          rows: p.oldGold
              .map<List<dynamic>>((OldGoldReport e) => [
                    e.customer ?? '—',
                    e.grossWeight.toStringAsFixed(2),
                    e.netWeight.toStringAsFixed(2),
                    e.finalWeight.toStringAsFixed(2),
                    money(e.rateUsed),
                    money(e.totalPaid),
                    fmtDate(e.createdOn),
                  ])
              .toList(),
        );
      case _ReportKind.exchanges:
        return _ReportDescriptor(
          label: 'Gold exchanges',
          columns: const [
            'Customer', 'Old gold (g)', 'Old rate', 'Old value',
            'New item', 'Balance', 'Date',
          ],
          columnFlexes: const [3, 2, 2, 2, 2, 2, 2],
          columnAlignments: const [
            TextAlign.left,
            TextAlign.right, TextAlign.right, TextAlign.right,
            TextAlign.right, TextAlign.right,
            TextAlign.left,
          ],
          rows: p.exchanges
              .map<List<dynamic>>((ExchangeReport e) => [
                    e.customer ?? '—',
                    e.oldGoldWeight.toStringAsFixed(2),
                    money(e.oldGoldRate),
                    money(e.oldGoldValue),
                    money(e.newItemPrice),
                    money(e.balanceAmount),
                    fmtDate(e.createdOn),
                  ])
              .toList(),
        );
      case _ReportKind.inventoryStock:
        return _ReportDescriptor(
          label: 'Inventory stock',
          columns: const [
            'Item', 'Category', 'Purity', 'Net wt (g)',
            'Qty', 'Cost', 'Stock value',
          ],
          columnFlexes: const [3, 2, 1, 2, 1, 2, 2],
          columnAlignments: const [
            TextAlign.left, TextAlign.left, TextAlign.left,
            TextAlign.right, TextAlign.right, TextAlign.right,
            TextAlign.right,
          ],
          rows: p.inventoryStock
              .map<List<dynamic>>((InventoryStockReport e) => [
                    e.name ?? '—',
                    e.category ?? '—',
                    e.purity ?? '—',
                    e.netWeight.toStringAsFixed(2),
                    e.quantity,
                    money(e.purchasePrice),
                    money(e.stockValue),
                  ])
              .toList(),
        );
      case _ReportKind.inventoryMovement:
        return _ReportDescriptor(
          label: 'Inventory movement',
          columns: const [
            'Item', 'Action', 'Qty', 'Weight (g)', 'Ref ID', 'Date',
          ],
          columnFlexes: const [3, 2, 1, 2, 2, 2],
          columnAlignments: const [
            TextAlign.left, TextAlign.left,
            TextAlign.right, TextAlign.right,
            TextAlign.left, TextAlign.left,
          ],
          rows: p.inventoryMovement
              .map<List<dynamic>>((InventoryMovementReport e) => [
                    e.item ?? '—',
                    (e.action ?? '—').toUpperCase(),
                    e.quantity,
                    e.weight.toStringAsFixed(2),
                    e.referenceId ?? '—',
                    fmtDate(e.createdOn),
                  ])
              .toList(),
        );
      case _ReportKind.expenses:
        return _ReportDescriptor(
          label: 'Expenses',
          columns: const ['Category', 'Title', 'Amount', 'Date'],
          columnFlexes: const [2, 3, 2, 2],
          columnAlignments: const [
            TextAlign.left, TextAlign.left,
            TextAlign.right, TextAlign.left,
          ],
          rows: p.expenses
              .map<List<dynamic>>((ExpenseReport e) => [
                    e.category ?? '—',
                    e.title ?? '—',
                    money(e.amount),
                    fmtDate(e.expenseDate),
                  ])
              .toList(),
        );
      case _ReportKind.customerPurchases:
        return _ReportDescriptor(
          label: 'Customer purchases',
          columns: const ['Customer', 'Total purchases', 'Total amount', 'Last purchase'],
          columnFlexes: const [3, 2, 2, 2],
          columnAlignments: const [
            TextAlign.left, TextAlign.right, TextAlign.right, TextAlign.left,
          ],
          rows: p.customerPurchases
              .map<List<dynamic>>((CustomerPurchaseReport e) => [
                    e.name ?? '—',
                    e.totalPurchases,
                    money(e.totalAmount),
                    fmtDate(e.lastPurchase),
                  ])
              .toList(),
        );
      case _ReportKind.customerBalances:
        return _ReportDescriptor(
          label: 'Customer balances',
          columns: const [
            'Customer', 'Total sales', 'Total paid', 'Balance remaining',
          ],
          columnFlexes: const [3, 2, 2, 2],
          columnAlignments: const [
            TextAlign.left,
            TextAlign.right, TextAlign.right, TextAlign.right,
          ],
          rows: p.customerBalances
              .map<List<dynamic>>((CustomerBalanceReport e) => [
                    e.name ?? '—',
                    money(e.totalSales),
                    money(e.totalPaid),
                    money(e.remainingBalance),
                  ])
              .toList(),
        );
    }
  }
}

class _ReportDescriptor {
  const _ReportDescriptor({
    required this.label,
    required this.columns,
    required this.rows,
    this.columnFlexes,
    this.columnAlignments,
  });

  final String label;
  final List<String> columns;
  final List<List<dynamic>> rows;
  final List<int>? columnFlexes;
  final List<TextAlign>? columnAlignments;
}

class _ReportKindGroup {
  const _ReportKindGroup({required this.label, required this.kinds});
  final String label;
  final List<_ReportKind> kinds;
}

const _kindGroups = <_ReportKindGroup>[
  _ReportKindGroup(
    label: 'Sales',
    kinds: [
      _ReportKind.salesSummary,
      _ReportKind.salesItems,
      _ReportKind.payments,
      _ReportKind.oldGold,
      _ReportKind.exchanges,
    ],
  ),
  _ReportKindGroup(
    label: 'Inventory',
    kinds: [
      _ReportKind.inventoryStock,
      _ReportKind.inventoryMovement,
    ],
  ),
  _ReportKindGroup(
    label: 'Finance',
    kinds: [_ReportKind.expenses],
  ),
  _ReportKindGroup(
    label: 'Customers',
    kinds: [
      _ReportKind.customerPurchases,
      _ReportKind.customerBalances,
    ],
  ),
];

enum _DatePreset { today, last7Days, last30Days, thisMonth, thisYear }

extension _DatePresetUI on _DatePreset {
  String get label {
    switch (this) {
      case _DatePreset.today:
        return 'Today';
      case _DatePreset.last7Days:
        return 'Last 7 days';
      case _DatePreset.last30Days:
        return 'Last 30 days';
      case _DatePreset.thisMonth:
        return 'This month';
      case _DatePreset.thisYear:
        return 'This year';
    }
  }
}
