import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/jewellery_item_model.dart';
import '../../models/receipt_data.dart';
import '../../models/sale_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/sale_provider.dart';
import '../../providers/settings_provider.dart';
import '../../screens/sales/sales_history_screen.dart';
import '../../screens/widgets/permission_guard.dart';
import '../../services/receipt_pdf_service.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_export_sheet.dart';
import '../widgets/mobile_filter_sheet.dart';
import '../widgets/mobile_kit.dart';
import '../widgets/mobile_screen_guide.dart';

/// Modern Atelier mobile sales history. Searchable list of sales, each
/// row exposes view receipt / WhatsApp / print / delete (guarded).
class MobileSalesHistoryScreen extends StatefulWidget {
  const MobileSalesHistoryScreen({super.key});

  @override
  State<MobileSalesHistoryScreen> createState() =>
      _MobileSalesHistoryScreenState();
}

class _MobileSalesHistoryScreenState extends State<MobileSalesHistoryScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  MobileDateRangeFilterValue _dateRange = const MobileDateRangeFilterValue();
  String _statusFilter = '';
  String _methodFilter = '';

  int get _activeFilterCount =>
      (_dateRange.hasRange ? 1 : 0) +
      (_statusFilter.isEmpty ? 0 : 1) +
      (_methodFilter.isEmpty ? 0 : 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SettingsProvider>().loadSettings();
      context.read<InventoryProvider>().loadItems();
      context.read<CustomerProvider>().loadCustomers();
      context.read<SaleProvider>().loadSales();
    });
  }

  List<SaleModel> _applyLocalFilters(List<SaleModel> base) {
    return base.where((s) {
      if (_dateRange.hasRange) {
        final created = s.createdOn;
        if (created == null) return false;
        DateTime? dt;
        try {
          dt = DateTime.parse(created);
        } catch (_) {}
        if (dt == null) return false;
        if (dt.isBefore(_dateRange.start!)) return false;
        if (dt.isAfter(
          _dateRange.end!.add(const Duration(days: 1)),
        )) {
          return false;
        }
      }
      if (_statusFilter.isNotEmpty) {
        final st = s.paymentStatus?.toLowerCase() ?? '';
        if (_statusFilter == 'unpaid' &&
            !(st == 'unpaid' || st.isEmpty)) {
          return false;
        }
        if (_statusFilter == 'paid' && st != 'paid') return false;
        if (_statusFilter == 'partial' && st != 'partial') return false;
      }
      if (_methodFilter.isNotEmpty) {
        if ((s.paymentMethod ?? '').toLowerCase() != _methodFilter) {
          return false;
        }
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
          label: 'Status',
          icon: Icons.flag_outlined,
          selectedValue: _statusFilter,
          choices: const [
            MobileFilterChoice(label: 'Paid', value: 'paid'),
            MobileFilterChoice(label: 'Partial', value: 'partial'),
            MobileFilterChoice(label: 'Unpaid', value: 'unpaid'),
          ],
          onChanged: (v) => setState(() => _statusFilter = v),
        ),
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
        _statusFilter = '';
        _methodFilter = '';
      }),
    );
  }

  void _openExportSheet(List<SaleModel> visible) {
    final customers = context.read<CustomerProvider>().customers;
    MobileExportSheet.show(
      context: context,
      title: 'sales history',
      fileName:
          'sales_history_${DateTime.now().millisecondsSinceEpoch}',
      headers: const [
        'Invoice',
        'Date',
        'Customer',
        'Total',
        'Paid',
        'Remaining',
        'Status',
        'Method',
      ],
      rowsBuilder: () => visible.map((s) {
        String customerName = 'Walk-in';
        try {
          customerName = customers
              .firstWhere((c) => c.id == s.customerId)
              .name;
        } catch (_) {}
        final paid = (s.finalAmount ?? 0) - (s.remainingAmount ?? 0);
        return [
          s.invoiceNumber ?? '',
          s.createdOn?.split(' ').first ?? '',
          customerName,
          s.finalAmount ?? 0,
          paid,
          s.remainingAmount ?? 0,
          s.paymentStatus ?? '',
          s.paymentMethod ?? '',
        ];
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saleProvider = context.watch<SaleProvider>();
    final customerProvider = context.watch<CustomerProvider>();
    final sales = _applyLocalFilters(saleProvider.filteredSales);

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Sales History'),
      title: 'Sales history',
      subtitle: '${sales.length} records',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      actions: [
        MobileAppBarAction(
          icon: Icons.filter_alt_outlined,
          onTap: _openFilterSheet,
          badgeCount: _activeFilterCount,
        ),
        MobileAppBarAction(
          icon: Icons.ios_share_rounded,
          onTap: () => _openExportSheet(sales),
        ),
        MobileScreenGuide.actionFor(context, ScreenGuides.salesHistory),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              style: DsType.body(),
              onChanged: (val) => saleProvider.setSearchQuery(
                val,
                customerProvider.customers,
              ),
              decoration: const InputDecoration(
                hintText: 'Search invoice or customer…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: saleProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : sales.isEmpty
                    ? const EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No sales yet',
                        body: 'Completed sales will show up here.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          DsSpacing.md,
                          0,
                          DsSpacing.md,
                          DsSpacing.xxl,
                        ),
                        physics: const BouncingScrollPhysics(),
                        itemCount: sales.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: DsSpacing.sm),
                        itemBuilder: (context, index) {
                          final sale = sales[index];
                          CustomerModel? customer;
                          try {
                            customer = customerProvider.customers
                                .firstWhere((c) => c.id == sale.customerId);
                          } catch (_) {}
                          return _SaleCard(
                            sale: sale,
                            customer: customer,
                            onView: () => _handleViewReceipt(sale),
                            onWhatsApp: () => _handleWhatsApp(sale),
                            onPrint: () => _handlePrint(sale),
                            onDelete: () => _confirmDelete(
                              sale.id!,
                              context.read<SaleProvider>(),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  // ─── HANDLERS ───────────────────────────────────────────

  Future<void> _handleViewReceipt(SaleModel sale) async {
    final sp = context.read<SaleProvider>();
    final stp = context.read<SettingsProvider>();
    final receipt = await sp.getSaleReceipt(sale.id!, stp.settings);
    if (receipt != null && mounted) {
      showDialog(
        context: context,
        barrierColor: DsColors.scrim,
        builder: (_) => MobileSaleReceiptDialog(receipt: receipt),
      );
    }
  }

  Future<void> _handleWhatsApp(SaleModel sale) async {
    final sp = context.read<SaleProvider>();
    final stp = context.read<SettingsProvider>();
    final cp = context.read<CustomerProvider>();
    final ip = context.read<InventoryProvider>();

    final receipt = await sp.getSaleReceipt(sale.id!, stp.settings);
    if (receipt == null || !mounted) return;

    CustomerModel? customer;
    try {
      customer = cp.customers.firstWhere((c) => c.id == sale.customerId);
    } catch (_) {}

    final phone = customer?.phone.trim() ?? '';
    if (phone.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('WhatsApp not available — phone number missing.'),
          ),
        );
      }
      return;
    }

    try {
      final receiptData = _buildReceiptData(receipt, customer, stp, ip);
      final bytes = await ReceiptPdfService.generateWithPrinterType(
        receiptData,
        printerType: 'A4',
      );
      final dir = await getTemporaryDirectory();
      final filePath = '${dir.path}/receipt_${receipt.sale.invoiceNumber}.pdf';
      final file = File(filePath);
      await file.writeAsBytes(bytes);
      await _openWhatsAppWithPdf(phone, file.path, stp.settings?.shopName);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('WhatsApp share failed: $e')),
        );
      }
    }
  }

  Future<void> _openWhatsAppWithPdf(
    String phone,
    String filePath,
    String? shopName,
  ) async {
    var cleanPhone = phone.replaceAll(RegExp(r'[\s\-()]'), '');
    if (!cleanPhone.startsWith('+')) {
      cleanPhone =
          '+92${cleanPhone.startsWith('0') ? cleanPhone.substring(1) : cleanPhone}';
    }

    final message = 'Receipt from ${shopName ?? "Assan Jewel"}';
    if (Platform.isAndroid) {
      const platform = MethodChannel('whatsapp_share');
      try {
        await platform.invokeMethod('shareToWhatsApp', {
          'phone': cleanPhone,
          'filePath': filePath,
          'message': message,
        });
        return;
      } catch (_) {
        // fall through to Share.shareXFiles
      }
    }
    await Share.shareXFiles([XFile(filePath)], text: message);
  }

  Future<void> _handlePrint(SaleModel sale) async {
    final sp = context.read<SaleProvider>();
    final stp = context.read<SettingsProvider>();
    final cp = context.read<CustomerProvider>();
    final ip = context.read<InventoryProvider>();

    final receipt = await sp.getSaleReceipt(sale.id!, stp.settings);
    if (receipt == null || !mounted) return;

    CustomerModel? customer;
    try {
      customer = cp.customers.firstWhere((c) => c.id == sale.customerId);
    } catch (_) {}

    try {
      final receiptData = _buildReceiptData(receipt, customer, stp, ip);
      final bytes = await ReceiptPdfService.generateWithPrinterType(
        receiptData,
        printerType: 'A4',
      );
      await Printing.layoutPdf(
        name: 'Receipt_${receipt.sale.invoiceNumber}',
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Print failed: $e')),
        );
      }
    }
  }

  ReceiptData _buildReceiptData(
    SaleReceiptViewModel receipt,
    CustomerModel? customer,
    SettingsProvider stp,
    InventoryProvider ip,
  ) {
    return ReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      invoiceNumber: receipt.sale.invoiceNumber,
      date: receipt.sale.createdOn?.split('T').first ?? '',
      customerName: customer?.name,
      customerPhone: customer?.phone,
      receiptTitle: 'SALES INVOICE',
      paymentStatus: receipt.sale.paymentStatus,
      items: receipt.items.map((item) {
        final inv = ip.items.firstWhere(
          (i) => i.id == item.itemId,
          orElse: () => JewelleryItemModel(name: 'Item'),
        );
        return ReceiptLineItem(
          name: inv.name ?? 'Item',
          detail:
              '${(item.weight ?? 0).toStringAsFixed(1)}g × ${item.quantity ?? 1}',
          price: item.price ?? 0,
        );
      }).toList(),
      subTotal: receipt.sale.totalAmount ?? 0,
      discount: receipt.sale.discount ?? 0,
      grandTotal: receipt.sale.finalAmount ?? 0,
      paidAmount: receipt.totalPaid,
      remaining: receipt.remaining,
    );
  }

  void _confirmDelete(int id, SaleProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete sale', style: DsType.h3()),
        content: Text(
          'Are you sure? This will also revert stock and delete linked '
          'payments.',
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
              await provider.deleteSale(id);
            },
          ),
        ],
      ),
    );
  }
}

