import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../core/customer_balances.dart';
import '../../models/customer_model.dart';
import '../../providers/customer_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_export_sheet.dart';
import '../widgets/mobile_kit.dart';
import '../widgets/mobile_screen_guide.dart';
import 'mobile_add_customer_modal.dart';
import 'mobile_edit_customer_modal.dart';

/// Modern Atelier mobile customers list. Searchable, refreshable list
/// of customers showing phone + credit balance, with edit / delete
/// actions (guarded).
class MobileCustomerScreens extends StatefulWidget {
  const MobileCustomerScreens({super.key});

  @override
  State<MobileCustomerScreens> createState() => _MobileCustomerScreensState();
}

enum _CustomerSort { name, phone, credit }

class _MobileCustomerScreensState extends State<MobileCustomerScreens> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  _CustomerSort _sort = _CustomerSort.name;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<CustomerProvider>();
      if (provider.customers.isEmpty) provider.loadCustomers();
      CustomerBalances.load(context);
    });
  }

  Map<int, double> _balances = const {};
  double _bal(CustomerModel c) => _balances[c.id] ?? 0;

  List<CustomerModel> _applySort(List<CustomerModel> base) {
    final list = List<CustomerModel>.from(base);
    switch (_sort) {
      case _CustomerSort.name:
        list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        break;
      case _CustomerSort.phone:
        list.sort((a, b) => a.phone.compareTo(b.phone));
        break;
      case _CustomerSort.credit:
        list.sort((a, b) => _bal(b).compareTo(_bal(a)));
        break;
    }
    return list;
  }

  String _sortLabel(_CustomerSort s) {
    switch (s) {
      case _CustomerSort.name:
        return 'Name (A→Z)';
      case _CustomerSort.phone:
        return 'Phone';
      case _CustomerSort.credit:
        return 'Credit (high→low)';
    }
  }

  void _openSortMenu() {
    showMenu<_CustomerSort>(
      context: context,
      position: const RelativeRect.fromLTRB(200, 80, 0, 0),
      items: _CustomerSort.values
          .map((s) => PopupMenuItem(
                value: s,
                child: Row(
                  children: [
                    Icon(
                      _sort == s
                          ? Icons.check_rounded
                          : Icons.circle_outlined,
                      size: 16,
                      color: _sort == s
                          ? DsColors.gold700
                          : DsColors.textSecondary,
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    Text(_sortLabel(s), style: DsType.body()),
                  ],
                ),
              ))
          .toList(),
    ).then((value) {
      if (value != null) setState(() => _sort = value);
    });
  }

  void _openExportSheet(List<CustomerModel> visible) {
    MobileExportSheet.show(
      context: context,
      title: 'customers',
      fileName: 'customers_${DateTime.now().millisecondsSinceEpoch}',
      headers: const ['Name', 'Phone', 'Email', 'Credit'],
      rowsBuilder: () => visible
          .map((c) => [c.name, c.phone, c.email ?? '', _bal(c).round()])
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomerProvider>();
    _balances = CustomerBalances.watch(context, provider.customers);
    final customers = _applySort(provider.filteredCustomers);

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Customers'),
      title: 'Customers',
      subtitle: '${customers.length} entries · ${_sortLabel(_sort)}',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      actions: [
        MobileAppBarAction(
          icon: Icons.sort_rounded,
          onTap: _openSortMenu,
        ),
        MobileAppBarAction(
          icon: Icons.ios_share_rounded,
          onTap: () => _openExportSheet(customers),
        ),
        MobileScreenGuide.actionFor(context, ScreenGuides.customers),
      ],
      fab: PermissionGuard(
        module: 'Customers',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddCustomerModal(),
          ),
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: Text('Add customer', style: DsType.bodyStrong()),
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
                hintText: 'Search by name or phone…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => provider.loadCustomers(),
                    child: customers.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.people_outline_rounded,
                                title: 'No customers yet',
                                body: 'Tap "Add customer" to start your list.',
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
                            itemCount: customers.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: DsSpacing.sm),
                            itemBuilder: (_, index) {
                              final c = customers[index];
                              return _CustomerCard(
                                customer: c,
                                balance: _bal(c),
                                onEdit: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) =>
                                      MobileEditCustomerModal(customer: c),
                                ),
                                onDelete: () =>
                                    _confirmDelete(c.id!, provider),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, CustomerProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete customer', style: DsType.h3()),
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
              await provider.deleteCustomer(id);
              await provider.loadCustomers();
            },
          ),
        ],
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.customer,
    required this.balance,
    required this.onEdit,
    required this.onDelete,
  });

  final CustomerModel customer;
  final double balance;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasBalance = balance > 0;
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: DsColors.gold500.withValues(alpha: .14),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  _initials(customer.name),
                  style: DsType.bodyStrong(color: DsColors.gold700),
                ),
              ),
              const SizedBox(width: DsSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      style: DsType.bodyStrong(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(
                          Icons.call_outlined,
                          size: 12,
                          color: DsColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            customer.phone.isEmpty
                                ? 'No phone'
                                : customer.phone,
                            style:
                                DsType.small(color: DsColors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'BALANCE',
                    style: DsType.label(color: DsColors.textSecondary),
                  ),
                  Text(
                    'Rs ${balance.toStringAsFixed(0)}',
                    style: DsType.bodyStrong(
                      color: hasBalance ? DsColors.success : DsColors.ink900,
                    ),
                  ),
                ],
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
                module: 'Customers',
                action: PermissionAction.update,
                child: _ActionIcon(
                  icon: Icons.edit_outlined,
                  tone: DsColors.gold700,
                  onTap: onEdit,
                ),
              ),
              const SizedBox(width: 6),
              PermissionGuard(
                module: 'Customers',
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
