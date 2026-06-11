import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/jewellery_item_model.dart';
import '../../providers/category_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../services/barcode_pdf_service.dart';
import '../widgets/permission_guard.dart';

/// Modern Atelier "Tags & barcodes" workspace. Renders inventory items as a
/// responsive grid of label-style cards with the live barcode, click-to-print
/// flow, and an inline count chip so operators can pick what to print fast.
class TagsBarcodeScreen extends StatefulWidget {
  const TagsBarcodeScreen({super.key});

  @override
  State<TagsBarcodeScreen> createState() => _TagsBarcodeScreenState();
}

class _TagsBarcodeScreenState extends State<TagsBarcodeScreen> {
  bool _showOnlyWithBarcode = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final inventory = context.read<InventoryProvider>();
      final categories = context.read<CategoryProvider>();
      await inventory.init();
      await categories.init();
      await categories.loadCategories();
      await inventory.loadItems();
    });
  }

  List<JewelleryItemModel> _filter(List<JewelleryItemModel> all) {
    if (!_showOnlyWithBarcode) return all;
    return all
        .where((i) => (i.barcode ?? '').trim().isNotEmpty)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final categories = context.read<CategoryProvider>();
    final items = _filter(inventory.filteredItems);
    final missingBarcode =
        inventory.items.where((i) => (i.barcode ?? '').trim().isEmpty).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Tags & barcodes',
          subtitle: items.isEmpty
              ? 'Print labels for items in your inventory.'
              : '${items.length} item${items.length == 1 ? '' : 's'} ready to print'
                  '${missingBarcode > 0 && _showOnlyWithBarcode ? ' · $missingBarcode hidden (no barcode set)' : ''}',
          actions: [
            ScreenGuides.tagsBarcode,
            AppChip(
              label: _showOnlyWithBarcode
                  ? 'With barcode only'
                  : 'All items',
              tone: AppChipTone.neutral,
              showDot: false,
              dense: true,
              icon: _showOnlyWithBarcode
                  ? Icons.filter_alt_rounded
                  : Icons.filter_alt_off_outlined,
              onTap: () => setState(
                () => _showOnlyWithBarcode = !_showOnlyWithBarcode,
              ),
            ),
          ],
        ),
        AppSearchBar(
          hint: 'Search by name, barcode or tag…',
          onChanged: inventory.setSearchQuery,
        ),
        const SizedBox(height: DsSpacing.md),
        Expanded(
          child: inventory.isLoading
              ? const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : items.isEmpty
                  ? _buildEmpty(missingBarcode)
                  : _buildGrid(items, categories),
        ),
      ],
    );
  }

  Widget _buildEmpty(int missingBarcode) {
    return Center(
      child: EmptyState(
        icon: Icons.qr_code_2_rounded,
        title: _showOnlyWithBarcode && missingBarcode > 0
            ? 'No items have a barcode yet'
            : 'No items match',
        body: _showOnlyWithBarcode && missingBarcode > 0
            ? "Toggle 'All items' to see items without a barcode, or set a barcode in Inventory → Edit."
            : 'Try a different search, or add items in Inventory.',
        action: _showOnlyWithBarcode && missingBarcode > 0
            ? AppButton.secondary(
                label: 'Show all items',
                icon: Icons.filter_alt_off_outlined,
                onPressed: () =>
                    setState(() => _showOnlyWithBarcode = false),
              )
            : null,
      ),
    );
  }

  Widget _buildGrid(
    List<JewelleryItemModel> items,
    CategoryProvider categories,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const minCard = 260.0;
        final cols = (constraints.maxWidth / minCard).floor().clamp(1, 6);
        return GridView.builder(
          padding: const EdgeInsets.only(bottom: DsSpacing.xxl),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: DsSpacing.md,
            mainAxisSpacing: DsSpacing.md,
            childAspectRatio: 1.05,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) => _BarcodeCard(
            item: items[i],
            categoryName: categories.findById(items[i].categoryId)?.name,
          ),
        );
      },
    );
  }
}

class _BarcodeCard extends StatelessWidget {
  const _BarcodeCard({required this.item, required this.categoryName});

  final JewelleryItemModel item;
  final String? categoryName;

