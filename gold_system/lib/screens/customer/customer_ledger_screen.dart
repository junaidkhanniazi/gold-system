import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/ledger_entry.dart';
import '../../providers/custom_order_provider.dart';
import '../../providers/customer_ledger_entry_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/exchange_provider.dart';
import '../../providers/old_gold_provider.dart';
import '../../providers/repair_provider.dart';
import '../../providers/sale_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/customer_ledger_pdf_service.dart';
import '../../services/customer_ledger_service.dart';
import '../widgets/main_layout.dart';
import 'add_ledger_entry_modal.dart';

/// Customer ledger — a complete statement of account for one customer.
///
/// Pulls every movement that can pass between the shop and a customer
/// (sales, receipts, old gold bought in, exchanges, repair charges, custom
/// order advances) into one date-ordered list with a running balance,
/// filterable by period and printable as a statement.
class CustomerLedgerScreen extends StatefulWidget {
  const CustomerLedgerScreen({
    super.key,
    this.customerId,
    this.showBackButton = false,
  });

  /// Opens straight onto this customer when provided (from the Customers
  /// list). Otherwise the screen starts on its own picker.
  final int? customerId;

  /// Shows a back arrow in the header. Only used by the no-shell fallback
  /// (tests / missing [MainLayout] ancestor).
  final bool showBackButton;

  /// Opens the ledger for one customer inside the desktop shell so the
  /// sidebar stays visible. Falls back to a full-screen route only when
  /// there is no [MainLayout] ancestor (e.g. widget tests).
  static Future<void> open(BuildContext context, int? customerId) {
    if (context.findAncestorWidgetOfExactType<MainLayout>() != null) {
      MainLayout.openCustomerLedger(context, customerId);
      return Future.value();
    }
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: DsColors.surface1,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                DsSpacing.xl,
                DsSpacing.lg,
                DsSpacing.xl,
                DsSpacing.lg,
              ),
              child: CustomerLedgerScreen(
                customerId: customerId,
                showBackButton: true,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  State<CustomerLedgerScreen> createState() => _CustomerLedgerScreenState();
}

class _CustomerLedgerScreenState extends State<CustomerLedgerScreen> {
  static final _money = NumberFormat.decimalPattern();
  static final _dateFmt = DateFormat('dd MMM yyyy');

  final _exporter = ReportExportService();
  final _search = TextEditingController();
  final _ledgerService = const CustomerLedgerService();

  int? _customerId;
  DateTimeRange? _range;
  bool _loading = true;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _customerId = widget.customerId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// The ledger spans six modules, so everything it reads has to be in
  /// memory before the first balance can be computed.
  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final customers = context.read<CustomerProvider>();
    final sales = context.read<SaleProvider>();
    final oldGold = context.read<OldGoldProvider>();
    final exchanges = context.read<ExchangeProvider>();
    final repairs = context.read<RepairProvider>();
    final orders = context.read<CustomOrderProvider>();
    final settings = context.read<SettingsProvider>();
    final manual = context.read<CustomerLedgerEntryProvider>();

    await Future.wait([
      customers.loadCustomers(),
      sales.loadSales(),
      sales.loadPayments(),
      oldGold.loadPurchases(),
      exchanges.loadExchanges(),
      repairs.loadRepairs(),
      orders.loadOrders(),
      settings.loadSettings(),
      manual.loadEntries(customerId: _customerId),
    ]);

    if (!mounted) return;
    setState(() => _loading = false);
  }

  CustomerModel? get _customer {
    final list = context.read<CustomerProvider>().customers;
    for (final c in list) {
      if (c.id == _customerId) return c;
    }
    return null;
  }

