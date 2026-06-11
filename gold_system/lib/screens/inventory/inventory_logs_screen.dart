import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/inventory_log_model.dart';
import '../../providers/inventory_provider.dart';

/// Read-only audit trail of inventory changes (create / update / delete).
/// Uses [InventoryProvider.logs] + `syncUnsyncedLogs()` exactly as before.
class InventoryLogsScreen extends StatefulWidget {
  const InventoryLogsScreen({super.key});

  @override
  State<InventoryLogsScreen> createState() => _InventoryLogsScreenState();
}

class _InventoryLogsScreenState extends State<InventoryLogsScreen> {
  final _exporter = ReportExportService();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final p = context.read<InventoryProvider>();
      await p.init();
      await p.loadLogs();
    });
  }

  List<List<dynamic>> _toExportRows(List<InventoryLogModel> rows) {
    return [
      const ['Item ID', 'Action', 'Qty', 'Weight', 'Date', 'Status'],
      ...rows.map((l) => [
            l.itemId,
            l.action,
            l.quantity,
            l.weight,
            l.createdOn ?? '-',
            l.isSynced == 1 ? 'Synced' : 'Pending',
          ]),
    ];
  }

  Future<void> _exportCsv(List<InventoryLogModel> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportCSV(
      'Inventory_Logs',
      _toExportRows(rows),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('CSV saved · ${file.path}')));
  }

  Future<void> _exportPdf(List<InventoryLogModel> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportPDF(
      'Inventory_Logs',
      _toExportRows(rows),
    );
    if (!mounted) return;
    messenger
        .showSnackBar(SnackBar(content: Text('PDF saved · ${file.path}')));
  }

  List<InventoryLogModel> _filter(List<InventoryLogModel> rows) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return rows;
    return rows.where((l) {
      if (l.action.toLowerCase().contains(q)) return true;
      if (l.itemId.toString().contains(q)) return true;
      return false;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<InventoryProvider>();
    final logs = _filter(p.logs);
    final total = p.logs.length;
    final unsynced = p.logs.where((l) => l.isSynced == 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Inventory logs',
          subtitle: total == 0
              ? 'No activity yet'
              : '$total log entr${total == 1 ? 'y' : 'ies'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ' · all synced'}',
          actions: [
            ScreenGuides.inventoryLogs,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportCsv(logs),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportPdf(logs),
            ),
            AppButton.secondary(
              label: 'Sync',
              icon: Icons.cloud_sync_outlined,
              size: AppButtonSize.sm,
              isLoading: p.isLoading,
              onPressed: p.isLoading
                  ? null
                  : () async {
                      await p.syncUnsyncedLogs();
                      await p.loadLogs();
                    },
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Filter by action or item ID…',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<InventoryLogModel>(
            rows: logs,
            isLoading: p.isLoading,
            pageSize: 25,
            initialSortColumn: 4,
            initialSortAsc: false,
            rowAccent: (l) => l.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.history_rounded,
              title: 'No inventory activity yet',
              body:
                  'Every add, edit, and delete on items will appear here as an audit trail.',
            ),
            columns: [
              AppTableColumn<InventoryLogModel>(
                label: 'Item ID',
                width: 110,
                sortBy: (l) => l.itemId,
                cell: (l) => Text(
                  '#${l.itemId}',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<InventoryLogModel>(
                label: 'Action',
                width: 130,
                sortBy: (l) => l.action,
                cell: (l) => _ActionChip(action: l.action),
              ),
              AppTableColumn<InventoryLogModel>(
                label: 'Qty',
                width: 80,
                align: TextAlign.right,
                sortBy: (l) => l.quantity,
                cell: (l) => Text(
                  '${l.quantity}',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<InventoryLogModel>(
                label: 'Weight',
                width: 110,
                align: TextAlign.right,
                sortBy: (l) => l.weight,
                cell: (l) => Text(
                  '${l.weight} g',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<InventoryLogModel>(
                label: 'Date',
                flex: 2,
                sortBy: (l) => l.createdOn ?? '',
                cell: (l) => Text(
                  _formatDateTime(l.createdOn),
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
              AppTableColumn<InventoryLogModel>(
                label: 'Status',
                width: 110,
                cell: (l) => AppChip(
                  label: l.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: l.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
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

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.action});
  final String action;

  @override
  Widget build(BuildContext context) {
    final lower = action.toLowerCase();
    final AppChipTone tone;
    if (lower == 'create' || lower == 'add' || lower == 'created') {
      tone = AppChipTone.success;
    } else if (lower == 'update' || lower == 'edit' || lower == 'updated') {
      tone = AppChipTone.info;
    } else if (lower == 'delete' || lower == 'remove' || lower == 'deleted') {
      tone = AppChipTone.danger;
    } else {
      tone = AppChipTone.neutral;
    }
    return AppChip(
      label: action.isEmpty
          ? '—'
          : (action[0].toUpperCase() + action.substring(1)),
      tone: tone,
      dense: true,
    );
  }
}
