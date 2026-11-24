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
import '../../models/exchange_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/exchange_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/exchange_receipt_pdf_service.dart';
import '../widgets/permission_guard.dart';
import 'add_exchange_modal.dart';
import 'edit_exchange_modal.dart';
import 'view_exchange_model.dart';

/// Modern Atelier Gold Exchange list.
///
/// Note: the legacy screen grouped exchanges by customer in a custom card
/// layout. The new design uses a flat sortable table — sorting by customer
/// achieves the same view, and the table pattern is consistent with the
/// rest of the product. The PDF + WhatsApp + Edit/Delete flows are
/// preserved 1-to-1.
class ExchangeScreen extends StatefulWidget {
  const ExchangeScreen({super.key});

  @override
  State<ExchangeScreen> createState() => _ExchangeScreenState();
}

class _ExchangeScreenState extends State<ExchangeScreen> {
  final _exporter = ReportExportService();
  static final _numberFmt = NumberFormat.decimalPattern();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final ex = context.read<ExchangeProvider>();
      final cp = context.read<CustomerProvider>();
      final sp = context.read<SettingsProvider>();
      await ex.init();
      await cp.init();
      await sp.init();
      await cp.loadCustomers();
      await sp.loadSettings();
      await ex.loadExchanges();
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

  // ── Receipt + share (preserved) ───────────────────────────────────
  ExchangeReceiptData _buildReceiptData(
    ExchangeModel exchange,
    CustomerModel? customer,
    SettingsProvider stp,
  ) {
    return ExchangeReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      exchangeId: exchange.id?.toString(),
      date: exchange.createdOn?.split('T').first ?? '',
      customerName: customer?.name,
      customerPhone: customer?.phone,
      oldGoldWeight: exchange.oldGoldWeight ?? 0,
      oldGoldPurity: exchange.oldGoldPurity,
      oldGoldRate: exchange.oldGoldRate ?? 0,
      oldGoldValue: exchange.oldGoldValue ?? 0,
      newItemPrice: exchange.newItemPrice ?? 0,
      balanceAmount: exchange.balanceAmount ?? 0,
      notes: exchange.notes,
    );
  }

  Future<void> _handleSavePdf(
    ExchangeModel exchange,
    CustomerModel? customer,
  ) async {
    final stp = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await ExchangeReceiptPdfService.generate(
        _buildReceiptData(exchange, customer, stp),
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Exchange_${exchange.id}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('PDF failed: $e')));
    }
  }

  Future<void> _handleWhatsApp(
    ExchangeModel exchange,
    CustomerModel? customer,
  ) async {
    final stp = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final phone = customer?.phone.trim() ?? '';
    if (phone.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('WhatsApp not available for this phone')),
      );
      return;
    }
    try {
      final bytes = await ExchangeReceiptPdfService.generate(
        _buildReceiptData(exchange, customer, stp),
      );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/exchange_${exchange.id}.pdf');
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
          'message': 'Exchange Receipt from ${shopName ?? "Gold System"}',
        });
        return;
      } catch (_) {}
    }
    final encodedMsg = Uri.encodeComponent(
      'Exchange Receipt from ${shopName ?? "Gold System"}',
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

  // ── Export ─────────────────────────────────────────────────────────
  List<List<dynamic>> _toExportRows(
    List<ExchangeModel> rows,
    List<CustomerModel> customers,
  ) {
    return [
      const [
        'Customer',
        'Old Weight',
        'Old Value',
        'New Item Price',
        'Balance',
        'Date',
        'Status',
      ],
      ...rows.map((e) {
        final c = _findCustomer(customers, e.customerId);
        return [
          c?.name ?? 'Walk-in',
          (e.oldGoldWeight ?? 0).toStringAsFixed(2),
          (e.oldGoldValue ?? 0).toStringAsFixed(0),
          (e.newItemPrice ?? 0).toStringAsFixed(0),
          (e.balanceAmount ?? 0).toStringAsFixed(0),
          e.createdOn?.split('T').first ?? '-',
          e.isSynced == 1 ? 'Synced' : 'Pending',
        ];
      }),
    ];
  }

  Future<void> _exportCsv(
    List<ExchangeModel> rows,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportCSV(
      'Exchanges_Report',
      _toExportRows(rows, customers),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('CSV saved · ${file.path}')));
  }

  Future<void> _exportPdf(
    List<ExchangeModel> rows,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportPDF(
      'Exchanges_Report',
      _toExportRows(rows, customers),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('PDF saved · ${file.path}')));
  }

  // ── Build ──────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final ex = context.watch<ExchangeProvider>();
    final cp = context.watch<CustomerProvider>();
    final rows = ex.filteredExchanges;
    final total = ex.exchanges.length;
    final unsynced = ex.exchanges.where((e) => e.isSynced == 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Gold exchange',
          subtitle: total == 0
              ? 'No exchanges recorded yet'
              : '$total exchange${total == 1 ? '' : 's'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.exchange,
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
                isLoading: ex.isLoading,
                onPressed: ex.isLoading
                    ? null
                    : () async {
                        // One engine for every sync (header pill and Sync page show
                        // its result); the old per-screen push could mark rows synced
                        // that never reached the other device.
                        await SyncService.syncAll(manual: true);
                        await ex.loadExchanges();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Sales',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'New exchange',
                icon: Icons.swap_horiz_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddExchangeModal(),
                ),
              ),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search by customer or balance…',
          onChanged: (v) => ex.setSearchQuery(v, cp.customers),
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<ExchangeModel>(
            rows: rows,
            isLoading: ex.isLoading,
            pageSize: 25,
            rowAccent: (e) => e.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.swap_horiz_rounded,
              title: 'No exchanges yet',
              body: 'Record an old-for-new gold swap to start tracking exchanges.',
            ),
            columns: [
              AppTableColumn<ExchangeModel>(
                label: 'Customer',
                flex: 3,
                sortBy: (e) {
                  final c = _findCustomer(cp.customers, e.customerId);
                  return (c?.name ?? '').toLowerCase();
                },
                cell: (e) {
                  final c = _findCustomer(cp.customers, e.customerId);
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
              AppTableColumn<ExchangeModel>(
                label: 'Old Gold',
                width: 140,
                align: TextAlign.right,
                sortBy: (e) => e.oldGoldValue ?? 0,
                cell: (e) {
                  final wt = e.oldGoldWeight ?? 0;
                  final val = (e.oldGoldValue ?? 0).round();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Rs ${_numberFmt.format(val)}',
                        style: DsType.mono(weight: FontWeight.w600),
                      ),
                      Text(
                        '${wt.toStringAsFixed(2)} g',
                        style: DsType.small(color: DsColors.textSecondary),
                      ),
                    ],
                  );
                },
              ),
              AppTableColumn<ExchangeModel>(
                label: 'New Item',
                width: 130,
                align: TextAlign.right,
                sortBy: (e) => e.newItemPrice ?? 0,
                cell: (e) => Text(
                  'Rs ${_numberFmt.format((e.newItemPrice ?? 0).round())}',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<ExchangeModel>(
                label: 'Balance',
                width: 130,
                align: TextAlign.right,
                sortBy: (e) => e.balanceAmount ?? 0,
                cell: (e) {
                  final bal = e.balanceAmount ?? 0;
                  final color = bal > 0
                      ? DsColors.warning
                      : bal < 0
                          ? DsColors.danger
                          : DsColors.textSecondary;
                  return Text(
                    bal == 0
                        ? '—'
                        : 'Rs ${_numberFmt.format(bal.round())}',
                    style: DsType.mono(weight: FontWeight.w600)
                        .copyWith(color: color),
                  );
                },
              ),
              AppTableColumn<ExchangeModel>(
                label: 'Date',
                width: 110,
                sortBy: (e) => e.createdOn ?? '',
                cell: (e) => Text(
                  _formatDate(e.createdOn),
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
              AppTableColumn<ExchangeModel>(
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
              AppTableColumn<ExchangeModel>(
                label: '',
                width: 192,
                align: TextAlign.right,
                cell: (e) {
                  final c = _findCustomer(cp.customers, e.customerId);
                  return _Actions(
                    onView: () => showDialog(
                      context: context,
                      builder: (_) => ExchangeViewModal(exchange: e),
                    ),
                    onWhatsApp: () => _handleWhatsApp(e, c),
                    onSavePdf: () => _handleSavePdf(e, c),
                    onEdit: () => showDialog(
                      context: context,
                      builder: (_) => EditExchangeModal(exchange: e),
                    ),
                    onDelete: () async {
                      final ok = await confirmDelete(
                        context,
                        title: 'Delete exchange?',
                        body:
                            'This will remove the exchange record permanently.',
                      );
                      if (ok) await ex.deleteExchange(e.id!);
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
    );
  }
}
