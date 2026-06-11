import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/payment_model.dart';
import '../../models/sale_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/sale_provider.dart';
import '../widgets/permission_guard.dart';

/// Modern Atelier Payments list. Uses `SaleProvider.allPayments` /
/// `filteredPayments` / `setPaymentSearchQuery` / `deletePayment` —
/// same hooks as the legacy screen.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final _exporter = ReportExportService();
  static final _numberFmt = NumberFormat.decimalPattern();

  DateRangeValue _dateRange = DateRangeValue.all();
  String? _methodFilter;

  int get _activeFilterCount =>
      (_dateRange.isAll ? 0 : 1) + (_methodFilter == null ? 0 : 1);

  void _clearFilters() {
    setState(() {
      _dateRange = DateRangeValue.all();
      _methodFilter = null;
    });
  }

  List<PaymentModel> _applyFilters(List<PaymentModel> rows) {
    return rows.where((p) {
      if (!_dateRange.isAll) {
        DateTime? when;
        try {
          final raw = p.paymentDate ?? p.createdOn;
          if (raw != null && raw.isNotEmpty) when = DateTime.parse(raw);
        } catch (_) {}
        if (!_dateRange.matches(when)) return false;
      }
      if (_methodFilter != null) {
        if ((p.method ?? '').toLowerCase() != _methodFilter) return false;
      }
      return true;
    }).toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final sale = context.read<SaleProvider>();
      final cust = context.read<CustomerProvider>();
      await cust.init();
      await cust.loadCustomers();
      await sale.loadSales();
      await sale.loadPayments();
    });
  }

  SaleModel? _findSale(List<SaleModel> all, int? saleId) {
    if (saleId == null) return null;
    try {
      return all.firstWhere((s) => s.id == saleId);
    } catch (_) {
      return null;
    }
  }

  CustomerModel? _findCustomer(List<CustomerModel> all, int? customerId) {
    if (customerId == null) return null;
    try {
      return all.firstWhere((c) => c.id == customerId);
    } catch (_) {
      return null;
    }
  }

  List<List<dynamic>> _toExportRows(
    List<PaymentModel> payments,
    List<SaleModel> sales,
    List<CustomerModel> customers,
  ) {
    return [
      const ['Invoice', 'Customer', 'Amount', 'Method', 'Date', 'Status'],
      ...payments.map((p) {
        final sale = _findSale(sales, p.saleId);
        final cust = _findCustomer(customers, sale?.customerId);
        return [
          sale?.invoiceNumber ?? '-',
          cust?.name ?? 'Walk-in',
          p.amount?.toStringAsFixed(0) ?? '0',
          p.method?.toUpperCase() ?? '-',
          p.paymentDate ?? p.createdOn ?? '-',
          p.isSynced == 1 ? 'Synced' : 'Pending',
        ];
      }),
    ];
  }

  Future<void> _exportCsv(
    List<PaymentModel> payments,
    List<SaleModel> sales,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportCSV(
      'Payments_Report',
      _toExportRows(payments, sales, customers),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('CSV saved · ${file.path}')));
  }

  Future<void> _exportPdf(
    List<PaymentModel> payments,
    List<SaleModel> sales,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportPDF(
      'Payments_Report',
      _toExportRows(payments, sales, customers),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('PDF saved · ${file.path}')));
  }

  @override
  Widget build(BuildContext context) {
    final sale = context.watch<SaleProvider>();
    final cust = context.watch<CustomerProvider>();

    final payments = _applyFilters(sale.filteredPayments);
    final all = sale.allPayments;
    final unsynced = all.where((p) => p.isSynced == 0).length;
    final totalCollected =
        all.fold<double>(0, (acc, p) => acc + (p.amount ?? 0));

    final methods = all
        .map((p) => (p.method ?? '').toLowerCase())
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Payments',
          subtitle: all.isEmpty
              ? 'No payments recorded yet'
              : '${all.length} payment${all.length == 1 ? '' : 's'}'
                  ' · Total Rs ${_numberFmt.format(totalCollected.round())}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.payments,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () =>
                  _exportCsv(payments, sale.sales, cust.customers),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () =>
                  _exportPdf(payments, sale.sales, cust.customers),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search by invoice or customer…',
          onChanged: sale.setPaymentSearchQuery,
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
            if (methods.isNotEmpty)
              FilterChipDropdown<String>(
                label: 'Method',
                icon: Icons.payment_rounded,
                value: _methodFilter,
                onChanged: (v) => setState(() => _methodFilter = v),
                options: [
                  for (final m in methods)
                    FilterOption(value: m, label: m.toUpperCase()),
                ],
              ),
          ],
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<PaymentModel>(
            rows: payments,
            isLoading: sale.isLoading,
            pageSize: 25,
            rowAccent: (p) => p.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.payments_outlined,
              title: 'No payments yet',
              body:
                  'Payments recorded against sales (including installments) will appear here.',
            ),
            columns: [
              AppTableColumn<PaymentModel>(
                label: 'Invoice',
                width: 130,
                sortBy: (p) {
                  final s = _findSale(sale.sales, p.saleId);
                  return s?.invoiceNumber ?? '';
                },
                cell: (p) {
                  final s = _findSale(sale.sales, p.saleId);
                  return Text(
                    s?.invoiceNumber ?? '—',
                    style: DsType.mono(weight: FontWeight.w600),
                  );
                },
              ),
              AppTableColumn<PaymentModel>(
                label: 'Customer',
                flex: 3,
                sortBy: (p) {
                  final s = _findSale(sale.sales, p.saleId);
                  final c = _findCustomer(cust.customers, s?.customerId);
                  return (c?.name ?? '').toLowerCase();
                },
                cell: (p) {
                  final s = _findSale(sale.sales, p.saleId);
                  final c = _findCustomer(cust.customers, s?.customerId);
                  return Text(
                    c?.name ?? 'Walk-in',
                    style: c == null
                        ? DsType.body(color: DsColors.textSecondary)
                        : DsType.bodyStrong(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );
                },
              ),
              AppTableColumn<PaymentModel>(
                label: 'Amount',
                width: 130,
                align: TextAlign.right,
                sortBy: (p) => p.amount ?? 0,
                cell: (p) => Text(
                  'Rs ${_numberFmt.format((p.amount ?? 0).round())}',
                  style: DsType.mono(weight: FontWeight.w600)
                      .copyWith(color: DsColors.success),
                ),
              ),
              AppTableColumn<PaymentModel>(
                label: 'Method',
                width: 110,
                sortBy: (p) => p.method ?? '',
                cell: (p) => Text(
                  (p.method ?? '—').toUpperCase(),
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
              AppTableColumn<PaymentModel>(
                label: 'Date',
                width: 160,
                sortBy: (p) => p.paymentDate ?? p.createdOn ?? '',
                cell: (p) => Text(
                  _formatDateTime(p.paymentDate ?? p.createdOn),
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
              AppTableColumn<PaymentModel>(
                label: 'Status',
                width: 110,
                cell: (p) => AppChip(
                  label: p.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: p.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
                ),
              ),
              AppTableColumn<PaymentModel>(
                label: '',
                width: 70,
                align: TextAlign.right,
                cell: (p) => PermissionGuard(
                  module: 'Sales',
                  action: PermissionAction.delete,
                  child: RowIconAction(
                    icon: Icons.delete_outline_rounded,
                    tooltip: 'Delete payment',
                    tone: DsColors.danger,
                    onTap: () async {
                      final ok = await confirmDelete(
                        context,
                        title: 'Delete payment?',
                        body:
                            'The customer\'s balance for this sale will be recalculated after deletion.',
                      );
                      if (ok) await sale.deletePayment(p.id!);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _formatDateTime(String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    try {
      final dt = DateTime.parse(raw);
      return DateFormat('d MMM yyyy · HH:mm').format(dt);
    } catch (_) {
      return raw.split('T').first;
    }
  }
}