class _SaleCard extends StatelessWidget {
  const _SaleCard({
    required this.sale,
    required this.customer,
    required this.onView,
    required this.onWhatsApp,
    required this.onPrint,
    required this.onDelete,
  });

  final SaleModel sale;
  final CustomerModel? customer;
  final VoidCallback onView;
  final VoidCallback onWhatsApp;
  final VoidCallback onPrint;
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
              Expanded(
                child: Text(
                  'Inv ${sale.invoiceNumber ?? "—"}',
                  style: DsType.bodyStrong(),
                ),
              ),
              _StatusChip(status: sale.paymentStatus ?? 'pending'),
            ],
          ),
          const SizedBox(height: 4),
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
                  style: DsType.small(color: DsColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (sale.createdOn != null)
                Text(
                  sale.createdOn!.split('T').first,
                  style: DsType.small(color: DsColors.textSecondary),
                ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          const Divider(height: 1, color: DsColors.divider),
          const SizedBox(height: DsSpacing.sm + 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TOTAL',
                    style: DsType.label(color: DsColors.textSecondary),
                  ),
                  Text(
                    'Rs ${sale.finalAmount?.toStringAsFixed(0) ?? "0"}',
                    style: DsType.h3(color: DsColors.gold700),
                  ),
                ],
              ),
              Row(
                children: [
                  _ActionIcon(
                    icon: Icons.visibility_outlined,
                    tone: DsColors.gold600,
                    onTap: onView,
                  ),
                  const SizedBox(width: 6),
                  _ActionIcon(
                    iconFa: FontAwesomeIcons.whatsapp,
                    tone: const Color(0xFF25D366),
                    onTap: onWhatsApp,
                  ),
                  const SizedBox(width: 6),
                  _ActionIcon(
                    icon: Icons.print_rounded,
                    tone: DsColors.textSecondary,
                    onTap: onPrint,
                  ),
                  PermissionGuard(
                    module: 'Sales',
                    action: PermissionAction.delete,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: _ActionIcon(
                        icon: Icons.delete_outline_rounded,
                        tone: DsColors.danger,
                        onTap: onDelete,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final isPaid = status.toLowerCase() == 'paid';
    final tone = isPaid ? DsColors.success : DsColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.toUpperCase(),
        style: DsType.label(color: tone),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    this.icon,
    this.iconFa,
    required this.tone,
    required this.onTap,
  });
  final IconData? icon;
  final IconData? iconFa;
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
        child: iconFa != null
            ? FaIcon(iconFa, color: tone, size: 16)
            : Icon(icon, color: tone, size: 18),
      ),
    );
  }
}