  bool get _hasBarcode => (item.barcode ?? '').trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header: name + tag chip ──
          Row(
            children: [
              Expanded(
                child: Text(
                  item.name ?? '—',
                  style: DsType.bodyStrong(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if ((item.tagNumber ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: DsSpacing.xs),
                  child: AppChip(
                    label: item.tagNumber!,
                    tone: AppChipTone.gold,
                    showDot: false,
                    dense: true,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            _metaLine(),
            style: DsType.small(color: DsColors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: DsSpacing.md),

          // ── Barcode area ──
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: DsColors.surface1,
                borderRadius: DsRadius.smR,
                border: Border.all(color: DsColors.border, width: 1),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: DsSpacing.sm,
                vertical: DsSpacing.sm,
              ),
              alignment: Alignment.center,
              child: _hasBarcode
                  ? BarcodeWidget(
                      barcode: Barcode.code128(),
                      data: item.barcode!,
                      drawText: true,
                      color: DsColors.ink900,
                      style: DsType.small(color: DsColors.ink700)
                          .copyWith(fontFamily: 'monospace'),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.qr_code_2_outlined,
                          size: 22,
                          color: DsColors.textDisabled,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'No barcode set',
                          style: DsType.small(color: DsColors.textDisabled),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: DsSpacing.md),

          // ── Footer: Print ──
          PermissionGuard(
            module: 'Inventory',
            action: PermissionAction.read,
            child: AppButton.primary(
              label: 'Print labels',
              icon: Icons.print_outlined,
              size: AppButtonSize.sm,
              fullWidth: true,
              onPressed: _hasBarcode
                  ? () => _showPrintDialog(context, item)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  String _metaLine() {
    final bits = <String>[];
    if (categoryName != null && categoryName!.isNotEmpty) {
      bits.add(categoryName!);
    }
    if ((item.purity ?? '').isNotEmpty) bits.add(item.purity!);
    bits.add('${item.netWeight}g');
    return bits.join(' · ');
  }
}

// ════════════════════════════════════════════════════════════════════════
// PRINT DIALOG
// ════════════════════════════════════════════════════════════════════════
void _showPrintDialog(BuildContext context, JewelleryItemModel item) {
  showDialog<void>(
    context: context,
    builder: (_) => _PrintLabelsDialog(item: item),
  );
}

class _PrintLabelsDialog extends StatefulWidget {
  const _PrintLabelsDialog({required this.item});
  final JewelleryItemModel item;

  @override
  State<_PrintLabelsDialog> createState() => _PrintLabelsDialogState();
}

class _PrintLabelsDialogState extends State<_PrintLabelsDialog> {
  int _count = 1;
  bool _busy = false;

  static const _quickCounts = [1, 5, 10, 25, 50];

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
      backgroundColor: DsColors.surface0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(DsSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: DsColors.gold50,
                      borderRadius: DsRadius.mdR,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.print_outlined,
                      size: 18,
                      color: DsColors.gold700,
                    ),
                  ),
                  const SizedBox(width: DsSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Print labels', style: DsType.h2()),
                        const SizedBox(height: 2),
                        Text(
                          widget.item.name ?? 'Item',
                          style: DsType.small(color: DsColors.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: DsSpacing.xxl),
              Text(
                'HOW MANY COPIES?',
                style: DsType.label(color: DsColors.textSecondary),
              ),
              const SizedBox(height: DsSpacing.sm),
              Row(
                children: [
                  _Stepper(
                    icon: Icons.remove_rounded,
                    onTap: _count > 1
                        ? () => setState(() => _count -= 1)
                        : null,
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '$_count',
                        style: DsType.display().copyWith(fontSize: 36),
                      ),
                    ),
                  ),
                  _Stepper(
                    icon: Icons.add_rounded,
                    onTap: _count < 999
                        ? () => setState(() => _count += 1)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: DsSpacing.md),
              Wrap(
                spacing: DsSpacing.sm,
                runSpacing: DsSpacing.xs,
                alignment: WrapAlignment.center,
                children: [
                  for (final n in _quickCounts)
                    AppChip(
                      label: '$n',
                      tone: _count == n
                          ? AppChipTone.gold
                          : AppChipTone.neutral,
                      showDot: false,
                      dense: true,
                      onTap: () => setState(() => _count = n),
                    ),
                ],
              ),
              const SizedBox(height: DsSpacing.xxl),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton.ghost(
                    label: 'Cancel',
                    onPressed:
                        _busy ? null : () => Navigator.pop(context),
                  ),
                  const SizedBox(width: DsSpacing.sm),
                  AppButton.primary(
                    label: _count == 1
                        ? 'Generate label'
                        : 'Generate $_count labels',
                    icon: Icons.print_rounded,
                    isLoading: _busy,
                    onPressed: _busy
                        ? null
                        : () async {
                            final navigator = Navigator.of(context);
                            setState(() => _busy = true);
                            await BarcodePdfService.generateBarcodePdf(
                              widget.item,
                              _count,
                            );
                            if (!mounted) return;
                            navigator.pop();
                          },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return MouseRegion(
      cursor:
          enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: enabled ? DsColors.surface2 : DsColors.surface1,
            borderRadius: DsRadius.mdR,
            border: Border.all(color: DsColors.border, width: 1),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 18,
            color: enabled ? DsColors.ink700 : DsColors.textDisabled,
          ),
        ),
      ),
    );
  }
}
