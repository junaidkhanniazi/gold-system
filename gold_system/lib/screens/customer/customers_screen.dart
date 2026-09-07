import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../providers/customer_provider.dart';
import '../widgets/permission_guard.dart';
import 'add_customer_modal.dart';
import 'customer_ledger_screen.dart';
import 'edit_customer_modal.dart';

/// Modern Atelier Customers list screen.
///
/// Business behavior preserved 1-to-1:
/// • `CustomerProvider.init()` + `loadCustomers()` on first frame.
/// • Search uses `setSearchQuery`.
/// • Sync, add, edit, delete all use the same provider methods.
/// • Bulk CSV/PDF export uses the same ReportExportService.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _exporter = ReportExportService();
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<CustomerProvider>();
      await provider.init();
      await provider.loadCustomers();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<List<dynamic>> _toExportRows(List<CustomerModel> customers) {
    return [
      const ['Name', 'Phone', 'Credit Balance', 'Status'],
      ...customers.map((c) => [
            c.name,
            c.phone,
            c.creditBalance,
            c.isSynced == 1 ? 'Synced' : 'Pending',
          ]),
    ];
  }

  Future<void> _exportCsv(List<CustomerModel> customers) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportCSV('Customers_Report', _toExportRows(customers));
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('CSV saved · ${file.path}')),
    );
  }

  Future<void> _exportPdf(List<CustomerModel> customers) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportPDF('Customers_Report', _toExportRows(customers));
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('PDF saved · ${file.path}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomerProvider>();
    final customers = provider.filteredCustomers;
    final total = provider.customers.length;
    final unsynced = provider.customers.where((c) => c.isSynced == 0).length;
    final withBalance =
        provider.customers.where((c) => c.creditBalance > 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Customers',
          subtitle: total == 0
              ? 'No customers yet'
              : '$total customer${total == 1 ? '' : 's'}'
                  '${withBalance > 0 ? ' · $withBalance with balance' : ''}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.customers,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportCsv(customers),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportPdf(customers),
            ),
            PermissionGuard(
              module: 'Customers',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: provider.isLoading,
                onPressed: provider.isLoading
                    ? null
                    : () async {
                        await provider.syncUnsyncedCustomers();
                        await provider.loadCustomers();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Customers',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'Add customer',
                icon: Icons.person_add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddCustomerModal(),
                ),
              ),
            ),
          ],
        ),
        _SearchBar(
          controller: _searchController,
          hint: 'Search by name or phone…',
          onChanged: provider.setSearchQuery,
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<CustomerModel>(
            rows: customers,
            isLoading: provider.isLoading,
            pageSize: 25,
            initialSortColumn: 0,
            rowAccent: (c) => c.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.groups_outlined,
              title: 'No customers found',
              body: 'Try a different search, or add a new customer to start.',
            ),
            columns: [
              AppTableColumn<CustomerModel>(
                label: 'Name',
                flex: 3,
                sortBy: (c) => c.name.toLowerCase(),
                cell: (c) => _CustomerNameCell(customer: c),
              ),
              AppTableColumn<CustomerModel>(
                label: 'Phone',
                flex: 2,
                sortBy: (c) => c.phone,
                cell: (c) => Text(
                  c.phone.isEmpty ? '—' : c.phone,
                  style: c.phone.isEmpty
                      ? DsType.body(color: DsColors.textSecondary)
                      : DsType.mono(),
                ),
              ),
              AppTableColumn<CustomerModel>(
                label: 'Balance',
                width: 140,
                align: TextAlign.right,
                sortBy: (c) => c.creditBalance,
                cell: (c) {
                  final bal = c.creditBalance;
                  final color = bal > 0
                      ? DsColors.warning
                      : bal < 0
                          ? DsColors.danger
                          : DsColors.textSecondary;
                  return Text(
                    bal == 0 ? '—' : 'Rs ${bal.toStringAsFixed(0)}',
                    style: DsType.mono(weight: FontWeight.w600)
                        .copyWith(color: color),
                  );
                },
              ),
              AppTableColumn<CustomerModel>(
                label: 'Status',
                width: 110,
                cell: (c) => _SyncChip(synced: c.isSynced == 1),
              ),
              AppTableColumn<CustomerModel>(
                label: '',
                width: 110,
                align: TextAlign.right,
                cell: (c) => _CustomerActions(customer: c, provider: provider),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// SEARCH BAR
// ════════════════════════════════════════════════════════════════════════
class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded, size: 18),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// CELLS
// ════════════════════════════════════════════════════════════════════════
class _CustomerNameCell extends StatelessWidget {
  const _CustomerNameCell({required this.customer});
  final CustomerModel customer;

  @override
  Widget build(BuildContext context) {
    final initials = _initials(customer.name);
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: DsColors.gold50,
            shape: BoxShape.circle,
            border: Border.all(color: DsColors.gold100, width: 1),
          ),
          alignment: Alignment.center,
          child: Text(
            initials,
            style: DsType.smallStrong(color: DsColors.gold800),
          ),
        ),
        const SizedBox(width: DsSpacing.md),
        Expanded(
          child: Text(
            customer.name.isEmpty ? '—' : customer.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DsType.bodyStrong(),
          ),
        ),
      ],
    );
  }

  static String _initials(String name) {
    if (name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }
}