/// Modern Atelier mobile receipt viewer — bottom-sheet receipt with
/// print action.
class MobileSaleReceiptDialog extends StatelessWidget {
  const MobileSaleReceiptDialog({super.key, required this.receipt});

  final SaleReceiptViewModel receipt;

  @override
  Widget build(BuildContext context) {
    final inventoryProvider = context.watch<InventoryProvider>();
    return Dialog(
      backgroundColor: DsColors.surface0,
      insetPadding: const EdgeInsets.all(DsSpacing.md),
      shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DsSpacing.lg,
                DsSpacing.lg,
                DsSpacing.sm,
                DsSpacing.md,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: DsColors.gold500.withValues(alpha: .15),
                      borderRadius: DsRadius.smR,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.receipt_long_outlined,
                      color: DsColors.gold700,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: DsSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          receipt.shop?.shopName ?? 'Assan Jewel',
                          style: DsType.h3(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if ((receipt.shop?.shopPhone ?? '').isNotEmpty)
                          Text(
                            receipt.shop!.shopPhone!,
                            style:
                                DsType.small(color: DsColors.textSecondary),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: DsColors.divider),
            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(DsSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _MetaRow(
                      label: 'INVOICE',
                      value: '#${receipt.sale.invoiceNumber ?? "—"}',
                    ),
                    _MetaRow(
                      label: 'DATE',
                      value: receipt.sale.createdOn?.split(' ').first ?? '—',
                    ),
                    const SizedBox(height: DsSpacing.md),
                    const Divider(height: 1, color: DsColors.divider),
                    const SizedBox(height: DsSpacing.md),
                    for (final item in receipt.items) ...[
                      Builder(builder: (_) {
                        final invItem = inventoryProvider.items.firstWhere(
                          (i) => i.id == item.itemId,
                          orElse: () => JewelleryItemModel(name: 'Item'),
                        );
                        return Padding(
                          padding:
                              const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(invItem.name ?? 'Item',
                                  style: DsType.bodyStrong()),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${item.weight}g × ${item.quantity}',
                                    style: DsType.small(
                                      color: DsColors.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    'Rs ${item.price?.toStringAsFixed(0)}',
                                    style: DsType.bodyStrong(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: DsSpacing.md),
                    const Divider(height: 1, color: DsColors.divider),
                    const SizedBox(height: DsSpacing.md),
                    _SummaryRow(
                      label: 'Subtotal',
                      value:
                          'Rs ${receipt.sale.totalAmount?.toStringAsFixed(0) ?? "0"}',
                    ),
                    _SummaryRow(
                      label: 'Discount',
                      value:
                          'Rs ${receipt.sale.discount?.toStringAsFixed(0) ?? "0"}',
                    ),
                    _SummaryRow(
                      label: 'Grand total',
                      value:
                          'Rs ${receipt.sale.finalAmount?.toStringAsFixed(0) ?? "0"}',
                      bold: true,
                    ),
                    _SummaryRow(
                      label: 'Paid',
                      value: 'Rs ${receipt.totalPaid.toStringAsFixed(0)}',
                      tone: DsColors.success,
                    ),
                    _SummaryRow(
                      label: 'Remaining',
                      value: 'Rs ${receipt.remaining.toStringAsFixed(0)}',
                      tone: DsColors.danger,
                    ),
                  ],
                ),
              ),
            ),
            // Footer
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DsSpacing.lg,
                vertical: DsSpacing.md,
              ),
              decoration: const BoxDecoration(
                color: DsColors.surface1,
                border: Border(
                  top: BorderSide(color: DsColors.border),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton.ghost(
                      label: 'Close',
                      onPressed: () => Navigator.pop(context),
                      fullWidth: true,
                    ),
                  ),
                  const SizedBox(width: DsSpacing.sm),
                  Expanded(
                    child: AppButton.primary(
                      label: 'Print',
                      icon: Icons.print_rounded,
                      onPressed: () => _printLogic(context, receipt),
                      fullWidth: true,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _printLogic(
    BuildContext context,
    SaleReceiptViewModel receipt,
  ) async {
    final stp = context.read<SettingsProvider>();
    final ip = context.read<InventoryProvider>();
    final cp = context.read<CustomerProvider>();

    CustomerModel? customer;
    try {
      customer = cp.customers.firstWhere(
        (c) => c.id == receipt.sale.customerId,
      );
    } catch (_) {}

    final receiptData = ReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      invoiceNumber: receipt.sale.invoiceNumber,
      date: receipt.sale.createdOn?.split('T').first ?? '',
      customerName: customer?.name,
      customerPhone: customer?.phone,
      receiptTitle: 'SALES INVOICE',
      paymentStatus: receipt.sale.paymentStatus,
      items: receipt.items.map((item) {
        final inv = ip.items.firstWhere(
          (i) => i.id == item.itemId,
          orElse: () => JewelleryItemModel(name: 'Item'),
        );
        return ReceiptLineItem(
          name: inv.name ?? 'Item',
          detail:
              '${(item.weight ?? 0).toStringAsFixed(1)}g × ${item.quantity ?? 1}',
          price: item.price ?? 0,
        );
      }).toList(),
      subTotal: receipt.sale.totalAmount ?? 0,
      discount: receipt.sale.discount ?? 0,
      grandTotal: receipt.sale.finalAmount ?? 0,
      paidAmount: receipt.totalPaid,
      remaining: receipt.remaining,
    );

    try {
      final bytes = await ReceiptPdfService.generateWithPrinterType(
        receiptData,
        printerType: 'A4',
      );
      await Printing.layoutPdf(
        name: 'Receipt_${receipt.sale.invoiceNumber}',
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: DsType.label(color: DsColors.textSecondary)),
          Text(value, style: DsType.smallStrong()),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.tone,
  });
  final String label;
  final String value;
  final bool bold;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: bold
                ? DsType.bodyStrong()
                : DsType.body(color: DsColors.textSecondary),
          ),
          Text(
            value,
            style: bold
                ? DsType.bodyStrong(color: tone)
                : DsType.body(color: tone),
          ),
        ],
      ),
    );
  }
}
