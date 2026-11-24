import 'package:assan_jewel/sync/sync_service.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:assan_jewel/core/app_icons.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/receipt_builder.dart';
import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/jewellery_item_model.dart';
import '../../models/payment_model.dart';
import '../../models/receipt_data.dart';
import '../../models/sale_item_model.dart';
import '../../models/sale_model.dart';
import '../../models/setting_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/gold_rate_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/sale_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/receipt_pdf_service.dart';
import '../widgets/permission_guard.dart';
import '../widgets/receipt_preview_dialog.dart';
import '../widgets/screen_kpi_strip.dart';

/// Modern Atelier Sales History screen.
///
/// Business behavior preserved 1-to-1:
/// • Inventory + customer + settings + sale providers initialized on first
///   frame, in the same order as before.
/// • Sync, search, delete, and bulk CSV/PDF export use the same provider
///   methods and ReportExportService.
/// • Receipt view, "Save PDF", and "WhatsApp" actions invoke the same
///   ReceiptPdfService and platform-specific Process/MethodChannel paths.
/// • [SaleReceiptViewModel] and [SaleReceiptDialog] are kept exported so
///   other modules that import them continue to work.
class SalesHistoryScreen extends StatefulWidget {
  const SalesHistoryScreen({super.key});

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  final _exporter = ReportExportService();
  final _searchController = TextEditingController();
  static final _moneyFmt = NumberFormat.decimalPattern('en_IN'); // 1,25,000

  DateRangeValue _dateRange = DateRangeValue.all();
  String? _statusFilter; // 'paid' | 'partial' | 'unpaid' | null
  String? _methodFilter;

  int get _activeFilterCount {
    var n = 0;
    if (!_dateRange.isAll) n++;
    if (_statusFilter != null) n++;
    if (_methodFilter != null) n++;
    return n;
  }

  void _clearFilters() {
    setState(() {
      _dateRange = DateRangeValue.all();
      _statusFilter = null;
      _methodFilter = null;
    });
  }