class _SyncChip extends StatelessWidget {
  const _SyncChip({required this.synced});
  final bool synced;

  @override
  Widget build(BuildContext context) {
    return AppChip(
      label: synced ? 'Synced' : 'Pending',
      tone: synced ? AppChipTone.success : AppChipTone.warning,
      dense: true,
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// ROW ACTIONS
// ════════════════════════════════════════════════════════════════════════
class _CustomerActions extends StatelessWidget {
  const _CustomerActions({required this.customer, required this.provider});

  final CustomerModel customer;
  final CustomerProvider provider;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        PermissionGuard(
          module: 'Customers',
          action: PermissionAction.read,
          child: _IconAction(
            icon: Icons.account_balance_wallet_outlined,
            tooltip: 'Open ledger',
            onTap: () => CustomerLedgerScreen.open(context, customer.id),
          ),
        ),
        PermissionGuard(
          module: 'Customers',
          action: PermissionAction.update,
          child: _IconAction(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            onTap: () => showDialog(
              context: context,
              builder: (_) => EditCustomerModal(customer: customer),
            ),
          ),
        ),
        PermissionGuard(
          module: 'Customers',
          action: PermissionAction.delete,
          child: _IconAction(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete',
            tone: DsColors.danger,
            onTap: () => _showDeleteDialog(context, customer.id!, provider),
          ),
        ),
      ],
    );
  }
}

class _IconAction extends StatefulWidget {
  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.tone,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? tone;

  @override
  State<_IconAction> createState() => _IconActionState();
}

class _IconActionState extends State<_IconAction> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isDanger = widget.tone == DsColors.danger;
    final activeColor = widget.tone ?? DsColors.ink700;
    final restColor =
        widget.tone == null ? DsColors.textSecondary : widget.tone!;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 32,
            height: 32,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              color: _hover
                  ? (isDanger ? DsColors.dangerSoft : DsColors.surface2)
                  : Colors.transparent,
              borderRadius: DsRadius.smR,
            ),
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: 17,
              color: _hover ? activeColor : restColor,
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// DELETE DIALOG
// ════════════════════════════════════════════════════════════════════════
void _showDeleteDialog(
  BuildContext context,
  int id,
  CustomerProvider provider,
) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete customer?'),
      content: const Text(
        'This will remove the customer from your records. Sales and balances linked to them will keep their reference but show as Walk-in.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: DsColors.danger,
            foregroundColor: DsColors.surface0,
          ),
          onPressed: () async {
            Navigator.pop(ctx);
            await provider.deleteCustomer(id);
            await provider.loadCustomers();
          },
          child: const Text('Delete'),
        ),
      ],
    ),
  );
}
