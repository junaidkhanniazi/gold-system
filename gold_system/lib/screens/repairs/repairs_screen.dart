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
import '../../models/repair_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/repair_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/repair_receipt_pdf_service.dart';
import '../widgets/permission_guard.dart';
import 'add_repair_modal.dart';
import 'edit_repair_modal.dart';
import 'view_repair_modal.dart';

/// Modern Atelier Repairs list. Same provider hooks, same modals,
/// PDF + WhatsApp logic preserved 1-to-1.
class RepairsScreen extends StatefulWidget {
  const RepairsScreen({super.key});

  @override
  State<RepairsScreen> createState() => _RepairsScreenState();
}

class _RepairsScreenState extends State<RepairsScreen> {
  final _exporter = ReportExportService();
  static final _numberFmt = NumberFormat.decimalPattern();

  DateRangeValue _dateRange = DateRangeValue.all();
  String? _statusFilter;

  int get _activeFilterCount =>
      (_dateRange.isAll ? 0 : 1) + (_statusFilter == null ? 0 : 1);

  void _clearFilters() {
    setState(() {
      _dateRange = DateRangeValue.all();
      _statusFilter = null;
    });
  }

  List<RepairModel> _applyFilters(List<RepairModel> rows) {
    return rows.where((r) {
      if (!_dateRange.isAll) {
        DateTime? when;
        try {
          if ((r.createdOn ?? '').isNotEmpty) {
            when = DateTime.parse(r.createdOn!);
          }
        } catch (_) {}
        if (!_dateRange.matches(when)) return false;
      }
      if (_statusFilter != null) {
        final s = (r.status ?? '').toLowerCase();
        if (_statusFilter == 'pending' &&
            !(s.isEmpty || s == 'pending' || s == 'new')) {
          return false;
        }
        if (_statusFilter == 'in_progress' &&
            !(s == 'in_progress' ||
                s == 'inprogress' ||
                s == 'in progress' ||
                s == 'working')) {
          return false;
        }
        if (_statusFilter == 'completed' &&
            !(s == 'completed' || s == 'done' || s == 'delivered')) {
          return false;
        }
        if (_statusFilter == 'cancelled' &&
            !(s == 'cancelled' || s == 'canceled')) {
          return false;
        }
      }
      return true;
    }).toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final cp = context.read<CustomerProvider>();
      final sp = context.read<SettingsProvider>();
      final rp = context.read<RepairProvider>();
      await cp.init();
      await sp.init();
      await cp.loadCustomers();
      await sp.loadSettings();
      await rp.loadRepairs();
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

  RepairReceiptData _buildReceiptData(
    RepairModel repair,
    CustomerModel? customer,
    SettingsProvider stp,
  ) {
    return RepairReceiptData(
      shopName: stp.settings?.shopName,
      shopPhone: stp.settings?.shopPhone,
      shopAddress: stp.settings?.shopAddress,
      currency: stp.settings?.currency ?? 'Rs',
      repairId: repair.id?.toString(),
      date: repair.createdOn?.split('T').first ?? '',
      customerName: customer?.name,
      customerPhone: customer?.phone,
      itemDescription: repair.itemDescription,
      weight: repair.weight ?? 0,
      charges: repair.charges ?? 0,
      status: repair.status,
      notes: repair.problem,
    );
  }

  Future<void> _handleSavePdf(
    RepairModel repair,
    CustomerModel? customer,
  ) async {
    final stp = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await RepairReceiptPdfService.generate(
        _buildReceiptData(repair, customer, stp),
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Repair_${repair.id}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('PDF failed: $e')));
    }
  }

  Future<void> _handleWhatsApp(
    RepairModel repair,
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
      final bytes = await RepairReceiptPdfService.generate(
        _buildReceiptData(repair, customer, stp),
      );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/repair_${repair.id}.pdf');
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
          'message': 'Repair Receipt from ${shopName ?? "Gold System"}',
        });
        return;
      } catch (_) {}
    }
    final encodedMsg = Uri.encodeComponent(
      'Repair Receipt from ${shopName ?? "Gold System"}',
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
    List<RepairModel> rows,
    List<CustomerModel> customers,
  ) {
    return [
      const ['Customer', 'Item', 'Weight', 'Charges', 'Status', 'Date', 'Sync'],
      ...rows.map((r) {
        final c = _findCustomer(customers, r.customerId);
        return [
          c?.name ?? '-',
          r.itemDescription ?? '-',
          (r.weight ?? 0).toStringAsFixed(2),
          (r.charges ?? 0).toStringAsFixed(0),
          r.status ?? '-',
          r.createdOn?.split('T').first ?? '-',
          r.isSynced == 1 ? 'Synced' : 'Pending',
        ];
      }),
    ];
  }

  Future<void> _exportCsv(
    List<RepairModel> rows,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportCSV(
      'Repairs_Report',
      _toExportRows(rows, customers),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('CSV saved · ${file.path}')));
  }

  Future<void> _exportPdf(
    List<RepairModel> rows,
    List<CustomerModel> customers,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportPDF(
      'Repairs_Report',
      _toExportRows(rows, customers),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('PDF saved · ${file.path}')));
  }

  @override
  Widget build(BuildContext context) {
    final rp = context.watch<RepairProvider>();
    final cp = context.watch<CustomerProvider>();
    final rows = _applyFilters(rp.filteredRepairs);
    final total = rp.repairs.length;
    final unsynced = rp.repairs.where((r) => r.isSynced == 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Repairs',
          subtitle: total == 0
              ? 'No repairs logged yet'
              : '$total repair${total == 1 ? '' : 's'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.repairs,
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
              module: 'Work',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: rp.isLoading,
                onPressed: rp.isLoading
                    ? null
                    : () async {
                        // One engine for every sync (header pill and Sync page show
                        // its result); the old per-screen push could mark rows synced
                        // that never reached the other device.
                        await SyncService.syncAll(manual: true);
                        await rp.loadRepairs();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Work',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'New repair',
                icon: Icons.add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddRepairModal(),
                ),
              ),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search repairs…',
          onChanged: rp.setSearchQuery,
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
                  value: 'pending',
                  label: 'Pending',
                  icon: Icons.schedule_rounded,
                ),
                FilterOption(
                  value: 'in_progress',
                  label: 'In progress',
                  icon: Icons.build_circle_outlined,
                ),
                FilterOption(
                  value: 'completed',
                  label: 'Completed',
                  icon: Icons.check_circle_outline_rounded,
                ),
                FilterOption(
                  value: 'cancelled',
                  label: 'Cancelled',
                  icon: Icons.cancel_outlined,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<RepairModel>(
            rows: rows,
            isLoading: rp.isLoading,
            pageSize: 25,
            rowAccent: (r) => r.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.build_outlined,
              title: 'No repairs match',
              body: 'Log a new repair or refine your search.',
            ),
            columns: [
              AppTableColumn<RepairModel>(
                label: 'Customer',
                flex: 2,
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
              AppTableColumn<RepairModel>(
                label: 'Item',
                flex: 3,
                sortBy: (r) => (r.itemDescription ?? '').toLowerCase(),
                cell: (r) => Text(
                  r.itemDescription ?? '—',
                  style: DsType.body(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppTableColumn<RepairModel>(
                label: 'Weight',
                width: 100,
                align: TextAlign.right,
                sortBy: (r) => r.weight ?? 0,
                cell: (r) => Text(
                  '${(r.weight ?? 0).toStringAsFixed(2)} g',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<RepairModel>(
                label: 'Charges',
                width: 120,
                align: TextAlign.right,
                sortBy: (r) => r.charges ?? 0,
                cell: (r) => Text(
                  'Rs ${_numberFmt.format((r.charges ?? 0).round())}',
                  style: DsType.mono(weight: FontWeight.w600),
                ),
              ),
              AppTableColumn<RepairModel>(
                label: 'Status',
                width: 130,
                sortBy: (r) => r.status ?? '',
                cell: (r) => _StatusChip(status: r.status),
              ),
              AppTableColumn<RepairModel>(
                label: 'Sync',
                width: 100,
                cell: (r) => AppChip(
                  label: r.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: r.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
                ),
              ),
              AppTableColumn<RepairModel>(
                label: '',
                width: 192,
                align: TextAlign.right,
                cell: (r) {
                  final c = _findCustomer(cp.customers, r.customerId);
                  return _Actions(
                    onView: () => showDialog(
                      context: context,
                      builder: (_) => ViewRepairModal(repair: r),
                    ),
                    onWhatsApp: () => _handleWhatsApp(r, c),
                    onSavePdf: () => _handleSavePdf(r, c),
                    onEdit: () => showDialog(
                      context: context,
                      builder: (_) => EditRepairModal(repair: r),
                    ),
                    onDelete: () async {
                      final ok = await confirmDelete(
                        context,
                        title: 'Delete repair?',
                        body:
                            'This will remove the repair record permanently.',
                      );
                      if (ok) await rp.deleteRepair(r.id!);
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
        PermissionGuard(
          module: 'Work',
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