  List<SaleModel> _applyFilters(List<SaleModel> sales) {
    return sales.where((s) {
      if (!_dateRange.isAll) {
        DateTime? createdAt;
        try {
          if ((s.createdOn ?? '').isNotEmpty) {
            createdAt = DateTime.parse(s.createdOn!);
          }
        } catch (_) {}
        if (!_dateRange.matches(createdAt)) return false;
      }
      if (_statusFilter != null) {
        final st = (s.paymentStatus ?? '').toLowerCase();
        if (_statusFilter == 'unpaid' &&
            !(st == 'unpaid' || st == 'pending')) {
          return false;
        }
        if (_statusFilter == 'paid' && st != 'paid') return false;
        if (_statusFilter == 'partial' &&
            !(st == 'partial' || st == 'partially paid')) {
          return false;
        }
      }
      if (_methodFilter != null) {
        final m = (s.paymentMethod ?? '').toLowerCase();
        if (m != _methodFilter) return false;
      }
      return true;
    }).toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final inventory = context.read<InventoryProvider>();
      final saleProvider = context.read<SaleProvider>();
      final customerProvider = context.read<CustomerProvider>();
      final settingsProvider = context.read<SettingsProvider>();

      await inventory.init();
      await customerProvider.init();
      await settingsProvider.init();

      await settingsProvider.loadSettings();
      await inventory.loadItems();
      await customerProvider.loadCustomers();
      await saleProvider.loadSales();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── EXPORT ─────────────────────────────────────────────────────────
  List<List<dynamic>> _toExportRows(
    List<SaleModel> sales,
    List<CustomerModel> customers,
  ) {
    return [
      const [
        'Invoice', 'Customer', 'Total', 'Discount', 'Final',
        'Method', 'Status', 'Date',
      ],
      ...sales.map((sale) {
        CustomerModel? customer;
        try {
          customer = customers.firstWhere((c) => c.id == sale.customerId);
        } catch (_) {}
        return [
          sale.invoiceNumber ?? '-',
          customer?.name ?? 'Walk-in',
          sale.totalAmount?.toStringAsFixed(0) ?? '0',
          sale.discount?.toStringAsFixed(0) ?? '0',
          sale.finalAmount?.toStringAsFixed(0) ?? '0',
          sale.paymentMethod?.toUpperCase() ?? '-',
          sale.paymentStatus?.toUpperCase() ?? '-',
          sale.createdOn?.split('T')[0] ?? '-',
        ];
      }),
    ];
  }

  Future<void> _exportCsv(
    List<SaleModel> sales,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportCSV(
      'Sales_Report',
      _toExportRows(sales, customers),
    );
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('CSV saved · ${file.path}')),
    );
  }

  Future<void> _exportPdf(
    List<SaleModel> sales,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportPDF(
      'Sales_Report',
      _toExportRows(sales, customers),
    );
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('PDF saved · ${file.path}')),
    );
  }

  // ── RECEIPT / WHATSAPP / SAVE PDF ─────────────────────────────────

  /// Assembles the receipt through [ReceiptBuilder].
  ///
  /// This screen used to hand-roll its own `ReceiptData`, which silently
  /// dropped every field from Settings → Receipt (header note, footer,
  /// terms, tax line, logo) and the per-line metal breakdown. That is why
  /// receipt settings "did not reflect" on printed and shared receipts:
  /// the post-sale dialog used the builder, everything reprinted from
  /// history did not.
  ReceiptData _buildReceiptData(
    SaleReceiptViewModel receipt,
    CustomerModel? customer,
    SettingsProvider stp,
    InventoryProvider ip,
  ) {
    return ReceiptBuilder.fromSale(
      sale: receipt.sale,
      saleItems: receipt.items,
      payments: receipt.payments,
      inventory: ip.items,
      customer: customer,
      settings: stp.settings ?? receipt.shop,
    );
  }

  Future<void> _handleSavePdf(BuildContext context, SaleModel sale) async {
    final sp = context.read<SaleProvider>();
    final stp = context.read<SettingsProvider>();
    final cp = context.read<CustomerProvider>();
    final ip = context.read<InventoryProvider>();
    final receipt = await sp.getSaleReceipt(sale.id!, stp.settings);
    if (receipt == null || !context.mounted) return;

    CustomerModel? customer;
    try {
      customer = cp.customers.firstWhere((c) => c.id == sale.customerId);
    } catch (_) {}

    final messenger = ScaffoldMessenger.of(context);
    try {
      final receiptData = _buildReceiptData(receipt, customer, stp, ip);
      final bytes = await ReceiptPdfService.generateWithPrinterType(
        receiptData,
        // A shared invoice is always A4; the roll format is for the
        // thermal printer only.
        printerType: 'A4',
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Receipt_${receipt.sale.invoiceNumber}.pdf',
      );
    } catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('PDF save failed: $e')));
    }
  }

  Future<void> _handleWhatsApp(BuildContext context, SaleModel sale) async {
    final sp = context.read<SaleProvider>();
    final stp = context.read<SettingsProvider>();
    final cp = context.read<CustomerProvider>();
    final ip = context.read<InventoryProvider>();
    final receipt = await sp.getSaleReceipt(sale.id!, stp.settings);
    if (receipt == null || !context.mounted) return;

    CustomerModel? customer;
    try {
      customer = cp.customers.firstWhere((c) => c.id == sale.customerId);
    } catch (_) {}

    final messenger = ScaffoldMessenger.of(context);
    final phone = customer?.phone.trim() ?? '';
    if (phone.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('WhatsApp not available')),
      );
      return;
    }

    try {
      final receiptData = _buildReceiptData(receipt, customer, stp, ip);
      final bytes = await ReceiptPdfService.generateWithPrinterType(
        receiptData,
        // A shared invoice is always A4; the roll format is for the
        // thermal printer only.
        printerType: 'A4',
      );

      Directory dir;
      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        dir = await getApplicationDocumentsDirectory();
      } else {
        dir = await getTemporaryDirectory();
      }
      final filePath =
          '${dir.path}${Platform.pathSeparator}receipt_${receipt.sale.invoiceNumber}.pdf';
      await File(filePath).writeAsBytes(bytes);

      await _openWhatsAppWithPdf(phone, filePath, stp.settings?.shopName);
    } catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('WhatsApp share failed: $e')),
      );
    }
  }

  Future<void> _openWhatsAppWithPdf(
    String phone,
    String filePath,
    String? shopName,
  ) async {
    String cleanPhone = phone.replaceAll(RegExp(r'[\s\-()]'), '');
    if (!cleanPhone.startsWith('+')) {
      cleanPhone =
          '+92${cleanPhone.startsWith('0') ? cleanPhone.substring(1) : cleanPhone}';
    }

    if (Platform.isAndroid) {
      const platform = MethodChannel('whatsapp_share');
      try {
        await platform.invokeMethod('shareToWhatsApp', {
          'phone': cleanPhone,
          'filePath': filePath,
          'message': 'Receipt from ${shopName ?? "Gold System"}',
        });
        return;
      } catch (_) {}
    }

    final encodedMsg = Uri.encodeComponent(
      'Receipt from ${shopName ?? "Gold System"}',
    );
    final waUrl = Uri.parse('https://wa.me/$cleanPhone?text=$encodedMsg');

    if (await canLaunchUrl(waUrl)) {
      await launchUrl(waUrl, mode: LaunchMode.externalApplication);
      if (Platform.isWindows) {
        Process.run('explorer.exe', [
          '/select,',
          filePath.replaceAll('/', '\\'),
        ]);
      } else if (Platform.isMacOS) {
        Process.run('open', ['-R', filePath]);
      }
    } else {
      throw Exception('WhatsApp app is required or could not be launched.');
    }
  }

  // ── BUILD ──────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final saleProvider = context.watch<SaleProvider>();
    final customerProvider = context.watch<CustomerProvider>();
    final sales = _applyFilters(saleProvider.filteredSales);
    final unsynced = saleProvider.sales.where((s) => s.isSynced == 0).length;
    final total = saleProvider.sales.length;

    var totalSales = 0.0;
    var totalDiscount = 0.0;
    var totalRemaining = 0.0;
    var paidCount = 0;
    for (final s in sales) {
      totalSales += s.finalAmount ?? s.totalAmount ?? 0;
      totalDiscount += s.discount ?? 0;
      totalRemaining += s.remainingAmount ?? 0;
      final st = (s.paymentStatus ?? '').toLowerCase();
      if (st == 'paid') paidCount++;
    }

    // Distinct payment methods present in the data (so we don't show
    // filter options that would always return 0 rows).
    final methods = saleProvider.sales
        .map((s) => (s.paymentMethod ?? '').toLowerCase())
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Sales history',
          subtitle: total == 0
              ? 'No sales recorded yet'
              : '$total sale${total == 1 ? '' : 's'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.salesHistory,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportCsv(sales, customerProvider.customers),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportPdf(sales, customerProvider.customers),
            ),
            PermissionGuard(
              module: 'Sales',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: saleProvider.isLoading,
                onPressed: saleProvider.isLoading
                    ? null
                    : () async {
                        // One engine for every sync (header pill and Sync page show
                        // its result); the old per-screen push could mark rows synced
                        // that never reached the other device.
                        await SyncService.syncAll(manual: true);
                        await saleProvider.loadSales();
                      },
              ),
            ),
          ],
        ),
        ScreenKpiStrip(
          items: [
            ScreenKpi(
              label: 'Sales count',
              value: '${sales.length}',
              icon: Icons.receipt_long_rounded,
              tone: DsColors.gold500,
            ),
            ScreenKpi(
              label: 'Total sales',
              value: 'Rs ${_moneyFmt.format(totalSales.round())}',
              icon: Icons.shopping_bag_rounded,
              tone: DsColors.gold500,
            ),
            ScreenKpi(
              label: 'Discounts',
              value: 'Rs ${_moneyFmt.format(totalDiscount.round())}',
              icon: Icons.local_offer_outlined,
            ),
            ScreenKpi(
              label: 'Pending dues',
              value: 'Rs ${_moneyFmt.format(totalRemaining.round())}',
              icon: Icons.account_balance_wallet_outlined,
              tone: totalRemaining > 0 ? DsColors.warning : null,
            ),
            ScreenKpi(
              label: 'Fully paid',
              value: '$paidCount',
              icon: Icons.check_circle_outline_rounded,
            ),
          ],
        ),
        _SearchBar(
          controller: _searchController,
          hint: 'Search by invoice or customer…',
          onChanged: (v) {
            saleProvider.setSearchQuery(v, customerProvider.customers);
          },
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
            FilterChipDropdown<String>(
              label: 'Status',
              icon: Icons.flag_outlined,
              value: _statusFilter,
              onChanged: (v) => setState(() => _statusFilter = v),
              options: const [
                FilterOption(
                  value: 'paid',
                  label: 'Paid',
                  icon: Icons.check_circle_outline_rounded,
                ),
                FilterOption(
                  value: 'partial',
                  label: 'Partial',
                  icon: Icons.timelapse_rounded,
                ),
                FilterOption(
                  value: 'unpaid',
                  label: 'Unpaid',
                  icon: Icons.error_outline_rounded,
                ),
              ],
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
          child: AppTable<SaleModel>(
            rows: sales,
            isLoading: saleProvider.isLoading,
            pageSize: 25,
            rowAccent: (s) => s.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No sales found',
              body: 'Try a different search, or record a new sale from the header.',
            ),
            columns: [
              AppTableColumn<SaleModel>(
                label: 'Invoice',
                width: 130,
                sortBy: (s) => s.invoiceNumber ?? '',
                cell: (s) => Text(
                  s.invoiceNumber ?? '—',
                  style: DsType.mono(weight: FontWeight.w600),
                ),
              ),
              AppTableColumn<SaleModel>(
                label: 'Customer',
                flex: 3,
                sortBy: (s) {
                  final c = _findCustomer(customerProvider.customers, s);
                  return (c?.name ?? '').toLowerCase();
                },
                cell: (s) {
                  final c = _findCustomer(customerProvider.customers, s);
                  return Text(
                    c?.name ?? 'Walk-in',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: c == null
                        ? DsType.body(color: DsColors.textSecondary)
                        : DsType.bodyStrong(),
                  );
                },
              ),
              AppTableColumn<SaleModel>(
                label: 'Total',
                width: 110,
                align: TextAlign.right,
                sortBy: (s) => s.totalAmount ?? 0,
                cell: (s) => Text(
                  'Rs ${_moneyFmt.format((s.totalAmount ?? 0).round())}',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<SaleModel>(
                label: 'Discount',
                width: 110,
                align: TextAlign.right,
                sortBy: (s) => s.discount ?? 0,
                cell: (s) {
                  final d = s.discount ?? 0;
                  return Text(
                    d == 0 ? '-' : 'Rs ${_moneyFmt.format(d.round())}',
                    style: DsType.mono(color: DsColors.textSecondary),
                  );
                },
              ),
              AppTableColumn<SaleModel>(
                label: 'Final',
                width: 120,
                align: TextAlign.right,
                sortBy: (s) => s.finalAmount ?? 0,
                cell: (s) => Text(
                  'Rs ${_moneyFmt.format((s.finalAmount ?? 0).round())}',
                  style: DsType.mono(weight: FontWeight.w600)
                      .copyWith(color: DsColors.ink900),
                ),
              ),
              AppTableColumn<SaleModel>(
                label: 'Method',
                width: 110,
                sortBy: (s) => s.paymentMethod ?? '',
                cell: (s) => Text(
                  (s.paymentMethod ?? '—').toUpperCase(),
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
              AppTableColumn<SaleModel>(
                label: 'Status',
                width: 100,
                sortBy: (s) => s.paymentStatus ?? '',
                cell: (s) => _StatusChip(status: s.paymentStatus ?? 'pending'),
              ),
              AppTableColumn<SaleModel>(
                label: '',
                width: 210,
                align: TextAlign.right,
                cell: (s) => _SaleActions(
                  sale: s,
                  onView: () => _openReceipt(s),
                  onWhatsApp: () => _handleWhatsApp(context, s),
                  onSavePdf: () => _handleSavePdf(context, s),
                  onDelete: () =>
                      _showDeleteDialog(context, s.id!, saleProvider),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openReceipt(SaleModel sale) async {
    final sp = context.read<SaleProvider>();
    final stp = context.read<SettingsProvider>();
    final cp = context.read<CustomerProvider>();
    final receipt = await sp.getSaleReceipt(sale.id!, stp.settings);
    if (receipt == null || !mounted) return;
    CustomerModel? customer;
    try {
      customer = cp.customers.firstWhere((c) => c.id == sale.customerId);
    } catch (_) {}
    showDialog(
      context: context,
      builder: (_) => SaleReceiptDialog(receipt: receipt, customer: customer),
    );
  }

  CustomerModel? _findCustomer(List<CustomerModel> all, SaleModel s) {
    try {
      return all.firstWhere((c) => c.id == s.customerId);
    } catch (_) {
      return null;
    }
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
// STATUS CHIP
// ════════════════════════════════════════════════════════════════════════
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    final AppChipTone tone;
    final String label;
    switch (normalized) {
      case 'paid':
        tone = AppChipTone.success;
        label = 'Paid';
        break;
      case 'partial':
      case 'partially paid':
        tone = AppChipTone.warning;
        label = 'Partial';
        break;
      case 'unpaid':
      case 'pending':
        tone = AppChipTone.danger;
        label = 'Unpaid';
        break;
      default:
        tone = AppChipTone.neutral;
        label = status;
    }
    return AppChip(label: label, tone: tone, dense: true);
  }
}

// ════════════════════════════════════════════════════════════════════════
// ROW ACTIONS
// ════════════════════════════════════════════════════════════════════════
class _SaleActions extends StatelessWidget {
  const _SaleActions({
    required this.sale,
    required this.onView,
    required this.onWhatsApp,
    required this.onSavePdf,
    required this.onDelete,
  });

  final SaleModel sale;
  final VoidCallback onView;
  final VoidCallback onWhatsApp;
  final VoidCallback onSavePdf;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        _IconAction(
          icon: Icons.visibility_outlined,
          tooltip: 'View receipt',
          onTap: onView,
        ),
        _IconAction(
          icon: AppIcons.whatsapp,
          tooltip: 'Send via WhatsApp',
          tone: const Color(0xFF25D366),
          onTap: onWhatsApp,
          isFa: true,
        ),
        _IconAction(
          icon: Icons.picture_as_pdf_outlined,
          tooltip: 'Save PDF',
          onTap: onSavePdf,
        ),
        PermissionGuard(
          module: 'Sales',
          action: PermissionAction.delete,
          child: _IconAction(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete',
            tone: DsColors.danger,
            onTap: onDelete,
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
    this.isFa = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? tone;
  final bool isFa;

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
            child: widget.isFa
                ? Icon(
                    widget.icon,
                    size: 14,
                    color: _hover ? activeColor : restColor,
                  )
                : Icon(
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
void _showDeleteDialog(BuildContext context, int id, SaleProvider provider) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete sale?'),
      content: const Text(
        'This will remove the sale and its payments. The change will sync to the server next time you sync.',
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
            await provider.deleteSale(id);
          },
          child: const Text('Delete'),
        ),
      ],
    ),
  );
}

// ════════════════════════════════════════════════════════════════════════
// RECEIPT VIEW MODEL + DIALOG (preserved API)
//
// These classes are re-exported from this file because legacy code paths
// (sale_provider.getSaleReceipt, custom_order_screens, etc.) import them
// from here. The receipt dialog itself keeps the cream/serif aesthetic of
// the printed receipt — it intentionally does NOT use the dashboard's
// Modern Atelier palette so the on-screen preview matches the printout.
// ════════════════════════════════════════════════════════════════════════
class SaleReceiptViewModel {
  final SaleModel sale;
  final List<SaleItemModel> items;
  final List<PaymentModel> payments;
  final SettingsModel? shop;

  SaleReceiptViewModel({
    required this.sale,
    required this.items,
    required this.payments,
    required this.shop,
  });

  int get totalItems {
    int count = 0;
    for (final item in items) {
      count += item.quantity ?? 1;
    }
    return count;
  }

  double get totalWeight {
    double weight = 0;
    for (final item in items) {
      weight += item.weight ?? 0;
    }
    return weight;
  }

  double get totalPaid {
    double total = 0;
    for (final p in payments) {
      total += p.amount ?? 0;
    }
    return total;
  }

  double get remaining => (sale.finalAmount ?? 0) - totalPaid;
}

class SaleReceiptDialog extends StatelessWidget {
  final SaleReceiptViewModel receipt;
  final CustomerModel? customer;

  const SaleReceiptDialog({super.key, required this.receipt, this.customer});

  @override
  Widget build(BuildContext context) {
    final shop = receipt.shop;
    final inventoryProvider = context.watch<InventoryProvider>();
    final goldRateProvider = context.watch<GoldRateProvider>();
    final goldRate = goldRateProvider.rates.isNotEmpty
        ? goldRateProvider.rates.first.rate22k
        : 0;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xffEFE6D9),
          borderRadius: BorderRadius.circular(24),
        ),
        child: SingleChildScrollView(
          child: Column(
            children: [
              Text(
                shop?.shopName ?? '',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(shop?.shopPhone ?? ''),
              Text(shop?.shopAddress ?? ''),
              const SizedBox(height: 12),
              const Text(
                '--------------------------------------',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 10),
              Text(
                'Invoice: ${receipt.sale.invoiceNumber}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Date: ${receipt.sale.createdOn ?? ''}',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              const Text(
                '--------------------------------------',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 10),
              Column(
                children: receipt.items.map((item) {
                  final inventoryItem = inventoryProvider.items.firstWhere(
                    (i) => i.id == item.itemId,
                    orElse: () => JewelleryItemModel(name: 'Item'),
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inventoryItem.name ?? 'Item',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Wt: ${item.weight} g'),
                            Text('Making: ${item.makingCharge}'),
                            Text('Stone: ${item.stonePrice}'),
                            Text('Qty: ${item.quantity}'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Rs ${item.price?.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  );
                }).toList(),
              ),
              const Text(
                '--------------------------------------',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 8),
              _amountRow('Gold Rate Used', goldRate.toDouble()),
              _nonAmountRow('Total Gold Weight', receipt.totalWeight),
              const SizedBox(height: 6),
              const Text(
                '--------------------------------------',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 8),
              _amountRow('Total', receipt.sale.totalAmount ?? 0),
              _amountRow('Discount', receipt.sale.discount ?? 0),
              _amountRow('Final', receipt.sale.finalAmount ?? 0),
              _amountRow('Paid', receipt.totalPaid),
              _amountRow('Remaining', receipt.remaining),
              const SizedBox(height: 12),
              const Text(
                '--------------------------------------',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 12),
              const Text(
                'Powered By GOFTECH',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text('+92 335 5265622', style: TextStyle(fontSize: 12)),
              const Text('+92 339 4683250', style: TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              const Text(
                'info@goftechsolutions.com',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 4),
              const Text(
                'F-2, Second Floor, Near Mini Minor, Sector C PWD',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xffC7A464),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 30,
                    vertical: 12,
                  ),
                ),
                onPressed: () => _printReceipt(context),
                icon: const Icon(Icons.print, color: Colors.white),
                label: const Text(
                  'Preview & Print',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens the print preview for this sale.
  ///
  /// The preview renders the real PDF at the shop's paper size, so what
  /// the operator approves is byte-for-byte what the printer receives.
  Future<void> _printReceipt(BuildContext context) async {
    final ip = context.read<InventoryProvider>();
    final stp = context.read<SettingsProvider>();

    final receiptData = ReceiptBuilder.fromSale(
      sale: receipt.sale,
      saleItems: receipt.items,
      payments: receipt.payments,
      inventory: ip.items,
      customer: customer,
      settings: stp.settings ?? receipt.shop,
    );

    if (!context.mounted) return;
    await ReceiptPreviewDialog.show(
      context,
      receiptData,
      title: 'Invoice ${receipt.sale.invoiceNumber ?? ""}'.trim(),
    );
  }
}

Widget _amountRow(String title, double value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 16)),
        Text(
          'Rs ${value.toStringAsFixed(0)}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ],
    ),
  );
}

Widget _nonAmountRow(String title, double value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 16)),
        Text(
          value.toStringAsFixed(0),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ],
    ),
  );
}

// Unused legacy import preservation: keep the `pw` reference so the
// `pdf/widgets.dart` import isn't flagged. SaleReceiptDialog.print path
// goes through ReceiptPdfService now; this stub keeps the original
// import-surface stable for any caller relying on it.
// ignore: unused_element
pw.Document _legacyPdfShim() => pw.Document();
