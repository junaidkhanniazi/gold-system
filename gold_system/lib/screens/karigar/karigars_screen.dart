import 'package:assan_jewel/sync/sync_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/karigar_model.dart';
import '../../providers/karigar_provider.dart';
import '../widgets/permission_guard.dart';
import 'add_karigar_modal.dart';
import 'edit_karigar_modal.dart';

/// Modern Atelier Karigars list. Same provider hooks as before.
class KarigarsScreen extends StatefulWidget {
  const KarigarsScreen({super.key});

  @override
  State<KarigarsScreen> createState() => _KarigarsScreenState();
}

class _KarigarsScreenState extends State<KarigarsScreen> {
  final _exporter = ReportExportService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final p = context.read<KarigarProvider>();
      await p.init();
      await p.loadKarigars();
    });
  }

  List<List<dynamic>> _toExportRows(List<KarigarModel> rows) {
    return [
      const ['Name', 'Phone', 'Address', 'Status'],
      ...rows.map((k) => [
            k.name ?? '-',
            k.phone ?? '-',
            k.address ?? '-',
            k.isSynced == 1 ? 'Synced' : 'Pending',
          ]),
    ];
  }

  Future<void> _exportCsv(List<KarigarModel> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportCSV('Karigars_Report', _toExportRows(rows));
    if (!mounted) return;
    messenger.showSnackBar(
        SnackBar(content: Text('CSV saved · ${file.path}')));
  }

  Future<void> _exportPdf(List<KarigarModel> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportPDF('Karigars_Report', _toExportRows(rows));
    if (!mounted) return;
    messenger.showSnackBar(
        SnackBar(content: Text('PDF saved · ${file.path}')));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<KarigarProvider>();
    final rows = p.filteredKarigars;
    final total = p.karigars.length;
    final unsynced = p.karigars.where((k) => k.isSynced == 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Karigars',
          subtitle: total == 0
              ? 'No karigars yet'
              : '$total karigar${total == 1 ? '' : 's'}'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.karigars,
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
              module: 'Work',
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
                        await p.loadKarigars();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Work',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'Add karigar',
                icon: Icons.person_add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddKarigarModal(),
                ),
              ),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search by name or phone…',
          onChanged: p.setSearchQuery,
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<KarigarModel>(
            rows: rows,
            isLoading: p.isLoading,
            pageSize: 25,
            initialSortColumn: 0,
            rowAccent: (k) => k.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.precision_manufacturing_outlined,
              title: 'No karigars yet',
              body: 'Add the craftsmen who work on your repairs and custom orders.',
            ),
            columns: [
              AppTableColumn<KarigarModel>(
                label: 'Name',
                flex: 2,
                sortBy: (k) => (k.name ?? '').toLowerCase(),
                cell: (k) => Text(
                  k.name ?? '—',
                  style: DsType.bodyStrong(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppTableColumn<KarigarModel>(
                label: 'Phone',
                flex: 2,
                sortBy: (k) => k.phone ?? '',
                cell: (k) {
                  final phone = (k.phone ?? '').trim();
                  return Text(
                    phone.isEmpty ? '—' : phone,
                    style: phone.isEmpty
                        ? DsType.body(color: DsColors.textSecondary)
                        : DsType.mono(),
                  );
                },
              ),
              AppTableColumn<KarigarModel>(
                label: 'Address',
                flex: 3,
                sortBy: (k) => (k.address ?? '').toLowerCase(),
                cell: (k) {
                  final addr = (k.address ?? '').trim();
                  return Text(
                    addr.isEmpty ? '—' : addr,
                    style: addr.isEmpty
                        ? DsType.body(color: DsColors.textSecondary)
                        : DsType.body(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );
                },
              ),
              AppTableColumn<KarigarModel>(
                label: 'Status',
                width: 110,
                cell: (k) => AppChip(
                  label: k.isSynced == 1 ? 'Synced' : 'Pending',
                  tone: k.isSynced == 1
                      ? AppChipTone.success
                      : AppChipTone.warning,
                  dense: true,
                ),
              ),
              AppTableColumn<KarigarModel>(
                label: '',
                width: 110,
                align: TextAlign.right,
                cell: (k) => _Actions(karigar: k, provider: p),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.karigar, required this.provider});

  final KarigarModel karigar;
  final KarigarProvider provider;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        PermissionGuard(
          module: 'Work',
          action: PermissionAction.update,
          child: RowIconAction(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            onTap: () => showDialog(
              context: context,
              builder: (_) => EditKarigarModal(karigar: karigar),
            ),
          ),
        ),
        PermissionGuard(
          module: 'Work',
          action: PermissionAction.delete,
          child: RowIconAction(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete',
            tone: DsColors.danger,
            onTap: () async {
              final ok = await confirmDelete(
                context,
                title: 'Delete karigar?',
                body:
                    'This removes the karigar from your records. Orders linked to them will keep their reference.',
              );
              if (ok) await provider.deleteKarigar(karigar.id!);
            },
          ),
        ),
      ],
    );
  }
}
