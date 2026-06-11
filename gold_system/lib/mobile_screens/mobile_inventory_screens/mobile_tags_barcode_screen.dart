import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/jewellery_item_model.dart';
import '../../providers/inventory_provider.dart';
import '../../services/barcode_pdf_service.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import '../widgets/mobile_screen_guide.dart';

/// Modern Atelier mobile barcode tags screen — grid of label previews
/// with a per-item print action.
class MobileTagsBarcodeScreen extends StatefulWidget {
  const MobileTagsBarcodeScreen({super.key});

  @override
  State<MobileTagsBarcodeScreen> createState() =>
      _MobileTagsBarcodeScreenState();
}

class _MobileTagsBarcodeScreenState extends State<MobileTagsBarcodeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _onlyWithBarcode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<InventoryProvider>();
      if (provider.items.isEmpty) provider.loadItems();
    });
  }

  List<JewelleryItemModel> _applyFilter(List<JewelleryItemModel> base) {
    if (!_onlyWithBarcode) return base;
    return base
        .where((i) => (i.barcode ?? '').trim().isNotEmpty)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final items = _applyFilter(provider.filteredItems);

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Tags / Barcode'),
      title: 'Tags & barcodes',
      subtitle:
          '${items.length} items${_onlyWithBarcode ? " · with barcode" : ""}',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      actions: [
        MobileAppBarAction(
          icon: _onlyWithBarcode
              ? Icons.qr_code_2_rounded
              : Icons.qr_code_2_outlined,
          tooltip: _onlyWithBarcode
              ? 'Showing only items with barcode'
              : 'Show only items with barcode',
          onTap: () => setState(() => _onlyWithBarcode = !_onlyWithBarcode),
        ),
        MobileScreenGuide.actionFor(context, ScreenGuides.tagsBarcode),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: TextField(
              style: DsType.body(),
              onChanged: provider.setSearchQuery,
              decoration: const InputDecoration(
                hintText: 'Search by item or tag…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => provider.loadItems(),
                    child: items.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.qr_code_2_rounded,
                                title: 'No items to label',
                                body:
                                    'Add items in Inventory to generate tags.',
                              ),
                            ],
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.fromLTRB(
                              DsSpacing.md,
                              0,
                              DsSpacing.md,
                              DsSpacing.xxl,
                            ),
                            physics: const AlwaysScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: DsSpacing.sm,
                              mainAxisSpacing: DsSpacing.sm,
                              childAspectRatio: 0.86,
                            ),
                            itemCount: items.length,
                            itemBuilder: (_, index) {
                              return _BarcodeTile(
                                item: items[index],
                                onPrint: () =>
                                    _printDialog(items[index]),
                              );
                            },
                          ),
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
        title: Text('Print label', style: DsType.h3()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'How many copies do you need?',
              style: DsType.small(color: DsColors.textSecondary),
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Quantity',
              controller: ctrl,
              prefixIcon: Icons.numbers_rounded,
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
          ],
        ),
        actions: [
          AppButton.ghost(
            label: 'Cancel',
            onPressed: () => Navigator.pop(context),
          ),
          AppButton.primary(
            label: 'Generate',
            icon: Icons.picture_as_pdf_rounded,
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
}

class _BarcodeTile extends StatelessWidget {
  const _BarcodeTile({required this.item, required this.onPrint});
  final JewelleryItemModel item;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.sm + 2),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            children: [
              Text(
                item.name ?? 'Unnamed',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DsType.bodyStrong(),
              ),
              const SizedBox(height: 2),
              Text(
                item.tagNumber ?? '—',
                textAlign: TextAlign.center,
                style: DsType.label(color: DsColors.textSecondary)
                    .copyWith(letterSpacing: 0.6),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: DsSpacing.sm),
            child: BarcodeWidget(
              barcode: Barcode.code128(),
              data: item.barcode ?? '000000',
              width: double.infinity,
              height: 44,
              drawText: false,
              color: DsColors.ink900,
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: AppButton.secondary(
              label: 'Print',
              icon: Icons.print_outlined,
              size: AppButtonSize.sm,
              onPressed: onPrint,
              fullWidth: true,
            ),
          ),
        ],
      ),
    );
  }
}
