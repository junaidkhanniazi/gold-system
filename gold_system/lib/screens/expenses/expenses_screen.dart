import 'package:assan_jewel/sync/sync_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/expense_model.dart';
import '../../providers/expense_provider.dart';
import '../widgets/permission_guard.dart';
import 'add_expense_modal.dart';
import 'edit_expense_modal.dart';

/// Modern Atelier Expenses list.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final _exporter = ReportExportService();
  static final _numberFmt = NumberFormat.decimalPattern();

  DateRangeValue _dateRange = DateRangeValue.all();
  String? _categoryFilter;

  int get _activeFilterCount =>
      (_dateRange.isAll ? 0 : 1) + (_categoryFilter == null ? 0 : 1);

  void _clearFilters() {
    setState(() {
      _dateRange = DateRangeValue.all();
      _categoryFilter = null;
    });
  }

  List<ExpenseModel> _applyFilters(List<ExpenseModel> rows) {
    return rows.where((e) {
      if (!_dateRange.isAll) {
        DateTime? when;
        try {
          final raw = e.expenseDate ?? e.createdOn;
          if (raw != null && raw.isNotEmpty) when = DateTime.parse(raw);
        } catch (_) {}
        if (!_dateRange.matches(when)) return false;
      }
      if (_categoryFilter != null && e.category != _categoryFilter) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final p = context.read<ExpenseProvider>();
      await p.init();
      await p.loadExpenses();
    });
  }

  List<List<dynamic>> _toExportRows(List<ExpenseModel> rows) {
    return [
      const ['Title', 'Category', 'Amount', 'Date', 'Status'],
      ...rows.map((e) => [
            e.title ?? '-',
            e.category ?? '-',
            e.amount?.toStringAsFixed(0) ?? '0',
            e.expenseDate ?? '-',
            e.isSynced == 1 ? 'Synced' : 'Pending',
          ]),
    ];
  }

  Future<void> _exportCsv(List<ExpenseModel> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportCSV('Expenses_Report', _toExportRows(rows));
    if (!mounted) return;
    messenger.showSnackBar(
        SnackBar(content: Text('CSV saved · ${file.path}')));
  }

  Future<void> _exportPdf(List<ExpenseModel> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportPDF('Expenses_Report', _toExportRows(rows));
    if (!mounted) return;
    messenger.showSnackBar(
        SnackBar(content: Text('PDF saved · ${file.path}')));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ExpenseProvider>();
    final rows = _applyFilters(p.filteredExpenses);
    final total = p.expenses.length;
    final unsynced = p.expenses.where((e) => e.isSynced == 0).length;
    final totalAmount = p.expenses.fold<double>(
      0,
      (acc, e) => acc + (e.amount ?? 0),
    );

    final categories = p.expenses
        .map((e) => (e.category ?? '').trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Expenses',
          subtitle: total == 0
              ? 'No expenses recorded yet'
              : '$total expense${total == 1 ? '' : 's'}'
                  ' · Total Rs ${_numberFmt.format(totalAmount.round())}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.expenses,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportCsv(rows),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportPdf(rows),
            ),
            PermissionGuard(
              module: 'Finance',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: p.isLoading,
                onPressed: p.isLoading
                    ? null
                    : () async {
                        // One engine for every sync (header pill and Sync page show
                        // its result); the old per-screen push could mark rows synced
                        // that never reached the other device.
                        await SyncService.syncAll(manual: true);
                        await p.loadExpenses();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Finance',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'Add expense',
                icon: Icons.add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddExpenseModal(),
                ),
              ),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search by title or category…',
          onChanged: p.setSearchQuery,
        ),
        const SizedBox(height: DsSpacing.sm),
        AppFilterBar(
          activeCount: _activeFilterCount,
          onClearAll: _clearFilters,
          filters: [
            DateRangeFilter(
              value: _dateRange,
              onChanged: (v) => setState(() => _dateRange = v),
            ),
            if (categories.isNotEmpty)
              FilterChipDropdown<String>(
                label: 'Category',
                icon: Icons.category_outlined,
                value: _categoryFilter,
                onChanged: (v) => setState(() => _categoryFilter = v),
                options: [
                  for (final c in categories)
                    FilterOption(value: c, label: c),
                ],
              ),
          ],
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<ExpenseModel>(
            rows: rows,
            isLoading: p.isLoading,
            pageSize: 25,
            rowAccent: (e) => e.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.money_off_outlined,
              title: 'No expenses match',
              body: 'Record an expense or refine your search.',
            ),
            columns: [
              AppTableColumn<ExpenseModel>(
                label: 'Title',
                flex: 3,
                sortBy: (e) => (e.title ?? '').toLowerCase(),
                cell: (e) => Text(
                  e.title ?? '—',
                  style: DsType.bodyStrong(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppTableColumn<ExpenseModel>(
                label: 'Category',
                flex: 2,
                sortBy: (e) => (e.category ?? '').toLowerCase(),
                cell: (e) {
                  final cat = (e.category ?? '').trim();
                  if (cat.isEmpty) {
                    return Text('—', style: DsType.body(color: DsColors.textSecondary));
                  }
                  return AppChip(
                    label: cat,
                    tone: AppChipTone.neutral,
                    dense: true,
                    showDot: false,
                  );
                },
              ),
              AppTableColumn<ExpenseModel>(
                label: 'Amount',
                width: 130,
                align: TextAlign.right,
                sortBy: (e) => e.amount ?? 0,
                cell: (e) => Text(
                  'Rs ${_numberFmt.format((e.amount ?? 0).round())}',
                  style: DsType.mono(weight: FontWeight.w600),
                ),
              ),
              AppTableColumn<ExpenseModel>(
                label: 'Date',
                width: 130,
                sortBy: (e) => e.expenseDate ?? '',
                cell: (e) => Text(
                  _formatDate(e.expenseDate),
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
              AppTableColumn<ExpenseModel>(
                label: 'Status',
                width: 110,
                cell: (e) => AppChip(
                  label: e.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: e.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
                ),
              ),
              AppTableColumn<ExpenseModel>(
                label: '',
                width: 110,
                align: TextAlign.right,
                cell: (e) => _Actions(expense: e, provider: p),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    try {
      final dt = DateTime.parse(raw);
      return DateFormat('d MMM yyyy').format(dt);
    } catch (_) {
      return raw.split('T').first;
    }
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.expense, required this.provider});

  final ExpenseModel expense;
  final ExpenseProvider provider;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        PermissionGuard(
          module: 'Finance',
          action: PermissionAction.update,
          child: RowIconAction(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            onTap: () => showDialog(
              context: context,
              builder: (_) => EditExpenseModal(expense: expense),
            ),
          ),
        ),
        PermissionGuard(
          module: 'Finance',
          action: PermissionAction.delete,
          child: RowIconAction(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete',
            tone: DsColors.danger,
            onTap: () async {
              final ok = await confirmDelete(
                context,
                title: 'Delete expense?',
                body: 'This will remove the expense entry permanently.',
              );
              if (ok) await provider.deleteExpense(expense.id!);
            },
          ),
        ),
      ],
    );
  }
}