  CustomerLedger _buildLedger() {
    if (_customerId == null) return CustomerLedger.empty;
    return _ledgerService.build(
      customerId: _customerId!,
      sales: context.read<SaleProvider>().sales,
      payments: context.read<SaleProvider>().allPayments,
      oldGold: context.read<OldGoldProvider>().purchases,
      exchanges: context.read<ExchangeProvider>().exchanges,
      repairs: context.read<RepairProvider>().repairs,
      customOrders: context.read<CustomOrderProvider>().orders,
      manualEntries: context.read<CustomerLedgerEntryProvider>().entries,
      from: _range?.start,
      to: _range == null
          ? null
          // Include the whole end day, not just midnight on it.
          : DateTime(
              _range!.end.year,
              _range!.end.month,
              _range!.end.day,
              23,
              59,
              59,
            ),
    );
  }

  List<LedgerEntry> _filtered(List<LedgerEntry> entries) {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return entries;
    return entries.where((e) {
      return e.description.toLowerCase().contains(q) ||
          (e.reference ?? '').toLowerCase().contains(q) ||
          e.type.label.toLowerCase().contains(q);
    }).toList();
  }

  String get _periodLabel {
    if (_range == null) return 'All transactions';
    return '${_dateFmt.format(_range!.start)} — '
        '${_dateFmt.format(_range!.end)}';
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: _range,
    );
    if (picked != null) setState(() => _range = picked);
  }

  List<List<dynamic>> _csvRows(CustomerLedger ledger) {
    return [
      ['Date', 'Type', 'Description', 'Reference', 'Debit', 'Credit', 'Balance'],
      ...ledger.entries.map((e) => [
            _dateFmt.format(e.date),
            e.type.label,
            e.description,
            e.reference ?? '',
            e.debit == 0 ? '' : e.debit.toStringAsFixed(2),
            e.credit == 0 ? '' : e.credit.toStringAsFixed(2),
            e.balance.toStringAsFixed(2),
          ]),
      [],
      ['', '', '', 'Totals', ledger.totalDebit.toStringAsFixed(2),
        ledger.totalCredit.toStringAsFixed(2),
        ledger.closingBalance.toStringAsFixed(2)],
    ];
  }

  Future<void> _exportCsv(CustomerLedger ledger) async {
    final customer = _customer;
    if (customer == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = true);
    try {
      final file = await _exporter.exportCSV(
        'Ledger_${customer.name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '_')}',
        _csvRows(ledger),
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Ledger exported · ${file.path}')),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _printStatement(CustomerLedger ledger) async {
    final customer = _customer;
    if (customer == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final settings = context.read<SettingsProvider>().settings;
    setState(() => _exporting = true);
    try {
      final bytes = await CustomerLedgerPdfService.generate(
        customer: customer,
        ledger: ledger,
        settings: settings,
        periodLabel: _periodLabel,
      );
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'Ledger_${customer.name}',
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Print failed: $e')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _sharePdf(CustomerLedger ledger) async {
    final customer = _customer;
    if (customer == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final settings = context.read<SettingsProvider>().settings;
    setState(() => _exporting = true);
    try {
      final bytes = await CustomerLedgerPdfService.generate(
        customer: customer,
        ledger: ledger,
        settings: settings,
        periodLabel: _periodLabel,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename:
            'Ledger_${customer.name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '_')}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Save failed: $e')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = context.watch<CustomerProvider>().customers;
    final ledger = _loading ? CustomerLedger.empty : _buildLedger();
    final rows = _filtered(ledger.entries);
    final customer = _customer;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Customer ledger',
          subtitle: customer == null
              ? 'Pick a customer to see their complete account'
              : '${customer.name} · $_periodLabel',
          actions: [
            if (widget.showBackButton) ...[
              AppButton.ghost(
                label: 'Back',
                icon: Icons.arrow_back_rounded,
                size: AppButtonSize.sm,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: DsSpacing.xs),
            ],
            if (customer != null) ...[
              AppButton.secondary(
                label: 'Add entry',
                icon: Icons.post_add_rounded,
                size: AppButtonSize.sm,
                onPressed: _exporting ? null : () => _addManualEntry(),
              ),
              const SizedBox(width: DsSpacing.xs),
            ],
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: (customer == null || _exporting)
                  ? null
                  : () => _exportCsv(ledger),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: (customer == null || _exporting)
                  ? null
                  : () => _sharePdf(ledger),
            ),
            AppButton.primary(
              label: 'Print statement',
              icon: Icons.print_rounded,
              size: AppButtonSize.sm,
              isLoading: _exporting,
              onPressed: (customer == null || _exporting)
                  ? null
                  : () => _printStatement(ledger),
            ),
          ],
        ),
        const SizedBox(height: DsSpacing.lg),
        _Toolbar(
          customers: customers,
          customerId: _customerId,
          onCustomerChanged: (v) async {
            setState(() => _customerId = v);
            await context
                .read<CustomerLedgerEntryProvider>()
                .loadEntries(customerId: v);
            if (mounted) setState(() {});
          },
          rangeLabel: _range == null ? 'All dates' : _periodLabel,
          onPickRange: _pickRange,
          onClearRange:
              _range == null ? null : () => setState(() => _range = null),
          searchController: _search,
          onSearchChanged: (_) => setState(() {}),
          onRefresh: _loadAll,
        ),
        const SizedBox(height: DsSpacing.lg),
        if (customer != null) ...[
          _SummaryStrip(
            ledger: ledger,
            showOpening: _range != null,
          ),
          const SizedBox(height: DsSpacing.lg),
        ],
        Expanded(
          child: _loading
              ? const AppCard(
                  padding: EdgeInsets.all(DsSpacing.lg),
                  child: SkeletonRows(rowCount: 8),
                )
              : customer == null
                  ? const AppCard(
                      child: EmptyState.inline(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'No customer selected',
                        body: 'Choose a customer above to open their full '
                            'transaction history and running balance.',
                      ),
                    )
                  : rows.isEmpty
                      ? AppCard(
                          child: EmptyState.inline(
                            icon: Icons.receipt_long_outlined,
                            title: _search.text.isEmpty
                                ? 'No transactions in this period'
                                : 'Nothing matches that search',
                            body: _search.text.isEmpty
                                ? 'Add a manual entry for prior khata, or '
                                    'record sales, payments, old gold, '
                                    'exchanges, repairs and custom order '
                                    'advances — they all appear here.'
                                : 'Try a different invoice number or '
                                    'description.',
                          ),
                        )
                      : _LedgerTable(
                          entries: rows,
                          onDeleteManual: _deleteManualEntry,
                        ),
        ),
      ],
    );
  }

  Future<void> _addManualEntry() async {
    final customerId = _customerId;
    if (customerId == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AddLedgerEntryModal(customerId: customerId),
    );
    if (ok == true && mounted) {
      await context.read<CustomerProvider>().loadCustomers();
      await _loadAll();
    }
  }

  Future<void> _deleteManualEntry(LedgerEntry entry) async {
    final id = entry.sourceId;
    if (id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete manual entry?'),
        content: Text(
          'Remove “${entry.description}” from this customer’s khata? '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final ok = await context.read<CustomerLedgerEntryProvider>().deleteEntry(
          id,
          customerId: _customerId,
        );
    if (!mounted) return;
    if (ok) {
      await context.read<CustomerProvider>().loadCustomers();
      await _loadAll();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.read<CustomerLedgerEntryProvider>().errorMessage ??
                'Delete failed.',
          ),
        ),
      );
    }
  }

  static String fmt(double v) => _money.format(v.round());
}

