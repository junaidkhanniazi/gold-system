import 'package:assan_jewel/sync/sync_service.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:assan_jewel/core/app_icons.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/old_gold_purchase_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/old_gold_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/old_gold_receipt_pdf_service.dart';
import '../widgets/permission_guard.dart';
import 'add_old_gold_modal.dart';
import 'edit_old_gold_modal.dart';
import 'view_old_gold_modal.dart';

/// Modern Atelier Old Gold Purchases list.
///
/// Business behavior preserved 1-to-1:
/// • Provider load order (OldGold + Customer + Settings) on first frame.
/// • Receipt PDF + WhatsApp share use the same OldGoldReceiptPdfService.
/// • Add / Edit / View modals open identically.
class OldGoldScreen extends StatefulWidget {
  const OldGoldScreen({super.key});

  @override
  State<OldGoldScreen> createState() => _OldGoldScreenState();
}

class _OldGoldScreenState extends State<OldGoldScreen> {
  final _exporter = ReportExportService();
  static final _numberFmt = NumberFormat.decimalPattern();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final og = context.read<OldGoldProvider>();
      final cp = context.read<CustomerProvider>();
      final sp = context.read<SettingsProvider>();
      await og.init();
      await cp.init();
      await sp.init();
      await cp.loadCustomers();
      await og.loadPurchases();
      await sp.loadSettings();
    });
  }

  CustomerModel? _findCustomer(List<CustomerModel> all, int? customerId) {
    if (customerId == null) return null;
    try {
      return all.firstWhere((c) => c.id == customerId);
    } catch (_) {
      return null;
    }
  }

  OldGoldReceiptData _buildReceiptData(
    OldGoldPurchaseModel purchase,
    CustomerModel? customer,
    SettingsProvider stp,
  ) {
    final gross = (purchase.grossWeight ?? 0).toDouble();
    final stone = (purchase.stoneWeight ?? 0).toDouble();
    final finalW = (purchase.finalWeight ?? 0).toDouble();
    return OldGoldReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      purchaseId: purchase.id?.toString(),
      date: purchase.createdOn?.toString().split('T').first ?? '',
      customerName: customer?.name,
      customerPhone: customer?.phone,
      grossWeight: gross,
      deductions: stone,
      finalWeight: finalW,
      purity: purchase.purity,
      rateUsed: (purchase.rateUsed ?? 0).toDouble(),
      totalPaid: (purchase.totalPaid ?? 0).toDouble(),
      notes: null,
    );
  }

  Future<void> _handleSavePdf(
    OldGoldPurchaseModel purchase,
    CustomerModel? customer,
  ) async {
    final stp = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final receiptData = _buildReceiptData(purchase, customer, stp);
      final bytes = await OldGoldReceiptPdfService.generate(receiptData);
      await Printing.sharePdf(
        bytes: bytes,
        filename:
            'OldGold_${purchase.id ?? DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('PDF save failed: $e')));
    }
  }

  Future<void> _handleWhatsApp(
    OldGoldPurchaseModel purchase,
    CustomerModel? customer,
  ) async {
    final stp = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final phone = customer?.phone.trim() ?? '';
    if (phone.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('WhatsApp not available for this customer')),
      );
      return;
    }
    try {
      final receiptData = _buildReceiptData(purchase, customer, stp);
      final bytes = await OldGoldReceiptPdfService.generate(receiptData);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/old_gold_${purchase.id ?? DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      await file.writeAsBytes(bytes);
      await _openWhatsAppWithPdf(phone, file.path, stp.settings?.shopName);
    } catch (e) {
      if (!mounted) return;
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
          'message':
              'Old Gold Purchase Receipt from ${shopName ?? "Gold System"}',
        });
        return;
      } catch (_) {}
    }
    final encodedMsg = Uri.encodeComponent(
      'Old Gold Purchase Receipt from ${shopName ?? "Gold System"}',
    );
    final waUrl = Uri.parse(
      'whatsapp://send?phone=$cleanPhone&text=$encodedMsg',
    );
    if (await canLaunchUrl(waUrl)) {
      await launchUrl(waUrl);
    } else {
      throw Exception('WhatsApp app is required to share the receipt');
    }
  }

  List<List<dynamic>> _toExportRows(
    List<OldGoldPurchaseModel> rows,
    List<CustomerModel> customers,
  ) {
    return [
      const ['Customer', 'Pure Gold', 'Rate', 'Total Paid', 'Date', 'Status'],
      ...rows.map((r) {
        final c = _findCustomer(customers, r.customerId);
        return [
          c?.name ?? 'Walk-in',
          (r.finalWeight ?? 0).toStringAsFixed(2),
          (r.rateUsed ?? 0).toStringAsFixed(0),
          (r.totalPaid ?? 0).toStringAsFixed(0),
          r.createdOn?.split('T').first ?? '-',
          r.isSynced == 1 ? 'Synced' : 'Pending',
        ];
      }),
    ];
  }

  Future<void> _exportCsv(
    List<OldGoldPurchaseModel> rows,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportCSV(
      'OldGold_Report',
      _toExportRows(rows, customers),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('CSV saved · ${file.path}')));
  }

  Future<void> _exportPdf(
    List<OldGoldPurchaseModel> rows,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportPDF(
      'OldGold_Report',
      _toExportRows(rows, customers),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('PDF saved · ${file.path}')));
  }

  @override
  Widget build(BuildContext context) {
    final og = context.watch<OldGoldProvider>();
    final cp = context.watch<CustomerProvider>();
    final rows = og.filteredPurchases;
    final total = og.purchases.length;
    final unsynced = og.purchases.where((p) => p.isSynced == 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Old gold purchases',
          subtitle: total == 0
              ? 'No purchases recorded yet'
              : '$total purchase${total == 1 ? '' : 's'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.oldGold,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportCsv(rows, cp.customers),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportPdf(rows, cp.customers),
            ),
            PermissionGuard(
              module: 'Sales',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: og.isLoading,
                onPressed: og.isLoading
                    ? null
                    : () async {
                        // One engine for every sync (header pill and Sync page show
                        // its result); the old per-screen push could mark rows synced
                        // that never reached the other device.
                        await SyncService.syncAll(manual: true);
                        await og.loadPurchases();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Sales',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'Record purchase',
                icon: Icons.add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddOldGoldPurchaseModal(),
                ),
              ),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search by customer…',
          onChanged: (v) => og.setSearchQuery(v, cp.customers),
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<OldGoldPurchaseModel>(
            rows: rows,
            isLoading: og.isLoading,
            pageSize: 25,
            rowAccent: (r) => r.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.workspace_premium_outlined,
              title: 'No old gold purchases yet',
              body: 'Record your first scrap-gold purchase to track buy-backs here.',
            ),
            columns: [
              AppTableColumn<OldGoldPurchaseModel>(
                label: 'Customer',
                flex: 3,
                sortBy: (r) {
                  final c = _findCustomer(cp.customers, r.customerId);
                  return (c?.name ?? '').toLowerCase();
                },
                cell: (r) {
                  final c = _findCustomer(cp.customers, r.customerId);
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
              AppTableColumn<OldGoldPurchaseModel>(
                label: 'Pure Gold',
                width: 130,
                align: TextAlign.right,
                sortBy: (r) => r.finalWeight ?? 0,
                cell: (r) => Text(
                  '${(r.finalWeight ?? 0).toStringAsFixed(2)} g',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<OldGoldPurchaseModel>(
                label: 'Rate',
                width: 120,
                align: TextAlign.right,
                sortBy: (r) => r.rateUsed ?? 0,
                cell: (r) => Text(
                  'Rs ${_numberFmt.format((r.rateUsed ?? 0).round())}',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<OldGoldPurchaseModel>(
                label: 'Total due',
                width: 120,
                align: TextAlign.right,
                sortBy: (r) => r.totalPaid ?? 0,
                cell: (r) => Text(
                  'Rs ${_numberFmt.format((r.totalPaid ?? 0).round())}',
                  style: DsType.mono(weight: FontWeight.w600),
                ),
              ),
              AppTableColumn<OldGoldPurchaseModel>(
                label: 'Still to pay',
                width: 120,
                align: TextAlign.right,
                sortBy: (r) => r.remainingAmount ?? 0,
                cell: (r) => Text(
                  'Rs ${_numberFmt.format((r.remainingAmount ?? 0).round())}',
                  style: DsType.mono(
                    color: (r.remainingAmount ?? 0) > 0
                        ? DsColors.warning
                        : DsColors.textSecondary,
                  ),
                ),
              ),
              AppTableColumn<OldGoldPurchaseModel>(
                label: 'Date',
                width: 110,
                sortBy: (r) => r.createdOn ?? '',
                cell: (r) => Text(
                  _formatDate(r.createdOn),
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
              AppTableColumn<OldGoldPurchaseModel>(
                label: 'Payout',
                width: 100,
                cell: (r) {
                  final status = (r.paymentStatus ?? 'unpaid').toLowerCase();
                  final tone = status == 'paid'
                      ? AppChipTone.success
                      : status == 'partial'
                          ? AppChipTone.warning
                          : AppChipTone.danger;
                  return AppChip(
                    label: status,
                    tone: tone,
                    dense: true,
                    showDot: false,
                  );
                },
              ),
              AppTableColumn<OldGoldPurchaseModel>(
                label: 'Sync',
                width: 100,
                cell: (r) => AppChip(
                  label: r.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: r.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
                  showDot: false,
                ),
              ),
              AppTableColumn<OldGoldPurchaseModel>(
                label: '',
                width: 192,
                align: TextAlign.right,
                cell: (r) {
                  final c = _findCustomer(cp.customers, r.customerId);
                  return _Actions(
                    purchase: r,
                    customer: c,
                    onView: () => showDialog(
                      context: context,
                      builder: (_) =>
                          ViewOldGoldPurchaseModal(purchase: r),
                    ),
                    onWhatsApp: () => _handleWhatsApp(r, c),
                    onSavePdf: () => _handleSavePdf(r, c),
                    onEdit: () => showDialog(
                      context: context,
                      builder: (_) =>
                          EditOldGoldPurchaseModal(purchase: r),
                    ),
                    onDelete: () async {
                      final ok = await confirmDelete(
                        context,
                        title: 'Delete purchase?',
                        body:
                            'This will remove the old gold purchase record. The change will sync to the server next time you sync.',
                      );
                      if (ok) await og.deletePurchase(r.id!);
                    },
                  );
                },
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
      return DateFormat('d MMM').format(dt);
    } catch (_) {
      return raw.split('T').first;
    }
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.purchase,
    required this.customer,
    required this.onView,
    required this.onWhatsApp,
    required this.onSavePdf,
    required this.onEdit,
    required this.onDelete,
  });

  final OldGoldPurchaseModel purchase;
  final CustomerModel? customer;
  final VoidCallback onView;
  final VoidCallback onWhatsApp;
  final VoidCallback onSavePdf;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          PermissionGuard(
            module: 'Sales',
            action: PermissionAction.read,
            child: RowIconAction(
              icon: Icons.visibility_outlined,
              tooltip: 'View',
              onTap: onView,
            ),
          ),
          RowIconAction(
            icon: AppIcons.whatsapp,
            tooltip: 'Send via WhatsApp',
            tone: const Color(0xFF25D366),
            isFontAwesome: true,
            onTap: onWhatsApp,
          ),
          RowIconAction(
            icon: Icons.picture_as_pdf_outlined,
            tooltip: 'Save PDF',
            onTap: onSavePdf,
          ),
          PermissionGuard(
            module: 'Sales',
            action: PermissionAction.update,
            child: RowIconAction(
              icon: Icons.edit_outlined,
              tooltip: 'Edit',
              onTap: onEdit,
            ),
          ),
          PermissionGuard(
            module: 'Sales',
            action: PermissionAction.delete,
            child: RowIconAction(
              icon: Icons.delete_outline_rounded,
              tooltip: 'Delete',
              tone: DsColors.danger,
              onTap: onDelete,
            ),
          ),
        ],
      ),
    );
  }
}
