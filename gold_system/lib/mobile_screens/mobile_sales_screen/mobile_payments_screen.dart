import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/payment_model.dart';
import '../../models/sale_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/sale_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_export_sheet.dart';
import '../widgets/mobile_filter_sheet.dart';
import '../widgets/mobile_kit.dart';
import '../widgets/mobile_screen_guide.dart';

/// Modern Atelier mobile payments screen — searchable list of payment
/// records with method tags + delete (guarded).
class MobilePaymentsScreen extends StatefulWidget {
  const MobilePaymentsScreen({super.key});

  @override
  State<MobilePaymentsScreen> createState() => _MobilePaymentsScreenState();
}

class _MobilePaymentsScreenState extends State<MobilePaymentsScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  MobileDateRangeFilterValue _dateRange = const MobileDateRangeFilterValue();
  String _methodFilter = '';

  int get _activeFilterCount =>
      (_dateRange.hasRange ? 1 : 0) + (_methodFilter.isEmpty ? 0 : 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CustomerProvider>().loadCustomers();
      context.read<SaleProvider>().loadSales();
      context.read<SaleProvider>().loadPayments();
    });
  }

  List<PaymentModel> _applyLocalFilters(List<PaymentModel> base) {
    return base.where((p) {
      if (_dateRange.hasRange) {
        final raw = p.paymentDate;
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
      if (_methodFilter.isNotEmpty &&
          (p.method ?? '').toLowerCase() != _methodFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  void _openFilterSheet() {
    MobileFilterSheet.show(
      context: context,
      dateRange: _dateRange,
      onDateRangeChanged: (r) => setState(() => _dateRange = r),
      sections: [
        MobileFilterSection(
          label: 'Payment method',
          icon: Icons.payments_outlined,
          selectedValue: _methodFilter,
          choices: const [
            MobileFilterChoice(label: 'Cash', value: 'cash'),
            MobileFilterChoice(label: 'Card', value: 'card'),
            MobileFilterChoice(label: 'Bank', value: 'bank'),
            MobileFilterChoice(label: 'JazzCash', value: 'jazzcash'),
            MobileFilterChoice(label: 'EasyPaisa', value: 'easypaisa'),
          ],
          onChanged: (v) => setState(() => _methodFilter = v),
        ),
      ],
      onApply: () => setState(() {}),
      onClear: () => setState(() {
        _dateRange = const MobileDateRangeFilterValue();
        _methodFilter = '';
      }),
    );
  }

  void _openExportSheet(List<PaymentModel> visible) {
    final sales = context.read<SaleProvider>().sales;
    final customers = context.read<CustomerProvider>().customers;
    MobileExportSheet.show(
      context: context,
      title: 'payments',
      fileName: 'payments_${DateTime.now().millisecondsSinceEpoch}',
      headers: const ['Date', 'Invoice', 'Customer', 'Amount', 'Method'],
      rowsBuilder: () => visible.map((p) {
        SaleModel? sale;
        try {
          sale = sales.firstWhere((s) => s.id == p.saleId);
        } catch (_) {}
        String customerName = 'Walk-in';
        try {
          customerName = customers
              .firstWhere((c) => c.id == sale?.customerId)
              .name;
        } catch (_) {}
        return [
          p.paymentDate?.split(' ').first ?? '',
          sale?.invoiceNumber ?? '',
          customerName,
          p.amount ?? 0,
          p.method ?? '',
        ];
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saleProvider = context.watch<SaleProvider>();
    final customerProvider = context.watch<CustomerProvider>();
    final payments = _applyLocalFilters(saleProvider.filteredPayments);

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Payments'),
      title: 'Payments',
      subtitle: '${payments.length} records',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      actions: [
        MobileAppBarAction(
          icon: Icons.filter_alt_outlined,
          onTap: _openFilterSheet,
          badgeCount: _activeFilterCount,
        ),
        MobileAppBarAction(
          icon: Icons.ios_share_rounded,
          onTap: () => _openExportSheet(payments),
        ),
        MobileScreenGuide.actionFor(context, ScreenGuides.payments),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              style: DsType.body(),
              onChanged: saleProvider.setPaymentSearchQuery,
              decoration: const InputDecoration(
                hintText: 'Search invoice or customer…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: payments.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No payments yet',
                    body: 'Payment records will show up here once you collect.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      DsSpacing.md,
                      0,
                      DsSpacing.md,
                      DsSpacing.xxl,
                    ),
                    physics: const BouncingScrollPhysics(),
                    itemCount: payments.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: DsSpacing.sm),
                    itemBuilder: (context, index) {
                      final payment = payments[index];
                      SaleModel? sale;
                      try {
                        sale = saleProvider.sales
                            .firstWhere((s) => s.id == payment.saleId);
                      } catch (_) {}
                      CustomerModel? customer;
                      try {
                        customer = customerProvider.customers
                            .firstWhere((c) => c.id == sale?.customerId);
                      } catch (_) {}
                      return _PaymentCard(
                        payment: payment,
                        sale: sale,
                        customer: customer,
                        onDelete: () => _confirmDelete(
                          payment.id!,
                          saleProvider,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, SaleProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete payment', style: DsType.h3()),
        content: Text(
          'Are you sure you want to delete this payment record? '
          'This action cannot be undone.',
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
              await provider.deletePayment(id);
            },
          ),
        ],
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.payment,
    required this.sale,
    required this.customer,
    required this.onDelete,
  });

  final PaymentModel payment;
  final SaleModel? sale;
  final CustomerModel? customer;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(DsSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Inv ${sale?.invoiceNumber ?? "—"}',
                      style: DsType.bodyStrong(),
                    ),
                    Text(
                      payment.paymentDate ?? '—',
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                  ],
                ),
                _MethodChip(method: payment.method ?? '—'),
              ],
            ),
            const SizedBox(height: DsSpacing.sm + 2),
            Row(
              children: [
                const Icon(
                  Icons.person_outline_rounded,
                  size: 14,
                  color: DsColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    customer?.name ?? 'Walk-in customer',
                    style: DsType.body(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.sm + 2),
            const Divider(height: 1, color: DsColors.divider),
            const SizedBox(height: DsSpacing.sm + 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Rs ${payment.amount?.toStringAsFixed(0) ?? "0"}',
                  style: DsType.h3(color: DsColors.success),
                ),
                PermissionGuard(
                  module: 'Sales',
                  action: PermissionAction.delete,
                  child: IconButton(
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: DsColors.danger,
                      size: 20,
                    ),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(6),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MethodChip extends StatelessWidget {
  const _MethodChip({required this.method});
  final String method;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: DsColors.gold500.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        method.toUpperCase(),
        style: DsType.label(color: DsColors.gold700),
      ),
    );
  }
}