// ══════════════════════════════════════════════════════════════════════
//  TOOLBAR
// ══════════════════════════════════════════════════════════════════════

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.customers,
    required this.customerId,
    required this.onCustomerChanged,
    required this.rangeLabel,
    required this.onPickRange,
    required this.onClearRange,
    required this.searchController,
    required this.onSearchChanged,
    required this.onRefresh,
  });

  final List<CustomerModel> customers;
  final int? customerId;
  final ValueChanged<int?> onCustomerChanged;
  final String rangeLabel;
  final VoidCallback onPickRange;
  final VoidCallback? onClearRange;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.md),
      child: Wrap(
        spacing: DsSpacing.md,
        runSpacing: DsSpacing.md,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 300,
            child: DropdownButtonFormField<int>(
              initialValue: customerId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Customer',
                prefixIcon: Icon(Icons.person_outline_rounded, size: 18),
                isDense: true,
              ),
              items: [
                for (final c in customers)
                  if (c.id != null)
                    DropdownMenuItem<int>(
                      value: c.id,
                      child: Text(
                        c.phone.isEmpty ? c.name : '${c.name} · ${c.phone}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ],
              onChanged: onCustomerChanged,
            ),
          ),
          SizedBox(
            width: 260,
            child: TextField(
              controller: searchController,
              onChanged: onSearchChanged,
              decoration: const InputDecoration(
                hintText: 'Search invoice or description…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
                isDense: true,
              ),
            ),
          ),
          AppButton.secondary(
            label: rangeLabel,
            icon: Icons.date_range_rounded,
            size: AppButtonSize.sm,
            onPressed: onPickRange,
          ),
          if (onClearRange != null)
            AppButton.ghost(
              label: 'Clear dates',
              icon: Icons.close_rounded,
              size: AppButtonSize.sm,
              onPressed: onClearRange,
            ),
          AppButton.ghost(
            label: 'Refresh',
            icon: Icons.refresh_rounded,
            size: AppButtonSize.sm,
            onPressed: () => onRefresh(),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
//  SUMMARY
// ══════════════════════════════════════════════════════════════════════

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({
    required this.ledger,
    this.showOpening = false,
  });
  final CustomerLedger ledger;

  /// Opening balance only means something when a date filter is on — then it
  /// is "balance brought forward" from before the period. With All dates it
  /// is always 0 and confuses users, so hide it.
  final bool showOpening;

  @override
  Widget build(BuildContext context) {
    final closing = ledger.closingBalance;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showOpening) ...[
            Expanded(
              child: StatCard(
                label: 'Opening balance',
                value: _CustomerLedgerScreenState.fmt(ledger.openingBalance),
                mono: true,
                icon: Icons.history_rounded,
              ),
            ),
            const SizedBox(width: DsSpacing.lg),
          ],
          Expanded(
            child: StatCard(
              label: 'Total charged (debit)',
              value: _CustomerLedgerScreenState.fmt(ledger.totalDebit),
              mono: true,
              icon: Icons.arrow_upward_rounded,
              tone: DsColors.danger,
            ),
          ),
          const SizedBox(width: DsSpacing.lg),
          Expanded(
            child: StatCard(
              label: 'Total received (credit)',
              value: _CustomerLedgerScreenState.fmt(ledger.totalCredit),
              mono: true,
              icon: Icons.arrow_downward_rounded,
              tone: DsColors.success,
            ),
          ),
          const SizedBox(width: DsSpacing.lg),
          Expanded(
            child: StatCard(
              label: ledger.isPayable ? 'We owe customer' : 'Balance due',
              value: _CustomerLedgerScreenState.fmt(closing.abs()),
              mono: true,
              icon: Icons.account_balance_wallet_outlined,
              tone: closing > 0
                  ? DsColors.danger
                  : closing < 0
                      ? DsColors.success
                      : DsColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
//  TABLE
// ══════════════════════════════════════════════════════════════════════

class _LedgerTable extends StatelessWidget {
  const _LedgerTable({required this.entries, required this.onDeleteManual});
  final List<LedgerEntry> entries;
  final Future<void> Function(LedgerEntry entry) onDeleteManual;

  static final _dateFmt = DateFormat('dd MMM yyyy');

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.lg,
        DsSpacing.md,
        DsSpacing.lg,
        DsSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _HeaderRow(),
          const Divider(height: DsSpacing.md),
          Expanded(
            child: ListView.separated(
              itemCount: entries.length,
              separatorBuilder: (_, _) => const Divider(
                height: 1,
                color: DsColors.divider,
              ),
              itemBuilder: (_, i) => _Row(
                entry: entries[i],
                fmt: _dateFmt,
                onDelete: entries[i].type == LedgerEntryType.manual
                    ? () => onDeleteManual(entries[i])
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    Widget cell(String text, int flex, {bool right = false}) => Expanded(
          flex: flex,
          child: Text(
            text,
            textAlign: right ? TextAlign.right : TextAlign.left,
            style: DsType.label(color: DsColors.textSecondary),
          ),
        );

    return Row(
      children: [
        cell('DATE', 3),
        cell('TYPE', 3),
        cell('DESCRIPTION', 6),
        cell('REFERENCE', 3),
        cell('DEBIT', 3, right: true),
        cell('CREDIT', 3, right: true),
        cell('BALANCE', 3, right: true),
        const SizedBox(width: 36),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, required this.fmt, this.onDelete});

  final LedgerEntry entry;
  final DateFormat fmt;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isOpening = entry.type == LedgerEntryType.openingBalance;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: Text(fmt.format(entry.date), style: DsType.small()),
          ),
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Icon(_icon(entry.type), size: 14, color: _tone(entry.type)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    entry.type.label,
                    style: DsType.small(color: DsColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 6,
            child: Text(
              entry.description,
              style: isOpening ? DsType.bodyStrong() : DsType.body(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              entry.reference ?? '—',
              style: DsType.small(color: DsColors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              entry.debit == 0
                  ? '—'
                  : _CustomerLedgerScreenState.fmt(entry.debit),
              textAlign: TextAlign.right,
              style: entry.debit == 0
                  ? DsType.small(color: DsColors.textSecondary)
                  : DsType.mono(size: 13, weight: FontWeight.w600)
                      .copyWith(color: DsColors.danger),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              entry.credit == 0
                  ? '—'
                  : _CustomerLedgerScreenState.fmt(entry.credit),
              textAlign: TextAlign.right,
              style: entry.credit == 0
                  ? DsType.small(color: DsColors.textSecondary)
                  : DsType.mono(size: 13, weight: FontWeight.w600)
                      .copyWith(color: DsColors.success),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              '${entry.balance < 0 ? '−' : ''}'
              '${_CustomerLedgerScreenState.fmt(entry.balance.abs())}',
              textAlign: TextAlign.right,
              style: DsType.mono(size: 13, weight: FontWeight.w700),
            ),
          ),
          SizedBox(
            width: 36,
            child: onDelete == null
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Delete entry',
                    iconSize: 16,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: DsColors.danger,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  IconData _icon(LedgerEntryType type) => switch (type) {
        LedgerEntryType.sale => Icons.shopping_bag_rounded,
        LedgerEntryType.payment => Icons.payments_rounded,
        LedgerEntryType.oldGold => Icons.workspace_premium_rounded,
        LedgerEntryType.exchange => Icons.swap_horiz_rounded,
        LedgerEntryType.repair => Icons.build_rounded,
        LedgerEntryType.customOrder ||
        LedgerEntryType.customOrderAdvance =>
          Icons.design_services_rounded,
        LedgerEntryType.openingBalance => Icons.flag_rounded,
        LedgerEntryType.manual => Icons.edit_note_rounded,
      };

  Color _tone(LedgerEntryType type) => switch (type) {
        LedgerEntryType.payment ||
        LedgerEntryType.oldGold ||
        LedgerEntryType.customOrderAdvance =>
          DsColors.success,
        LedgerEntryType.sale ||
        LedgerEntryType.customOrder ||
        LedgerEntryType.repair ||
        LedgerEntryType.manual =>
          DsColors.gold700,
        LedgerEntryType.exchange => DsColors.gold500,
        LedgerEntryType.openingBalance => DsColors.textSecondary,
      };
}
