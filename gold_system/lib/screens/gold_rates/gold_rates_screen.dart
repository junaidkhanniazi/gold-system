import 'package:assan_jewel/sync/sync_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/gold_rate_model.dart';
import '../../providers/gold_rate_provider.dart';
import '../widgets/permission_guard.dart';
import 'add_gold_rate_modal.dart';
import 'edit_gold_rate_modal.dart';

/// Modern Atelier Gold Rates list. Replaces the legacy DataTable plus the
/// date-picker filter with a calmer toolbar.
class GoldRatesScreen extends StatefulWidget {
  const GoldRatesScreen({super.key});

  @override
  State<GoldRatesScreen> createState() => _GoldRatesScreenState();
}

class _GoldRatesScreenState extends State<GoldRatesScreen> {
  final _exporter = ReportExportService();
  DateTime? _filterDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final p = context.read<GoldRateProvider>();
      await p.init();
      await p.loadRates();
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _filterDate = picked);
  }

  bool _matchesDate(GoldRateModel r) {
    if (_filterDate == null) return true;
    final created = r.createdOn;
    if (created == null || created.isEmpty) return false;
    try {
      final dt = DateTime.parse(created);
      return dt.year == _filterDate!.year &&
          dt.month == _filterDate!.month &&
          dt.day == _filterDate!.day;
    } catch (_) {
      return false;
    }
  }

  List<List<dynamic>> _toExportRows(List<GoldRateModel> rows) {
    return [
      const ['24K', '22K', '21K', 'Silver', 'Date', 'Status'],
      ...rows.map((r) => [
            r.rate24k.toStringAsFixed(0),
            r.rate22k.toStringAsFixed(0),
            r.rate21k.toStringAsFixed(0),
            r.silverRate.toStringAsFixed(0),
            r.createdOn ?? '-',
            r.isSynced == 1 ? 'Synced' : 'Pending',
          ]),
    ];
  }

  Future<void> _exportCsv(List<GoldRateModel> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportCSV('GoldRates_Report', _toExportRows(rows));
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text('CSV saved · ${file.path}')));
  }

  Future<void> _exportPdf(List<GoldRateModel> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await _exporter.exportPDF('GoldRates_Report', _toExportRows(rows));
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text('PDF saved · ${file.path}')));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<GoldRateProvider>();
    final all = p.rates;
    final rows = all.where(_matchesDate).toList();
    final unsynced = all.where((r) => r.isSynced == 0).length;
    final dateLabel = _filterDate == null
        ? 'All dates'
        : DateFormat('d MMM yyyy').format(_filterDate!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Gold rates',
          subtitle: all.isEmpty
              ? 'No rate history yet'
              : '${all.length} entr${all.length == 1 ? 'y' : 'ies'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.goldRates,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportCsv(rows),
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportPdf(rows),
            ),
            PermissionGuard(
              module: 'Inventory',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: p.isLoading,
                onPressed: p.isLoading
                    ? null
                    : () async {
                        // One engine for every sync (header pill and Sync page show
                        // its result); the old per-screen push could mark rows synced
                        // that never reached the other device.
                        await SyncService.syncAll(manual: true);
                        await p.loadRates();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Inventory',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'Update rate',
                icon: Icons.add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddGoldRateModal(),
                ),
              ),
            ),
          ],
        ),
        Row(
          children: [
            AppButton.secondary(
              label: dateLabel,
              icon: Icons.calendar_today_rounded,
              size: AppButtonSize.sm,
              onPressed: _pickDate,
            ),
            if (_filterDate != null) ...[
              const SizedBox(width: DsSpacing.sm),
              AppButton.ghost(
                label: 'Clear',
                icon: Icons.close_rounded,
                size: AppButtonSize.sm,
                onPressed: () => setState(() => _filterDate = null),
              ),
            ],
            const SizedBox(width: DsSpacing.lg),
            Text(
              '${rows.length} matching',
              style: DsType.small(color: DsColors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<GoldRateModel>(
            rows: rows,
            isLoading: p.isLoading,
            pageSize: 25,
            initialSortColumn: 4,
            initialSortAsc: false,
            rowAccent: (r) => r.isSynced == 1 ? null : DsColors.warning,
            emptyState: EmptyState(
              icon: Icons.attach_money_rounded,
              title: _filterDate == null
                  ? 'No rates yet'
                  : 'No rates for that day',
              body: _filterDate == null
                  ? 'Update gold rates daily so sales and exchanges use the right pricing.'
                  : 'Try another date or clear the filter.',
            ),
            columns: [
              AppTableColumn<GoldRateModel>(
                label: '24K',
                width: 130,
                align: TextAlign.right,
                sortBy: (r) => r.rate24k,
                cell: (r) => _RateCell(value: r.rate24k, label: '24K'),
              ),
              AppTableColumn<GoldRateModel>(
                label: '22K',
                width: 130,
                align: TextAlign.right,
                sortBy: (r) => r.rate22k,
                cell: (r) => _RateCell(value: r.rate22k, label: '22K', highlight: true),
              ),
              AppTableColumn<GoldRateModel>(
                label: '21K',
                width: 130,
                align: TextAlign.right,
                sortBy: (r) => r.rate21k,
                cell: (r) => _RateCell(value: r.rate21k, label: '21K'),
              ),
              AppTableColumn<GoldRateModel>(
                label: 'Silver',
                width: 130,
                align: TextAlign.right,
                sortBy: (r) => r.silverRate,
                cell: (r) => _RateCell(value: r.silverRate, label: 'Silver'),
              ),
              AppTableColumn<GoldRateModel>(
                label: 'Date',
                flex: 2,
                sortBy: (r) => r.createdOn ?? '',
                cell: (r) => Text(
                  _formatDateTime(r.createdOn),
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ),
              AppTableColumn<GoldRateModel>(
                label: 'Status',
                width: 110,
                cell: (r) => AppChip(
                  label: r.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: r.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
                ),
              ),
              AppTableColumn<GoldRateModel>(
                label: '',
                width: 70,
                align: TextAlign.right,
                cell: (r) => PermissionGuard(
                  module: 'Inventory',
                  action: PermissionAction.update,
                  child: RowIconAction(
                    icon: Icons.edit_outlined,
                    tooltip: 'Edit',
                    onTap: () => showDialog(
                      context: context,
                      builder: (_) => EditGoldRateModal(rate: r),
                    ),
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

class _RateCell extends StatelessWidget {
  const _RateCell({required this.value, required this.label, this.highlight = false});
  final double value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.decimalPattern('en_IN');
    return Text(
      'Rs ${fmt.format(value.round())} /g',
      style: DsType.mono(weight: FontWeight.w600).copyWith(
        color: highlight ? DsColors.gold800 : DsColors.ink900,
      ),
    );
  }
}
