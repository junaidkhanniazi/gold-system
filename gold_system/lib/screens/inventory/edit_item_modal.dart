import 'dart:io';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../models/jewellery_item_model.dart';
import '../../providers/category_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/settings_provider.dart';
import '../widgets/item_image_view.dart';
import '../widgets/modal_helpers.dart';

/// Modern Atelier "Edit jewellery item" dialog.
class EditItemModal extends StatefulWidget {
  const EditItemModal({super.key, required this.item});

  final JewelleryItemModel item;

  @override
  State<EditItemModal> createState() => _EditItemModalState();
}

class _EditItemModalState extends State<EditItemModal> {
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
  late final TextEditingController _quantity;
  late final TextEditingController _barcode;
  late final TextEditingController _tagNumber;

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
    _quantity = TextEditingController(text: item.quantity.toString());
    _barcode = TextEditingController(text: item.barcode ?? '');
    _tagNumber = TextEditingController(text: item.tagNumber ?? '');

    _metalType = item.metalType ?? 'gold';
    _purity = item.purity ?? '22k';
    _makingChargeType = item.makingChargeType ?? 'perGram';
    _categoryId = item.categoryId;

    // Load the item's existing photos so they're visible while editing.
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
    _quantity.dispose();
    _barcode.dispose();
    _tagNumber.dispose();
    super.dispose();
  }

  void _recalcNet() {
    final g = double.tryParse(_gross.text) ?? 0;
    final s = double.tryParse(_stone.text) ?? 0;
    _net.text = (g - s).toStringAsFixed(3);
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
          const SnackBar(content: Text('Image must be smaller than 2MB')),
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
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to update: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopName =
        context.watch<SettingsProvider>().settings?.shopName ?? 'SHOP';
    final categories = context.watch<CategoryProvider>().categories;

    return AppDialogShell(
      title: 'Edit jewellery item',
      subtitle: 'Adjust weights, pricing or quantity for this piece.',
      icon: Icons.edit_outlined,
      maxWidth: 820,
      primaryLabel: 'Save changes',
      primaryIcon: Icons.check_rounded,
      primaryLoading: _busy,
      onPrimary: _busy ? null : _save,
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFormSection(
              title: 'Identity',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: Column(
                children: [
                  AppFormRow(
                    children: [
                      AppFormField(
                        label: 'Item name',
                        controller: _name,
                        prefixIcon: Icons.inventory_2_outlined,
                        required: true,
                        textCapitalization: TextCapitalization.words,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Name is required'
                            : null,
                      ),
                      ModalChoiceField<int>(
                        label: 'Category',
                        value: _categoryId,
                        icon: Icons.category_outlined,
                        items: [
                          for (final c in categories)
                            if (c.id != null)
                              (value: c.id!, label: c.name),
                        ],
                        onChanged: (v) => setState(() => _categoryId = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.md),
                  AppFormRow(
                    children: [
                      ModalChoiceField<String>(
                        label: 'Metal type',
                        value: _metalType,
                        icon: Icons.diamond_outlined,
                        items: const [
                          (value: 'gold', label: 'Gold'),
                          (value: 'silver', label: 'Silver'),
                        ],
                        onChanged: (v) =>
                            setState(() => _metalType = v ?? 'gold'),
                      ),
                      ModalChoiceField<String>(
                        label: 'Purity',
                        value: _purity,
                        icon: Icons.verified_outlined,
                        items: const [
                          (value: '24k', label: '24k'),
                          (value: '22k', label: '22k'),
                          (value: '21k', label: '21k'),
                          (value: '18k', label: '18k'),
                        ],
                        onChanged: (v) => setState(() => _purity = v ?? '22k'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Weight breakdown',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: AppFormRow(
                children: [
                  ModalNumField(
                    label: 'Gross weight (g)',
                    controller: _gross,
                    icon: Icons.scale_outlined,
                    required: true,
                    onChanged: (_) => _recalcNet(),
                  ),
                  ModalNumField(
                    label: 'Stone weight (g)',
                    controller: _stone,
                    icon: Icons.diamond_outlined,
                    onChanged: (_) => _recalcNet(),
                  ),
                  ModalNumField(
                    label: 'Net weight (g)',
                    controller: _net,
                    icon: Icons.balance_outlined,
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Pricing',
              description:
                  'A per-gram making charge is applied to net weight. '
                  'Polish/wastage is charged as metal: gold is priced on '
                  'net + wastage.',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: Column(
                children: [
                  AppFormRow(
                    children: [
                      ModalChoiceField<String>(
                        label: 'Making charge type',
                        value: _makingChargeType,
                        icon: Icons.build_outlined,
                        items: const [
                          (value: 'perGram', label: 'Per gram'),
                          (value: 'fixed', label: 'Fixed amount'),
                        ],
                        onChanged: (v) => setState(
                          () => _makingChargeType = v ?? 'perGram',
                        ),
                      ),
                      ModalNumField(
                        label: _makingChargeType == 'fixed'
                            ? 'Making charge (Rs, fixed)'
                            : 'Making charge (Rs per gram)',
                        controller: _makingCharge,
                        icon: Icons.attach_money_rounded,
                      ),
                      ModalNumField(
                        label: 'Polish / wastage (g)',
                        controller: _wastage,
                        icon: Icons.auto_awesome_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.md),
                  AppFormRow(
                    children: [
                      ModalNumField(
                        label: 'Stone price',
                        controller: _stonePrice,
                        icon: Icons.diamond_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: DsSpacing.md),
                  AppFormRow(
                    children: [
                      ModalNumField(
                        label: 'Purchase price',
                        controller: _purchasePrice,
                        icon: Icons.shopping_bag_outlined,
                      ),
                      ModalNumField(
                        label: 'Sale price',
                        controller: _salePrice,
                        icon: Icons.payments_outlined,
                        required: true,
                      ),
                      ModalNumField(
                        label: 'Quantity',
                        controller: _quantity,
                        icon: Icons.numbers_rounded,
                        required: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Tag & barcode',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: AppFormRow(
                children: [
                  AppFormField(
                    label: 'Tag number',
                    controller: _tagNumber,
                    prefixIcon: Icons.confirmation_number_outlined,
                    enabled: false,
                  ),
                  AppFormField(
                    label: 'Barcode',
                    controller: _barcode,
                    prefixIcon: Icons.qr_code_rounded,
                    enabled: false,
                  ),
                ],
              ),
            ),
            AppFormSection(
              title: 'Add photos',
              description: 'New images are added — existing ones remain.',
              padding: const EdgeInsets.only(bottom: DsSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Consumer<InventoryProvider>(
                    builder: (context, inv, _) {
                      final existing = inv.itemImages[widget.item.id] ??
                          const [];
                      if (existing.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: DsSpacing.md),
                        child: Wrap(
                          spacing: DsSpacing.sm,
                          runSpacing: DsSpacing.sm,
                          children: [
                            for (final img in existing)
                              SizedBox(
                                width: 96,
                                height: 96,
                                child: Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: DsRadius.mdR,
                                      child: ItemImageView(
                                        imagePath: img.imagePath,
                                        width: 96,
                                        height: 96,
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
                                              borderRadius:
                                                  BorderRadius.circular(12),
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
                    label: _newImages.isEmpty
                        ? 'Add images'
                        : 'Add more images',
                    icon: Icons.image_outlined,
                    onPressed: _pickImages,
                  ),
                  if (_newImages.isNotEmpty) ...[
                    const SizedBox(height: DsSpacing.md),
                    _ImageGrid(
                      files: _newImages,
                      onRemove: (i) => setState(() => _newImages.removeAt(i)),
                    ),
                  ],
                ],
              ),
            ),
            if (_barcode.text.isNotEmpty)
              AppFormSection(
                title: 'Preview',
                padding: EdgeInsets.zero,
                child: _BarcodePreview(
                  shopName: shopName,
                  tagNumber: _tagNumber.text,
                  barcode: _barcode.text,
                ),
              ),
          ],
        ),
      ),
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
            width: 96,
            height: 96,
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: DsRadius.mdR,
                  child: Image.file(
                    files[i],
                    width: 96,
                    height: 96,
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
                        color: DsColors.ink900.withValues(alpha: .7),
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
      padding: const EdgeInsets.all(DsSpacing.lg),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        children: [
          Text(
            shopName.toUpperCase(),
            style: DsType.bodyStrong(),
          ),
          const SizedBox(height: 2),
          Text(tagNumber, style: DsType.small(color: DsColors.textSecondary)),
          const SizedBox(height: DsSpacing.sm),
          BarcodeWidget(
            barcode: Barcode.code128(),
            data: barcode,
            width: 280,
            height: 70,
            drawText: true,
            color: DsColors.ink900,
          ),
        ],
      ),
    );
  }
}
