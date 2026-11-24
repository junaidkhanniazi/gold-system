import 'package:assan_jewel/sync/sync_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/gold_calc.dart';
import '../../core/report_export_service.dart';
import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/jewellery_item_model.dart';
import '../../providers/category_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/barcode_pdf_service.dart';
import '../widgets/permission_guard.dart';
import '../widgets/screen_kpi_strip.dart';
import 'add_item_modal.dart';
import 'edit_item_modal.dart';
import 'view_item_modal.dart';

/// Modern Atelier Inventory list screen.
///
/// Business behavior preserved 1-to-1:
/// • InventoryProvider / CategoryProvider / SettingsProvider initialized on
///   first frame (same calls, same order).
/// • Search filter via `setSearchQuery`.
/// • Sync button calls `syncUnsyncedItems()` then reloads.
/// • Add / View / Edit / Delete / Print Barcode behave identically.
/// • Bulk CSV/PDF export uses the same ReportExportService.
/// • Each row is wrapped in PermissionGuard with the matching action.
///
/// Visual changes: replaced raw DataTable with [AppTable] (sticky header,
/// sort, density toggle, integrated pagination, empty/loading states).
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _exporter = ReportExportService();
  final _searchController = TextEditingController();

  int? _filterCategoryId;
  String? _filterPurity;
  _StockFilter? _filterStock;
  _SyncFilter? _filterSync;

  int get _activeFilterCount {
    var n = 0;
    if (_filterCategoryId != null) n++;
    if (_filterPurity != null) n++;
    if (_filterStock != null) n++;
    if (_filterSync != null) n++;
    return n;
  }

  void _clearFilters() {
    setState(() {
      _filterCategoryId = null;
      _filterPurity = null;
      _filterStock = null;
      _filterSync = null;
    });
  }

  List<JewelleryItemModel> _applyFilters(List<JewelleryItemModel> items) {
    return items.where((i) {
      if (_filterCategoryId != null && i.categoryId != _filterCategoryId) {
        return false;
      }
      if (_filterPurity != null && i.purity != _filterPurity) return false;
      if (_filterStock != null) {
        final qty = i.quantity;
        switch (_filterStock!) {
          case _StockFilter.outOfStock:
            if (qty > 0) return false;
            break;
          case _StockFilter.low:
            if (qty == 0 || qty > 3) return false;
            break;
          case _StockFilter.inStock:
            if (qty <= 3) return false;
            break;
        }
      }
      if (_filterSync != null) {
        switch (_filterSync!) {
          case _SyncFilter.synced:
            if (i.isSynced != 1) return false;
            break;
          case _SyncFilter.pending:
            if (i.isSynced == 1) return false;
            break;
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
      final inventory = context.read<InventoryProvider>();
      final categories = context.read<CategoryProvider>();
      final settings = context.read<SettingsProvider>();

      await inventory.init();
      await categories.init();
      await categories.loadCategories();
      await settings.init();
      await settings.loadSettings();

      await inventory.loadItems();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<List<dynamic>> _toExportRows(
    List<JewelleryItemModel> items,
    CategoryProvider catProvider,
  ) {
    return [
      const ['Name', 'Category', 'Purity', 'Weight', 'Price', 'Qty', 'Status'],
      ...items.map((item) {
        final category = catProvider.findById(item.categoryId);
        return [
          item.name ?? '-',
          category?.name ?? 'No Category',
          item.purity ?? '-',
          '${item.netWeight} g',
          item.salePrice.toString(),
          item.quantity.toString(),
          item.isSynced == 1 ? 'Synced' : 'Pending',
        ];
      }),
    ];
  }

  Future<void> _exportCsv(
    List<JewelleryItemModel> items,
    CategoryProvider cat,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportCSV('Inventory_Report', _toExportRows(items, cat));
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('CSV exported · ${file.path}')),
    );
  }

  Future<void> _exportPdf(
    List<JewelleryItemModel> items,
    CategoryProvider cat,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final file =
        await _exporter.exportPDF('Inventory_Report', _toExportRows(items, cat));
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('PDF exported · ${file.path}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final catProvider = context.read<CategoryProvider>();

    final items = _applyFilters(provider.filteredItems);
    final totalItems = provider.items.length;
    final unsynced = provider.items.where((i) => i.isSynced == 0).length;
    final weightLabel = GoldCalc.trimWeight(provider.totalNetWeightOnHand);
    final costLabel = NumberFormat.decimalPattern()
        .format(provider.totalPurchaseValueOnHand.round());
    final saleValue = provider.items.fold<double>(
      0,
      (sum, i) => sum + i.salePrice * i.quantity,
    );
    final inStock = provider.items.where((i) => i.quantity > 0).length;
    final outOfStock = provider.items.where((i) => i.quantity <= 0).length;
    final lowStock = provider.items
        .where((i) => i.quantity > 0 && i.quantity < 3)
        .length;
    final saleValueLabel =
        NumberFormat.decimalPattern().format(saleValue.round());

    // Available purities are derived from the data so we never show
    // dropdown options the operator hasn't actually used.
    final purities = provider.items
        .map((i) => (i.purity ?? '').trim())
        .where((p) => p.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final categories = catProvider.categories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Inventory',
          subtitle: totalItems == 0
              ? 'No items yet'
              : '$totalItems item${totalItems == 1 ? '' : 's'}'
                  ' · $weightLabel g · Rs $costLabel purchase'
                  '${unsynced > 0 ? ' · $unsynced pending sync' : ''}',
          actions: [
            ScreenGuides.inventory,
            AppButton.ghost(
              label: 'CSV',
              icon: Icons.table_chart_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportCsv(items, catProvider),
              tooltip: 'Export filtered list to CSV',
            ),
            AppButton.ghost(
              label: 'PDF',
              icon: Icons.picture_as_pdf_outlined,
              size: AppButtonSize.sm,
              onPressed: () => _exportPdf(items, catProvider),
              tooltip: 'Export filtered list to PDF',
            ),
            PermissionGuard(
              module: 'Inventory',
              action: PermissionAction.update,
              child: AppButton.secondary(
                label: 'Sync',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: provider.isLoading,
                onPressed: provider.isLoading
                    ? null
                    : () async {
                        // One engine for every sync (header pill and Sync page show
                        // its result); the old per-screen push could mark rows synced
                        // that never reached the other device.
                        await SyncService.syncAll(manual: true);
                        await provider.loadItems();
                      },
              ),
            ),
            PermissionGuard(
              module: 'Inventory',
              action: PermissionAction.create,
              child: AppButton.primary(
                label: 'Add item',
                icon: Icons.add_rounded,
                size: AppButtonSize.sm,
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddItemModal(),
                ),
              ),
            ),
          ],
        ),
        ScreenKpiStrip(
          items: [
            ScreenKpi(
              label: 'Items',
              value: '$totalItems',
              icon: Icons.diamond_outlined,
              tone: DsColors.gold500,
            ),
            ScreenKpi(
              label: 'Gold weight',
              value: '$weightLabel g',
              icon: Icons.scale_rounded,
              tone: DsColors.gold500,
            ),
            ScreenKpi(
              label: 'Purchase value',
              value: 'Rs $costLabel',
              icon: Icons.account_balance_wallet_outlined,
            ),
            ScreenKpi(
              label: 'Sale value',
              value: 'Rs $saleValueLabel',
              icon: Icons.sell_outlined,
            ),
            ScreenKpi(
              label: 'In stock',
              value: '$inStock',
              icon: Icons.inventory_2_outlined,
            ),
            ScreenKpi(
              label: 'Low / out',
              value: '$lowStock / $outOfStock',
              icon: Icons.warning_amber_rounded,
              tone: (lowStock + outOfStock) > 0 ? DsColors.warning : null,
            ),
          ],
        ),
        _SearchBar(
          controller: _searchController,
          hint: 'Search by name, barcode or tag…',
          onChanged: provider.setSearchQuery,
        ),
        const SizedBox(height: DsSpacing.sm),
        AppFilterBar(
          activeCount: _activeFilterCount,
          onClearAll: _clearFilters,
          filters: [
            FilterChipDropdown<int>(
              label: 'Category',
              icon: Icons.category_outlined,
              value: _filterCategoryId,
              onChanged: (v) => setState(() => _filterCategoryId = v),
              options: [
                for (final c in categories)
                  if (c.id != null)
                    FilterOption(value: c.id!, label: c.name),
              ],
            ),
            FilterChipDropdown<String>(
              label: 'Purity',
              icon: Icons.workspace_premium_outlined,
              value: _filterPurity,
              onChanged: (v) => setState(() => _filterPurity = v),
              options: [
                for (final p in purities) FilterOption(value: p, label: p),
              ],
            ),
            FilterChipDropdown<_StockFilter>(
              label: 'Stock',
              icon: Icons.inventory_2_outlined,
              value: _filterStock,
              onChanged: (v) => setState(() => _filterStock = v),
              options: const [
                FilterOption(
                  value: _StockFilter.outOfStock,
                  label: 'Out of stock',
                  icon: Icons.error_outline_rounded,
                ),
                FilterOption(
                  value: _StockFilter.low,
                  label: 'Low (1–3)',
                  icon: Icons.warning_amber_rounded,
                ),
                FilterOption(
                  value: _StockFilter.inStock,
                  label: 'In stock (4+)',
                  icon: Icons.check_circle_outline_rounded,
                ),
              ],
            ),
            FilterChipDropdown<_SyncFilter>(
              label: 'Sync',
              icon: Icons.cloud_sync_outlined,
              value: _filterSync,
              onChanged: (v) => setState(() => _filterSync = v),
              options: const [
                FilterOption(
                  value: _SyncFilter.synced,
                  label: 'Synced',
                  icon: Icons.cloud_done_rounded,
                ),
                FilterOption(
                  value: _SyncFilter.pending,
                  label: 'Pending sync',
                  icon: Icons.cloud_off_outlined,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: AppTable<JewelleryItemModel>(
            rows: items,
            isLoading: provider.isLoading,
            initialSortColumn: 0,
            pageSize: 25,
            rowAccent: (item) =>
                item.isSynced == 1 ? null : DsColors.warning,
            emptyState: const EmptyState(
              icon: Icons.diamond_outlined,
              title: 'No items match your search',
              body: 'Try a different keyword, or add a new item to get started.',
            ),
            columns: [
              AppTableColumn<JewelleryItemModel>(
                label: 'Name',
                flex: 3,
                sortBy: (i) => (i.name ?? '').toLowerCase(),
                cell: (i) => Text(
                  i.name ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DsType.bodyStrong(),
                ),
              ),
              AppTableColumn<JewelleryItemModel>(
                label: 'Category',
                flex: 2,
                sortBy: (i) =>
                    (catProvider.findById(i.categoryId)?.name ?? '').toLowerCase(),
                cell: (i) {
                  final cat = catProvider.findById(i.categoryId);
                  return Text(
                    cat?.name ?? 'Uncategorized',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: cat == null
                        ? DsType.body(color: DsColors.textSecondary)
                        : DsType.body(),
                  );
                },
              ),
              AppTableColumn<JewelleryItemModel>(
                label: 'Purity',
                width: 100,
                sortBy: (i) => i.purity ?? '',
                cell: (i) => Text(
                  i.purity ?? '—',
                  style: DsType.body(),
                ),
              ),
              AppTableColumn<JewelleryItemModel>(
                label: 'Weight',
                width: 100,
                align: TextAlign.right,
                sortBy: (i) => i.netWeight,
                cell: (i) => Text(
                  '${i.netWeight} g',
                  style: DsType.mono(),
                ),
              ),
              AppTableColumn<JewelleryItemModel>(
                label: 'Price',
                width: 130,
                align: TextAlign.right,
                sortBy: (i) => i.salePrice,
                cell: (i) => Text(
                  'Rs ${NumberFormat.decimalPattern('en_IN').format(i.salePrice.round())}',
                  style: DsType.mono(weight: FontWeight.w600),
                ),
              ),
              AppTableColumn<JewelleryItemModel>(
                label: 'Qty',
                width: 70,
                align: TextAlign.right,
                sortBy: (i) => i.quantity,
                cell: (i) => _QtyCell(qty: i.quantity),
              ),
              AppTableColumn<JewelleryItemModel>(
                label: 'Status',
                width: 110,
                cell: (i) => _SyncChip(synced: i.isSynced == 1),
              ),
              AppTableColumn<JewelleryItemModel>(
                label: '',
                width: 192,
                align: TextAlign.right,
                cell: (i) => _RowActions(item: i, provider: provider),
              ),
            ],
          ),
        ),
      ],
    );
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
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, size: 16),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// CELLS
// ════════════════════════════════════════════════════════════════════════
class _QtyCell extends StatelessWidget {
  const _QtyCell({required this.qty});
  final int qty;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (qty <= 1) {
      color = DsColors.danger;
    } else if (qty <= 3) {
      color = DsColors.warning;
    } else {
      color = DsColors.ink900;
    }
    return Text(
      '$qty',
      style: DsType.mono(weight: FontWeight.w600).copyWith(color: color),
    );
  }
}

class _SyncChip extends StatelessWidget {
  const _SyncChip({required this.synced});
  final bool synced;

  @override
  Widget build(BuildContext context) {
    return AppChip(
      label: synced ? 'Synced' : 'Pending',
      tone: synced ? AppChipTone.success : AppChipTone.warning,
      dense: true,
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// ROW ACTIONS
// ════════════════════════════════════════════════════════════════════════
class _RowActions extends StatelessWidget {
  const _RowActions({required this.item, required this.provider});

  final JewelleryItemModel item;
  final InventoryProvider provider;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        PermissionGuard(
          module: 'Inventory',
          action: PermissionAction.read,
          child: _IconAction(
            icon: Icons.visibility_outlined,
            tooltip: 'View',
            onTap: () async {
              await context.read<InventoryProvider>().loadItemImages(item.id!);
              if (!context.mounted) return;
              showDialog(
                context: context,
                builder: (_) => ViewItemModal(item: item),
              );
            },
          ),
        ),
        PermissionGuard(
          module: 'Inventory',
          action: PermissionAction.read,
          child: _IconAction(
            icon: Icons.print_outlined,
            tooltip: 'Print barcode',
            onTap: () => _showPrintDialog(context, item),
          ),
        ),
        PermissionGuard(
          module: 'Inventory',
          action: PermissionAction.update,
          child: _IconAction(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            onTap: () => showDialog(
              context: context,
              builder: (_) => EditItemModal(item: item),
            ),
          ),
        ),
        PermissionGuard(
          module: 'Inventory',
          action: PermissionAction.delete,
          child: _IconAction(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete',
            tone: DsColors.danger,
            onTap: () => _showDeleteDialog(context, item.id!, provider),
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
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? tone;

  @override
  State<_IconAction> createState() => _IconActionState();
}

class _IconActionState extends State<_IconAction> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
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
                  ? (widget.tone == null
                      ? DsColors.surface2
                      : DsColors.dangerSoft)
                  : Colors.transparent,
              borderRadius: DsRadius.smR,
            ),
            alignment: Alignment.center,
            child: Icon(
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
// DIALOGS
// ════════════════════════════════════════════════════════════════════════
void _showPrintDialog(BuildContext context, JewelleryItemModel item) {
  final controller = TextEditingController(text: '1');
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Print barcode'),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.name ?? 'Item',
              style: DsType.bodyStrong(),
            ),
            const SizedBox(height: DsSpacing.md),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'How many copies?',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          icon: const Icon(Icons.print_outlined, size: 16),
          label: const Text('Print'),
          onPressed: () async {
            final count = int.tryParse(controller.text) ?? 1;
            Navigator.pop(ctx);
            await BarcodePdfService.generateBarcodePdf(item, count);
          },
        ),
      ],
    ),
  );
}

enum _StockFilter { outOfStock, low, inStock }

enum _SyncFilter { synced, pending }

void _showDeleteDialog(
  BuildContext context,
  int id,
  InventoryProvider provider,
) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete item?'),
      content: const Text(
        'This will remove the item from your inventory. The change will sync to the server next time you sync.',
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
            await provider.deleteItem(id);
          },
          child: const Text('Delete'),
        ),
      ],
    ),
  );
}
