import 'package:barcode_widget/barcode_widget.dart';
import 'package:assan_jewel/core/gold_calc.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/tokens/tokens.dart';
import '../../models/jewellery_item_model.dart';
import '../../providers/inventory_provider.dart';
import '../../screens/widgets/item_image_view.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Item details" bottom sheet.
class MobileViewItemModal extends StatelessWidget {
  const MobileViewItemModal({super.key, required this.item});

  final JewelleryItemModel item;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final images = provider.itemImages[item.id] ?? [];

    return MobileSheetShell(
      title: 'Item details',
      subtitle: 'A full snapshot of this piece.',
      icon: Icons.diamond_outlined,
      primaryLabel: null,
      secondaryLabel: 'Close',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (images.isNotEmpty) ...[
            _Group(
              title: 'Photos',
              icon: Icons.image_outlined,
              child: Wrap(
                spacing: DsSpacing.sm,
                runSpacing: DsSpacing.sm,
                children: [
                  for (final img in images)
                    ClipRRect(
                      borderRadius: DsRadius.mdR,
                      child: ItemImageView(
                        imagePath: img.imagePath,
                        width: 96,
                        height: 96,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: DsSpacing.md),
          ],
          _Group(
            title: 'Basic info',
            icon: Icons.info_outline_rounded,
            child: Column(
              children: [
                _Row(label: 'Name', value: item.name ?? '—'),
                _Row(label: 'Metal', value: item.metalType ?? '—'),
                _Row(label: 'Purity', value: item.purity ?? '—'),
              ],
            ),
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Weight breakdown',
            icon: Icons.scale_outlined,
            child: Column(
              children: [
                _Row(label: 'Gross', value: '${item.grossWeight} g'),
                _Row(label: 'Stone', value: '${item.stoneWeight} g'),
                _Row(
                  label: 'Net',
                  value: '${GoldCalc.trimWeight(item.netWeight)} g',
                  bold: true,
                ),
                _Row(
                  label: 'Polish / wastage',
                  value: '${GoldCalc.trimWeight(item.wastageGrams)} g',
                ),
                _Row(
                  label: 'Chargeable total',
                  value:
                      '${GoldCalc.trimWeight(item.netWeight + item.wastageGrams)} g',
                  bold: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: DsSpacing.md),
          _Group(
            title: 'Pricing',
            icon: Icons.payments_outlined,
            child: Column(
              children: [
                _Row(
                  label: 'Making charge',
                  value: item.makingChargeType == 'fixed'
                      ? 'Rs ${item.makingCharge} (fixed)'
                      : 'Rs ${item.makingCharge} / g',
                ),
                _Row(label: 'Stone price', value: 'Rs ${item.stonePrice}'),
                _Row(
                  label: 'Purchase price',
                  value: 'Rs ${item.purchasePrice}',
                ),
                _Row(
                  label: 'Sale price',
                  value: 'Rs ${item.salePrice}',
                  bold: true,
                  tone: DsColors.gold700,
                ),
                _Row(label: 'Quantity', value: '${item.quantity}'),
              ],
            ),
          ),
          if ((item.barcode ?? '').isNotEmpty) ...[
            const SizedBox(height: DsSpacing.md),
            _Group(
              title: 'Tag & barcode',
              icon: Icons.qr_code_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Row(label: 'Tag number', value: item.tagNumber ?? '—'),
                  _Row(label: 'Barcode', value: item.barcode!),
                  const SizedBox(height: DsSpacing.sm),
                  Center(
                    child: BarcodeWidget(
                      barcode: Barcode.code128(),
                      data: item.barcode!,
                      width: 240,
                      height: 60,
                      drawText: true,
                      color: DsColors.ink900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.title,
    required this.icon,
    required this.child,
  });
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: DsColors.gold600),
              const SizedBox(width: 6),
              Text(
                title.toUpperCase(),
                style: DsType.label(color: DsColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm),
          child,
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    this.bold = false,
    this.tone,
  });
  final String label;
  final String value;
  final bool bold;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: DsType.label(color: DsColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: bold
                  ? DsType.bodyStrong(color: tone)
                  : DsType.body(color: tone),
            ),
          ),
        ],
      ),
    );
  }
}
