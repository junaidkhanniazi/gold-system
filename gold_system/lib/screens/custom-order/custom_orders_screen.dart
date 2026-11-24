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
import '../../models/custom_order.dart';
import '../../models/customer_model.dart';
import '../../models/karigar_model.dart';
import '../../providers/custom_order_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/karigar_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/custom_order_receipt_pdf_service.dart';
import '../widgets/permission_guard.dart';
import 'add_custom_order_modal.dart';
import 'edit_custom_order_modal.dart';
import 'view_custom_order_modal.dart';

/// Modern Atelier Custom Orders list. Provider + receipt + WhatsApp flow
/// preserved 1-to-1 from the legacy screen.
class CustomOrdersScreen extends StatefulWidget {
  const CustomOrdersScreen({super.key});

  @override
  State<CustomOrdersScreen> createState() => _CustomOrdersScreenState();
}

class _CustomOrdersScreenState extends State<CustomOrdersScreen> {
  final _exporter = ReportExportService();
  static final _numberFmt = NumberFormat.decimalPattern();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final cp = context.read<CustomerProvider>();
      final kp = context.read<KarigarProvider>();
      final sp = context.read<SettingsProvider>();
      final op = context.read<CustomOrderProvider>();
      await cp.init();
      await kp.init();
      await sp.init();
      await cp.loadCustomers();
      await kp.loadKarigars();
      await sp.loadSettings();
      await op.loadOrders();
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

  KarigarModel? _findKarigar(List<KarigarModel> all, int? karigarId) {
    if (karigarId == null) return null;
    try {
      return all.firstWhere((k) => k.id == karigarId);
    } catch (_) {
      return null;
    }
  }

