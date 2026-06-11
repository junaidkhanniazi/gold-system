import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/jewellery_item_model.dart';
import '../../providers/category_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/settings_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../../services/barcode_pdf_service.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_export_sheet.dart';
import '../widgets/mobile_filter_sheet.dart';
import '../widgets/mobile_kit.dart';
import '../widgets/mobile_screen_guide.dart';
import 'mobile_add_item_modal.dart';
import 'mobile_edit_item_modal.dart';
import 'mobile_view_item_modal.dart';

/// Modern Atelier mobile inventory list. Searchable list of jewellery
/// items with view / print barcode / edit / delete actions (guarded).
class MobileInventoryScreen extends StatefulWidget {
  const MobileInventoryScreen({super.key});

  @override
  State<MobileInventoryScreen> createState() => _MobileInventoryScreenState();
}

class _MobileInventoryScreenState extends State<MobileInventoryScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String _categoryFilter = '';
  String _metalFilter = '';
  String _stockFilter = '';

  int get _activeFilterCount =>
      (_categoryFilter.isEmpty ? 0 : 1) +
      (_metalFilter.isEmpty ? 0 : 1) +
      (_stockFilter.isEmpty ? 0 : 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CategoryProvider>().loadCategories();
      context.read<SettingsProvider>().loadSettings();
      context.read<InventoryProvider>().loadItems();
    });
  }

  List<JewelleryItemModel> _applyLocalFilters(List<JewelleryItemModel> base) {
    return base.where((i) {
      if (_categoryFilter.isNotEmpty) {
        if ((i.categoryId?.toString() ?? '') != _categoryFilter) return false;
      }
      if (_metalFilter.isNotEmpty) {
        if ((i.metalType ?? '').toLowerCase() != _metalFilter) return false;
      }
      if (_stockFilter.isNotEmpty) {
        if (_stockFilter == 'low' && i.quantity > 5) return false;
        if (_stockFilter == 'out' && i.quantity > 0) return false;
        if (_stockFilter == 'in' && i.quantity <= 0) return false;
      }
      return true;
    }).toList();
  }

  void _openFilterSheet(BuildContext context) {
    final categoryProvider = context.read<CategoryProvider>();
    MobileFilterSheet.show(
      context: context,
      sections: [
        MobileFilterSection(
          label: 'Category',
          icon: Icons.category_outlined,
          selectedValue: _categoryFilter,
          choices: [
            for (final c in categoryProvider.categories)
              MobileFilterChoice(
                label: c.name,
                value: c.id?.toString() ?? '',
              ),
          ],
          onChanged: (v) => setState(() => _categoryFilter = v),
        ),
        MobileFilterSection(
          label: 'Metal',
          icon: Icons.diamond_outlined,
          selectedValue: _metalFilter,
          choices: const [
            MobileFilterChoice(label: 'Gold', value: 'gold'),
            MobileFilterChoice(label: 'Silver', value: 'silver'),
          ],
          onChanged: (v) => setState(() => _metalFilter = v),
        ),
        MobileFilterSection(
          label: 'Stock level',
          icon: Icons.inventory_2_outlined,
          selectedValue: _stockFilter,
          choices: const [
            MobileFilterChoice(label: 'In stock', value: 'in'),
            MobileFilterChoice(label: 'Low (≤5)', value: 'low'),
            MobileFilterChoice(label: 'Out of stock', value: 'out'),
          ],
          onChanged: (v) => setState(() => _stockFilter = v),
        ),
      ],
      onApply: () => setState(() {}),
      onClear: () => setState(() {
        _categoryFilter = '';
        _metalFilter = '';
        _stockFilter = '';
      }),
    );
  }

  void _openExportSheet(
    List<JewelleryItemModel> visible,
    CategoryProvider categoryProvider,
  ) {
    MobileExportSheet.show(
      context: context,
      title: 'inventory',
      fileName: 'inventory_${DateTime.now().millisecondsSinceEpoch}',
      headers: const [
        'Name',
        'Category',
        'Metal',
        'Purity',
        'Net weight (g)',
        'Price',
        'Qty',
        'Barcode',
      ],
      rowsBuilder: () => visible.map((i) {
        String categoryName = '';
        try {
          categoryName = categoryProvider.categories
              .firstWhere((c) => c.id == i.categoryId)
              .name;
        } catch (_) {}
        return [
          i.name ?? '',
          categoryName,
          i.metalType ?? '',
          i.purity ?? '',
          i.netWeight,
          i.salePrice,
          i.quantity,
          i.barcode ?? '',
        ];
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final categoryProvider = context.watch<CategoryProvider>();
    final items = _applyLocalFilters(provider.filteredItems);

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Jewellery Items'),
      title: 'Inventory',
      subtitle: '${items.length} items',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      actions: [
        MobileAppBarAction(
          icon: Icons.filter_alt_outlined,
          onTap: () => _openFilterSheet(context),
          badgeCount: _activeFilterCount,
        ),
        MobileAppBarAction(
          icon: Icons.ios_share_rounded,
          onTap: () => _openExportSheet(items, categoryProvider),
        ),
        MobileScreenGuide.actionFor(context, ScreenGuides.inventory),
      ],
      fab: PermissionGuard(
        module: 'Inventory',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddItemModal(),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text('Add item', style: DsType.bodyStrong()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              style: DsType.body(),
              onChanged: provider.setSearchQuery,
              decoration: const InputDecoration(
                hintText: 'Search item, tag or barcode…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? const EmptyState(
                        icon: Icons.diamond_outlined,
                        title: 'No items match',
                        body:
                            'Tap “Add item” to start building your catalog.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          DsSpacing.md,
                          0,
                          DsSpacing.md,
                          DsSpacing.xxl + 56,
                        ),
                        physics: const BouncingScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: DsSpacing.sm),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          if (!provider.itemImages.containsKey(item.id)) {
                            provider.loadItemImages(item.id!);
                          }
                          final imagePath = provider
                                  .itemImages[item.id]?.isNotEmpty == true
                              ? provider.itemImages[item.id]!.first.imagePath
                              : null;
                          final category =
                              categoryProvider.findById(item.categoryId);
                          return _InventoryRow(
                            item: item,
                            imagePath: imagePath,
                            categoryName: category?.name ?? 'No category',
                            onView: () async {
                              await provider.loadItemImages(item.id!);
                              if (!context.mounted) return;
                              MobileSheetShell.show(
                                context,
                                builder: (_) =>
                                    MobileViewItemModal(item: item),
                              );
                            },
                            onPrint: () => _printDialog(item),
                            onEdit: () => MobileSheetShell.show(
                              context,
                              builder: (_) =>
                                  MobileEditItemModal(item: item),
                            ),
                            onDelete: () =>
                                _confirmDelete(item.id!, provider),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  void _printDialog(JewelleryItemModel item) {
    final ctrl = TextEditingController(text: '1');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Print barcode', style: DsType.h3()),
        content: AppFormField(
          label: 'Quantity',
          controller: ctrl,
          prefixIcon: Icons.numbers_rounded,
          keyboardType: TextInputType.number,
          autofocus: true,
        ),
        actions: [
          AppButton.ghost(
            label: 'Cancel',
            onPressed: () => Navigator.pop(context),
          ),
          AppButton.primary(
            label: 'Generate',
            icon: Icons.print_rounded,
            onPressed: () async {
              final count = int.tryParse(ctrl.text) ?? 1;
              Navigator.pop(context);
              await BarcodePdfService.generateBarcodePdf(item, count);
            },
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int id, InventoryProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DsColors.surface0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.lgR),
        title: Text('Delete item', style: DsType.h3()),
        content: Text(
          'Are you sure? This will permanently remove the item from stock.',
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
              await provider.deleteItem(id);
            },
          ),
        ],
      ),
    );
  }
}

class _InventoryRow extends StatelessWidget {
  const _InventoryRow({
    required this.item,
    required this.imagePath,
    required this.categoryName,
    required this.onView,
    required this.onPrint,
    required this.onEdit,
    required this.onDelete,
  });

  final JewelleryItemModel item;
  final String? imagePath;
  final String categoryName;
  final VoidCallback onView;
  final VoidCallback onPrint;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(DsSpacing.sm + 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Thumb(imagePath: imagePath),
                const SizedBox(width: DsSpacing.sm + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name ?? 'Unnamed item',
                        style: DsType.bodyStrong(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$categoryName · ${item.purity ?? "—"}',
                        style: DsType.small(color: DsColors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.sell_outlined,
                            size: 12,
                            color: DsColors.gold700,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            item.tagNumber ?? 'N/A',
                            style:
                                DsType.smallStrong(color: DsColors.gold700),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.sm + 2),
            const Divider(color: DsColors.divider, height: 1),
            const SizedBox(height: DsSpacing.sm + 2),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: 'Weight',
                    value: '${item.netWeight}g',
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Price',
                    value: 'Rs ${item.salePrice}',
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Stock',
                    value: '${item.quantity}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.sm + 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _ActionIcon(
                  icon: Icons.visibility_outlined,
                  tone: DsColors.gold600,
                  onTap: onView,
                ),
                const SizedBox(width: 6),
                _ActionIcon(
                  icon: Icons.print_outlined,
                  tone: DsColors.textSecondary,
                  onTap: onPrint,
                ),
                const SizedBox(width: 6),
                PermissionGuard(
                  module: 'Inventory',
                  action: PermissionAction.update,
                  child: _ActionIcon(
                    icon: Icons.edit_outlined,
                    tone: DsColors.gold700,
                    onTap: onEdit,
                  ),
                ),
                const SizedBox(width: 6),
                PermissionGuard(
                  module: 'Inventory',
                  action: PermissionAction.delete,
                  child: _ActionIcon(
                    icon: Icons.delete_outline_rounded,
                    tone: DsColors.danger,
                    onTap: onDelete,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.imagePath});
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    if (imagePath != null) {
      return ClipRRect(
        borderRadius: DsRadius.smR,
        child: Image.file(
          File(imagePath!),
          width: 64,
          height: 64,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _placeholder(),
        ),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() => Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [DsColors.gold50, DsColors.gold100],
          ),
          borderRadius: DsRadius.smR,
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.diamond_outlined,
          color: DsColors.gold500,
          size: 22,
        ),
      );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: DsType.label(color: DsColors.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(value, style: DsType.bodyStrong()),
      ],
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.icon,
    required this.tone,
    required this.onTap,
  });
  final IconData icon;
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
        child: Icon(icon, color: tone, size: 18),
      ),
    );
  }
}
