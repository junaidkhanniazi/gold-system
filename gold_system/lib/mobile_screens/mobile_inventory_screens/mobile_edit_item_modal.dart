import 'dart:io';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/jewellery_item_model.dart';
import '../../providers/category_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/settings_provider.dart';
import '../../screens/widgets/item_image_view.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile "Edit jewellery item" bottom sheet.
class MobileEditItemModal extends StatefulWidget {
  const MobileEditItemModal({super.key, required this.item});

  final JewelleryItemModel item;

  @override
  State<MobileEditItemModal> createState() => _MobileEditItemModalState();
}

class _MobileEditItemModalState extends State<MobileEditItemModal> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _gross;
  late final TextEditingController _stone;
  late final TextEditingController _net;
  late final TextEditingController _makingCharge;
  late final TextEditingController _wastage;
  late final TextEditingController _stonePrice;
  late final TextEditingController _purchasePrice;
  late final TextEditingController _salePrice;
  late final TextEditingController _barcode;
  late final TextEditingController _tagNumber;
  late final TextEditingController _quantity;

  late String _metalType;
  late String _purity;
  late String _makingChargeType;
  int? _categoryId;
  final List<File> _newImages = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _name = TextEditingController(text: item.name ?? '');
    _gross = TextEditingController(text: item.grossWeight.toString());
    _stone = TextEditingController(text: item.stoneWeight.toString());
    _net = TextEditingController(text: item.netWeight.toString());
    _makingCharge = TextEditingController(text: item.makingCharge.toString());
    _wastage = TextEditingController(text: item.wastageGrams.toString());
    _stonePrice = TextEditingController(text: item.stonePrice.toString());
    _purchasePrice = TextEditingController(text: item.purchasePrice.toString());
    _salePrice = TextEditingController(text: item.salePrice.toString());
    _barcode = TextEditingController(text: item.barcode ?? '');
    _tagNumber = TextEditingController(text: item.tagNumber ?? '');
    _quantity = TextEditingController(text: item.quantity.toString());

    _metalType = item.metalType ?? 'gold';
    _purity = item.purity ?? '22k';
    _makingChargeType = item.makingChargeType ?? 'perGram';
    _categoryId = item.categoryId;

    // Pull the item's existing photos so they show up on the edit screen
    // (previously the modal only ever showed freshly-picked images).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<InventoryProvider>().loadItemImages(widget.item.id!);
      }
    });
  }

  Future<void> _deleteExisting(int imageId) async {
    final messenger = ScaffoldMessenger.of(context);
    await context.read<InventoryProvider>().deleteImage(imageId);
    if (!mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Photo removed.')),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _gross.dispose();
    _stone.dispose();
    _net.dispose();
    _makingCharge.dispose();
    _wastage.dispose();
    _stonePrice.dispose();
    _purchasePrice.dispose();
    _salePrice.dispose();
    _barcode.dispose();
    _tagNumber.dispose();
    _quantity.dispose();
    super.dispose();
  }

  void _recalcNet() {
    final g = double.tryParse(_gross.text) ?? 0;
    final s = double.tryParse(_stone.text) ?? 0;
    _net.text = (g - s).clamp(0, double.infinity).toStringAsFixed(3);
  }

  Future<void> _pickImages() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (result == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    for (final f in result.files) {
      if (f.size > 2 * 1024 * 1024) {
        messenger.showSnackBar(
          SnackBar(content: Text('${f.name} too large (>2 MB).')),
        );
        continue;
      }
      if (f.path != null) _newImages.add(File(f.path!));
    }
    setState(() {});
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final provider = context.read<InventoryProvider>();
    setState(() => _busy = true);
    try {
      final updated = widget.item.copyWith(
        name: _name.text.trim(),
        metalType: _metalType,
        purity: _purity,
        categoryId: _categoryId,
        grossWeight: double.tryParse(_gross.text) ?? 0,
        stoneWeight: double.tryParse(_stone.text) ?? 0,
        netWeight: double.tryParse(_net.text) ?? 0,
        makingChargeType: _makingChargeType,
        makingCharge: double.tryParse(_makingCharge.text) ?? 0,
        wastageGrams: double.tryParse(_wastage.text) ?? 0,
        stonePrice: double.tryParse(_stonePrice.text) ?? 0,
        purchasePrice: double.tryParse(_purchasePrice.text) ?? 0,
        salePrice: double.tryParse(_salePrice.text) ?? 0,
        quantity: int.tryParse(_quantity.text) ?? 1,
        isSynced: 0,
      );
      await provider.updateItem(updated);
      for (final img in _newImages) {
        await provider.addImage(widget.item.id!, img, img.path);
      }
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Item updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<CategoryProvider>().categories;
    final shopName =
        context.watch<SettingsProvider>().settings?.shopName ?? 'SHOP';

    return MobileSheetShell(
      title: 'Edit jewellery item',
      subtitle: 'Adjust weights, pricing or stock for this piece.',
      icon: Icons.edit_outlined,
      primaryLabel: 'Save changes',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Section('Identity'),
            AppFormField(
              label: 'Item name',
              controller: _name,
              prefixIcon: Icons.inventory_2_outlined,
              required: true,
              textCapitalization: TextCapitalization.words,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: DsSpacing.md),
            _Dropdown<int>(
              label: 'Category',
              value: _categoryId,
              icon: Icons.category_outlined,
              items: [
                for (final c in categories)
                  if (c.id != null)
                    DropdownMenuItem<int>(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            const SizedBox(height: DsSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _Dropdown<String>(
                    label: 'Metal',
                    value: _metalType,
                    icon: Icons.diamond_outlined,
                    items: const [
                      DropdownMenuItem(value: 'gold', child: Text('Gold')),
                      DropdownMenuItem(
                        value: 'silver',
                        child: Text('Silver'),
                      ),
                    ],
                    onChanged: (v) =>
                        setState(() => _metalType = v ?? 'gold'),
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _Dropdown<String>(
                    label: 'Purity',
                    value: _purity,
                    icon: Icons.verified_outlined,
                    items: const [
                      DropdownMenuItem(value: '24k', child: Text('24K')),
                      DropdownMenuItem(value: '22k', child: Text('22K')),
                      DropdownMenuItem(value: '21k', child: Text('21K')),
                      DropdownMenuItem(value: '18k', child: Text('18K')),
                    ],
                    onChanged: (v) => setState(() => _purity = v ?? '22k'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Weight breakdown'),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Gross (g)',
                    controller: _gross,
                    icon: Icons.scale_outlined,
                    required: true,
                    onChanged: (_) => _recalcNet(),
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _NumField(
                    label: 'Stone (g)',
                    controller: _stone,
                    icon: Icons.diamond_outlined,
                    onChanged: (_) => _recalcNet(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Net weight (g)',
              controller: _net,
              icon: Icons.balance_outlined,
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Pricing'),
            _Dropdown<String>(
              label: 'Making charge type',
              value: _makingChargeType,
              icon: Icons.build_outlined,
              items: const [
                DropdownMenuItem(value: 'perGram', child: Text('Per gram')),
                DropdownMenuItem(value: 'fixed', child: Text('Fixed')),
              ],
              onChanged: (v) =>
                  setState(() => _makingChargeType = v ?? 'perGram'),
            ),
            const SizedBox(height: DsSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: _makingChargeType == 'fixed'
                        ? 'Making (fixed)'
                        : 'Making (per g)',
                    controller: _makingCharge,
                    icon: Icons.attach_money_rounded,
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _NumField(
                    label: 'Polish / wastage (g)',
                    controller: _wastage,
                    icon: Icons.auto_awesome_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Stone price',
                    controller: _stonePrice,
                    icon: Icons.diamond_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _NumField(
                    label: 'Purchase price',
                    controller: _purchasePrice,
                    icon: Icons.shopping_bag_outlined,
                  ),
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: _NumField(
                    label: 'Sale price',
                    controller: _salePrice,
                    icon: Icons.payments_outlined,
                    required: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DsSpacing.md),
            _NumField(
              label: 'Quantity',
              controller: _quantity,
              icon: Icons.numbers_rounded,
              required: true,
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Tag & barcode'),
            AppFormField(
              label: 'Tag number',
              controller: _tagNumber,
              prefixIcon: Icons.confirmation_number_outlined,
              enabled: false,
            ),
            const SizedBox(height: DsSpacing.md),
            AppFormField(
              label: 'Barcode',
              controller: _barcode,
              prefixIcon: Icons.qr_code_rounded,
              enabled: false,
            ),
            const SizedBox(height: DsSpacing.lg),
            _Section('Photos'),
            Builder(
              builder: (context) {
                final existing =
                    context.watch<InventoryProvider>().itemImages[
                            widget.item.id] ??
                        const [];
                if (existing.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: DsSpacing.sm),
                    child: Text(
                      'No photos yet for this item.',
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: DsSpacing.sm),
                  child: Wrap(
                    spacing: DsSpacing.sm,
                    runSpacing: DsSpacing.sm,
                    children: [
                      for (final img in existing)
                        SizedBox(
                          width: 88,
                          height: 88,
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: DsRadius.mdR,
                                child: ItemImageView(
                                  imagePath: img.imagePath,
                                  width: 88,
                                  height: 88,
                                ),
                              ),
                              if (img.id != null)
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: GestureDetector(
                                    onTap: () => _deleteExisting(img.id!),
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: DsColors.ink900
                                            .withValues(alpha: .75),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            AppButton.secondary(
              label: _newImages.isEmpty ? 'Add images' : 'Add more',
              icon: Icons.image_outlined,
              onPressed: _pickImages,
              fullWidth: true,
            ),
            if (_newImages.isNotEmpty) ...[
              const SizedBox(height: DsSpacing.sm),
              _ImageGrid(
                files: _newImages,
                onRemove: (i) => setState(() => _newImages.removeAt(i)),
              ),
            ],
            if (_barcode.text.isNotEmpty) ...[
              const SizedBox(height: DsSpacing.lg),
              _BarcodePreview(
                shopName: shopName,
                tagNumber: _tagNumber.text,
                barcode: _barcode.text,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────
// Local widgets (mirror add modal — keeps both self-contained).
// ───────────────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DsSpacing.sm),
      child: Text(
        text.toUpperCase(),
        style: DsType.label(color: DsColors.gold700),
      ),
    );
  }
}

class _NumField extends StatelessWidget {
  const _NumField({
    required this.label,
    required this.controller,
    required this.icon,
    this.required = false,
    this.onChanged,
  });
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final bool required;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return AppFormField(
      label: label,
      controller: controller,
      prefixIcon: icon,
      hint: '0',
      required: required,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
      ],
      onChanged: onChanged,
      validator: (v) {
        if (!required && (v == null || v.trim().isEmpty)) return null;
        final n = double.tryParse((v ?? '').trim());
        if (n == null || n < 0) return 'Enter a valid number';
        return null;
      },
    );
  }
}

class _Dropdown<T> extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.icon,
    required this.items,
    required this.onChanged,
  });
  final String label;
  final T? value;
  final IconData icon;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: DsType.label(color: DsColors.textSecondary),
        ),
        const SizedBox(height: DsSpacing.xs + 2),
        DropdownButtonFormField<T>(
          initialValue: value,
          isExpanded: true,
          style: DsType.body(),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, size: 18, color: DsColors.ink400),
          ),
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ImageGrid extends StatelessWidget {
  const _ImageGrid({required this.files, required this.onRemove});
  final List<File> files;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: DsSpacing.sm,
      runSpacing: DsSpacing.sm,
      children: [
        for (var i = 0; i < files.length; i++)
          SizedBox(
            width: 88,
            height: 88,
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: DsRadius.mdR,
                  child: Image.file(
                    files[i],
                    width: 88,
                    height: 88,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: GestureDetector(
                    onTap: () => onRemove(i),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: DsColors.ink900.withValues(alpha: .75),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: Colors.white,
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
}

class _BarcodePreview extends StatelessWidget {
  const _BarcodePreview({
    required this.shopName,
    required this.tagNumber,
    required this.barcode,
  });
  final String shopName;
  final String tagNumber;
  final String barcode;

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
        children: [
          Text(shopName.toUpperCase(), style: DsType.bodyStrong()),
          const SizedBox(height: 2),
          Text(tagNumber, style: DsType.small(color: DsColors.textSecondary)),
          const SizedBox(height: DsSpacing.sm),
          BarcodeWidget(
            barcode: Barcode.code128(),
            data: barcode,
            width: 220,
            height: 60,
            drawText: true,
            color: DsColors.ink900,
          ),
        ],
      ),
    );
  }
}