  CustomOrderReceiptData _buildReceiptData(
    CustomOrderModel order,
    CustomerModel? customer,
    KarigarModel? karigar,
    SettingsProvider stp,
  ) {
    return CustomOrderReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      orderId: order.id?.toString(),
      date: order.createdOn?.split('T').first ?? '',
      deliveryDate: order.deliveryDate,
      customerName: customer?.name ?? '-',
      customerPhone: customer?.phone,
      karigarName: karigar?.name ?? '-',
      itemDescription: order.designDetails,
      estimatedWeight: (order.estimatedWeight ?? 0).toDouble(),
      advancePaid: (order.advancePayment ?? 0).toDouble(),
      totalAmount: (order.advancePayment ?? 0).toDouble(),
      status: order.status,
      notes: null,
    );
  }

  Future<void> _handleSavePdf(
    CustomOrderModel order,
    CustomerModel? customer,
    KarigarModel? karigar,
  ) async {
    final stp = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await CustomOrderReceiptPdfService.generate(
        _buildReceiptData(order, customer, karigar, stp),
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Order_${order.id}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('PDF save failed: $e')));
    }
  }

  Future<void> _handleWhatsApp(
    CustomOrderModel order,
    CustomerModel? customer,
    KarigarModel? karigar,
  ) async {
    final stp = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final phone = customer?.phone.trim() ?? '';
    if (phone.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Phone number not available')),
      );
      return;
    }
    try {
      final bytes = await CustomOrderReceiptPdfService.generate(
        _buildReceiptData(order, customer, karigar, stp),
      );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/order_${order.id}.pdf');
      await file.writeAsBytes(bytes);
      await _openWhatsAppWithPdf(phone, file.path, stp.settings?.shopName);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('WhatsApp failed: $e')));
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
          'message': 'Custom Order Receipt from ${shopName ?? "Gold System"}',
        });
        return;
      } catch (_) {}
    }
    final encodedMsg = Uri.encodeComponent(
      'Custom Order Receipt from ${shopName ?? "Gold System"}',
    );
    final waUrl = Uri.parse(
      'whatsapp://send?phone=$cleanPhone&text=$encodedMsg',
    );
    if (await canLaunchUrl(waUrl)) {
      await launchUrl(waUrl);
    } else {
      throw Exception('WhatsApp app not found');
    }
  }

  List<List<dynamic>> _toExportRows(
    List<CustomOrderModel> rows,
    List<CustomerModel> customers,
    List<KarigarModel> karigars,
  ) {
    return [
      const [
        'Order ID',
        'Customer',
        'Karigar',
        'Weight',
        'Advance',
        'Delivery',
        'Status',
        'Sync',
      ],
      ...rows.map((o) {
        final c = _findCustomer(customers, o.customerId);
        final k = _findKarigar(karigars, o.karigarId);
        return [
          o.id ?? '-',
          c?.name ?? '-',
          k?.name ?? '-',
          (o.estimatedWeight ?? 0).toStringAsFixed(2),
          (o.advancePayment ?? 0).toStringAsFixed(0),
          _formatDate(o.deliveryDate),
          o.status ?? 'Pending',
          o.isSynced == 1 ? 'Synced' : 'Pending',
        ];
      }),
    ];
  }

  Future<void> _exportCsv(
    List<CustomOrderModel> rows,
    List<CustomerModel> customers,
    List<KarigarModel> karigars,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportCSV(
      'CustomOrderModels_Report',
      _toExportRows(rows, customers, karigars),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('CSV saved · ${file.path}')));
  }

  Future<void> _exportPdf(
    List<CustomOrderModel> rows,
    List<CustomerModel> customers,
    List<KarigarModel> karigars,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportPDF(
      'CustomOrderModels_Report',
      _toExportRows(rows, customers, karigars),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('PDF saved · ${file.path}')));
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

  @override
  Widget build(BuildContext context) {
    final op = context.watch<CustomOrderProvider>();
    final cp = context.watch<CustomerProvider>();
    final kp = context.watch<KarigarProvider>();
    final rows = op.filteredOrders;
    final total = op.orders.length;
    final unsynced = op.orders.where((o) => o.isSynced == 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Custom orders',
          subtitle: total == 0
              ? 'No custom orders yet'
              : '$total order${total == 1 ? '' : 's'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.customOrders,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () =>
                  _exportCsv(rows, cp.customers, kp.karigars),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () =>
                  _exportPdf(rows, cp.customers, kp.karigars),
            ),
            PermissionGuard(
              module: 'Work',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: op.isLoading,
                onPressed: op.isLoading
                    ? null
                    : () async {
                        // One engine for every sync (header pill and Sync page show
                        // its result); the old per-screen push could mark rows synced
                        // that never reached the other device.
                        await SyncService.syncAll(manual: true);
                        await op.loadOrders();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Work',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'New order',
                icon: Icons.add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddCustomOrderModal(),
                ),
              ),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search orders…',
          onChanged: op.setSearchQuery,
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<CustomOrderModel>(
            rows: rows,
            isLoading: op.isLoading,
            pageSize: 25,
            rowAccent: (o) => o.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.design_services_outlined,
              title: 'No custom orders match',
              body: 'Create a new bespoke order or refine your search.',
            ),
            columns: [
              AppTableColumn<CustomOrderModel>(
                label: 'Customer',
                flex: 2,
                sortBy: (o) {
                  final c = _findCustomer(cp.customers, o.customerId);
                  return (c?.name ?? '').toLowerCase();
                },
                cell: (o) {
                  final c = _findCustomer(cp.customers, o.customerId);
                  return Text(
                    c?.name ?? '—',
                    style: c == null
                        ? DsType.body(color: DsColors.textSecondary)
                        : DsType.bodyStrong(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );
                },
              ),
              AppTableColumn<CustomOrderModel>(
                label: 'Karigar',
                flex: 2,
                sortBy: (o) {
                  final k = _findKarigar(kp.karigars, o.karigarId);
                  return (k?.name ?? '').toLowerCase();
                },
                cell: (o) {
                  final k = _findKarigar(kp.karigars, o.karigarId);
                  return Text(
                    k?.name ?? '—',
                    style: k == null
                        ? DsType.body(color: DsColors.textSecondary)
                        : DsType.body(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );
                },
              ),
              AppTableColumn<CustomOrderModel>(
                label: 'Weight',
                width: 100,
                align: TextAlign.right,
                sortBy: (o) => o.estimatedWeight ?? 0,
                cell: (o) => Text(
                  '${(o.estimatedWeight ?? 0).toStringAsFixed(2)} g',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<CustomOrderModel>(
                label: 'Advance',
                width: 120,
                align: TextAlign.right,
                sortBy: (o) => o.advancePayment ?? 0,
                cell: (o) => Text(
                  'Rs ${_numberFmt.format((o.advancePayment ?? 0).round())}',
                  style: DsType.mono(weight: FontWeight.w600),
                ),
              ),
              AppTableColumn<CustomOrderModel>(
                label: 'Delivery',
                width: 130,
                sortBy: (o) => o.deliveryDate ?? '',
                cell: (o) => Text(
                  _formatDate(o.deliveryDate),
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
              AppTableColumn<CustomOrderModel>(
                label: 'Status',
                width: 130,
                sortBy: (o) => o.status ?? '',
                cell: (o) => _StatusChip(status: o.status),
              ),
              AppTableColumn<CustomOrderModel>(
                label: 'Sync',
                width: 100,
                cell: (o) => AppChip(
                  label: o.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: o.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
                ),
              ),
              AppTableColumn<CustomOrderModel>(
                label: '',
                width: 192,
                align: TextAlign.right,
                cell: (o) {
                  final c = _findCustomer(cp.customers, o.customerId);
                  final k = _findKarigar(kp.karigars, o.karigarId);
                  return _Actions(
                    onView: () => showDialog(
                      context: context,
                      builder: (_) => ViewCustomOrderModal(order: o),
                    ),
                    onWhatsApp: () => _handleWhatsApp(o, c, k),
                    onSavePdf: () => _handleSavePdf(o, c, k),
                    onEdit: () => showDialog(
                      context: context,
                      builder: (_) => EditCustomOrderModal(order: o),
                    ),
                    onDelete: () async {
                      final ok = await confirmDelete(
                        context,
                        title: 'Delete custom order?',
                        body: 'This will remove the order record permanently.',
                      );
                      if (ok) await op.deleteOrder(o.id!);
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
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String? status;

  @override
  Widget build(BuildContext context) {
    final raw = (status ?? '').trim();
    if (raw.isEmpty) {
      return AppChip(
        label: 'Pending',
        tone: AppChipTone.warning,
        dense: true,
      );
    }
    final lower = raw.toLowerCase();
    final AppChipTone tone;
    if (lower == 'completed' ||
        lower == 'done' ||
        lower == 'delivered') {
      tone = AppChipTone.success;
    } else if (lower == 'in_progress' ||
        lower == 'inprogress' ||
        lower == 'in progress' ||
        lower == 'working') {
      tone = AppChipTone.info;
    } else if (lower == 'cancelled' || lower == 'canceled') {
      tone = AppChipTone.danger;
    } else {
      tone = AppChipTone.warning;
    }
    final display = raw[0].toUpperCase() + raw.substring(1).toLowerCase();
    return AppChip(label: display, tone: tone, dense: true);
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.onView,
    required this.onWhatsApp,
    required this.onSavePdf,
    required this.onEdit,
    required this.onDelete,
  });

  final VoidCallback onView;
  final VoidCallback onWhatsApp;
  final VoidCallback onSavePdf;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        RowIconAction(
          icon: Icons.visibility_outlined,
          tooltip: 'View',
          onTap: onView,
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
          module: 'Work',
          action: PermissionAction.update,
          child: RowIconAction(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            onTap: onEdit,
          ),
        ),
        PermissionGuard(
          module: 'Work',
          action: PermissionAction.delete,
          child: RowIconAction(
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
