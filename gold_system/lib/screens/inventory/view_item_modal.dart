import 'package:barcode_widget/barcode_widget.dart';
import 'package:assan_jewel/core/gold_calc.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/jewellery_item_model.dart';
import '../../providers/inventory_provider.dart';
import '../widgets/item_image_view.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier read-only "Item details" dialog.
class ViewItemModal extends StatelessWidget {
  const ViewItemModal({super.key, required this.item});

  final JewelleryItemModel item;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final images = provider.itemImages[item.id] ?? [];

    return AppDialogShell(
      title: 'Item details',
      subtitle: 'A full snapshot of this piece — weights, pricing and tag.',
      icon: Icons.diamond_outlined,
      maxWidth: 760,
      primaryLabel: null,
      secondaryLabel: 'Close',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (images.isNotEmpty) ...[
            DetailGroup(
              title: 'Photos',
              icon: Icons.image_outlined,
              children: [
                const SizedBox(height: DsSpacing.xs),
                Wrap(
                  spacing: DsSpacing.sm,
                  runSpacing: DsSpacing.sm,
                  children: [
                    for (final img in images)
                      ClipRRect(
                        borderRadius: DsRadius.mdR,
                        child: ItemImageView(
                          imagePath: img.imagePath,
                          width: 110,
                          height: 110,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
          ],
          DetailGroup(
            title: 'Basic info',
            icon: Icons.info_outline_rounded,
            children: [
              DetailRow(label: 'Name', value: item.name ?? '—'),
              DetailRow(label: 'Metal type', value: item.metalType ?? '—'),
              DetailRow(label: 'Purity', value: item.purity ?? '—'),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Weight breakdown',
            icon: Icons.scale_outlined,
            children: [
              DetailRow(label: 'Gross', value: '${item.grossWeight} g'),
              DetailRow(label: 'Stone', value: '${item.stoneWeight} g'),
              DetailRow(
                label: 'Net',
                value: '${GoldCalc.trimWeight(item.netWeight)} g',
                valueBold: true,
              ),
              DetailRow(
                label: 'Polish / wastage',
                value: '${GoldCalc.trimWeight(item.wastageGrams)} g',
              ),
              DetailRow(
                label: 'Chargeable total',
                value:
                    '${GoldCalc.trimWeight(item.netWeight + item.wastageGrams)} g',
                valueBold: true,
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.md),
          DetailGroup(
            title: 'Pricing',
            icon: Icons.payments_outlined,
            children: [
              DetailRow(
                label: 'Making charge',
                value: item.makingChargeType == 'fixed'
                    ? 'Rs ${item.makingCharge} (fixed)'
                    : 'Rs ${item.makingCharge} / g',
              ),
              DetailRow(label: 'Stone price', value: 'Rs ${item.stonePrice}'),
              DetailRow(
                label: 'Purchase price',
                value: 'Rs ${item.purchasePrice}',
              ),
              DetailRow(
                label: 'Sale price',
                value: 'Rs ${item.salePrice}',
                valueBold: true,
                valueTone: DsColors.gold700,
              ),
              DetailRow(label: 'Quantity', value: '${item.quantity}'),
            ],
          ),
          if ((item.barcode ?? '').isNotEmpty) ...[
            const SizedBox(height: DsSpacing.md),
            DetailGroup(
              title: 'Tag & barcode',
              icon: Icons.qr_code_rounded,
              children: [
                DetailRow(label: 'Tag number', value: item.tagNumber ?? '—'),
                DetailRow(label: 'Barcode', value: item.barcode!),
                const SizedBox(height: DsSpacing.sm),
                Center(
                  child: BarcodeWidget(
                    barcode: Barcode.code128(),
                    data: item.barcode!,
                    width: 280,
                    height: 70,
                    drawText: true,
                    color: DsColors.ink900,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
