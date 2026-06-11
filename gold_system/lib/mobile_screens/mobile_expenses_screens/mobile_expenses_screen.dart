import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/expense_model.dart';
import '../../providers/expense_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_export_sheet.dart';
import '../widgets/mobile_filter_sheet.dart';
import '../widgets/mobile_kit.dart';
import '../widgets/mobile_screen_guide.dart';
import 'mobile_add_expense_modal.dart';
import 'mobile_edit_expense_modal.dart';

/// Modern Atelier mobile expenses list.
class MobileExpensesScreen extends StatefulWidget {
  const MobileExpensesScreen({super.key});

  @override
  State<MobileExpensesScreen> createState() => _MobileExpensesScreenState();
}

class _MobileExpensesScreenState extends State<MobileExpensesScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  MobileDateRangeFilterValue _dateRange = const MobileDateRangeFilterValue();
  String _categoryFilter = '';

  int get _activeFilterCount =>
      (_dateRange.hasRange ? 1 : 0) + (_categoryFilter.isEmpty ? 0 : 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ExpenseProvider>().loadExpenses();
    });
  }

  List<ExpenseModel> _applyLocalFilters(List<ExpenseModel> base) {
    return base.where((e) {
      if (_dateRange.hasRange) {
        final raw = e.expenseDate;
        if (raw == null) return false;
        DateTime? dt;
        try {
          dt = DateTime.parse(raw);
        } catch (_) {}
        if (dt == null) return false;
        if (dt.isBefore(_dateRange.start!)) return false;
        if (dt.isAfter(_dateRange.end!.add(const Duration(days: 1)))) {
          return false;
        }
      }
      if (_categoryFilter.isNotEmpty &&
          (e.category ?? '').toLowerCase() != _categoryFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  List<MobileFilterChoice> _categoryChoices(List<ExpenseModel> all) {
    final seen = <String>{};
    for (final e in all) {
      final c = (e.category ?? '').trim();
      if (c.isNotEmpty) seen.add(c);
    }
    final sorted = seen.toList()..sort();
    return [
      for (final c in sorted)
        MobileFilterChoice(label: c, value: c.toLowerCase()),
    ];
  }

  void _openFilterSheet(List<ExpenseModel> all) {
    MobileFilterSheet.show(
      context: context,
      dateRange: _dateRange,
      onDateRangeChanged: (r) => setState(() => _dateRange = r),
      sections: [
        MobileFilterSection(
          label: 'Category',
          icon: Icons.label_outline_rounded,
          selectedValue: _categoryFilter,
          choices: _categoryChoices(all),
          onChanged: (v) => setState(() => _categoryFilter = v),
        ),
      ],
      onApply: () => setState(() {}),
      onClear: () => setState(() {
        _dateRange = const MobileDateRangeFilterValue();
        _categoryFilter = '';
      }),
    );
  }

  void _openExportSheet(List<ExpenseModel> visible) {
    MobileExportSheet.show(
      context: context,
      title: 'expenses',
      fileName: 'expenses_${DateTime.now().millisecondsSinceEpoch}',
      headers: const ['Title', 'Category', 'Amount', 'Date'],
      rowsBuilder: () => visible
          .map((e) => [
                e.title ?? '',
                e.category ?? '',
                e.amount ?? 0,
                e.expenseDate?.split(' ').first ?? '',
              ])
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpenseProvider>();
    final expenses = _applyLocalFilters(provider.filteredExpenses);

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Expenses'),
      title: 'Expenses',
      subtitle: '${expenses.length} entries',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      actions: [
        MobileAppBarAction(
          icon: Icons.filter_alt_outlined,
          onTap: () => _openFilterSheet(provider.filteredExpenses),
          badgeCount: _activeFilterCount,
        ),
        MobileAppBarAction(
          icon: Icons.ios_share_rounded,
          onTap: () => _openExportSheet(expenses),
        ),
        MobileScreenGuide.actionFor(context, ScreenGuides.expenses),
      ],
      fab: PermissionGuard(
        module: 'Finance',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddExpenseModal(),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text('Add expense', style: DsType.bodyStrong()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              style: DsType.body(),
              onChanged: provider.setSearchQuery,
              decoration: const InputDecoration(
                hintText: 'Search expenses…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => provider.loadExpenses(),
                    child: expenses.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.account_balance_wallet_outlined,
                                title: 'No expenses yet',
                                body: 'Logged business expenses will appear '
                                    'here.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              DsSpacing.md,
                              0,
                              DsSpacing.md,
                              DsSpacing.xxl + 56,
                            ),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: expenses.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: DsSpacing.sm),
                            itemBuilder: (_, index) {
                              final e = expenses[index];
                              return _ExpenseCard(
                                expense: e,
                                onEdit: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) =>
                                      MobileEditExpenseModal(expense: e),
                                ),
                                onDelete: () =>
                                    _confirmDelete(e.id!, provider),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, ExpenseProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete expense', style: DsType.h3()),
        content: Text(
          'Are you sure? This action cannot be undone.',
          style: DsType.body(),
        ),
        actions: [
          AppButton.ghost(
            label: 'Cancel',
            onPressed: () => Navigator.pop(context),
          ),
          AppButton.danger(
            label: 'Delete',
            icon: Icons.delete_outline_rounded,
            onPressed: () async {
              Navigator.pop(context);
              await provider.deleteExpense(id);
              await provider.loadExpenses();
            },
          ),
        ],
      ),
    );
  }
}

class _ExpenseCard extends StatelessWidget {
  const _ExpenseCard({
    required this.expense,
    required this.onEdit,
    required this.onDelete,
  });
  final ExpenseModel expense;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: DsColors.danger.withValues(alpha: .14),
                  borderRadius: DsRadius.smR,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: DsColors.danger,
                  size: 18,
                ),
              ),
              const SizedBox(width: DsSpacing.sm + 2),
              Expanded(
                child: Text(
                  expense.title ?? 'No title',
                  style: DsType.bodyStrong(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                'Rs ${expense.amount?.toStringAsFixed(0) ?? "0"}',
                style: DsType.h3(color: DsColors.danger),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          Row(
            children: [
              if ((expense.category ?? '').isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: DsColors.gold500.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    expense.category!.toUpperCase(),
                    style: DsType.label(color: DsColors.gold700),
                  ),
                ),
              const Spacer(),
              const Icon(
                Icons.calendar_today_rounded,
                size: 12,
                color: DsColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Text(
                expense.expenseDate ?? '—',
                style: DsType.small(color: DsColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          const Divider(color: DsColors.divider, height: 1),
          const SizedBox(height: DsSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PermissionGuard(
                module: 'Finance',
                action: PermissionAction.update,
                child: _ActionIcon(
                  icon: Icons.edit_outlined,
                  tone: DsColors.gold700,
                  onTap: onEdit,
                ),
              ),
              const SizedBox(width: 6),
              PermissionGuard(
                module: 'Finance',
                action: PermissionAction.delete,
                child: _ActionIcon(
                  icon: Icons.delete_outline_rounded,
                  tone: DsColors.danger,
                  onTap: onDelete,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.icon,
    required this.tone,
    required this.onTap,
  });
  final IconData icon;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: tone, size: 18),
      ),
    );
  }
}
