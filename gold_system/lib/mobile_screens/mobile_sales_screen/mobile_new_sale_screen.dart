import 'package:assan_jewel/core/gold_calc.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../../core/invoice_helper.dart';
import '../../../core/receipt_builder.dart';
import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/customer_model.dart';
import '../../models/jewellery_item_model.dart';
import '../../models/payment_model.dart';
import '../../models/sale_model.dart';
import '../../providers/customer_provider.dart';
import '../../providers/gold_rate_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/sale_provider.dart';
import '../../providers/settings_provider.dart';
import '../../screens/widgets/item_image_view.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import '../widgets/mobile_screen_guide.dart';
import 'mobile_post_sale_receipt_sheet.dart';

/// Modern Atelier mobile new-sale screen. Stack layout (rates banner →
/// search + purity → product grid → cart → billing → payment) on
/// `MobileScaffold`. All cart / sale logic in `SaleProvider` unchanged.
class MobileNewSaleScreen extends StatefulWidget {
  const MobileNewSaleScreen({super.key});

  @override
  State<MobileNewSaleScreen> createState() => _MobileNewSaleScreenState();
}

class _MobileNewSaleScreenState extends State<MobileNewSaleScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _discountCtrl = TextEditingController();
  final _paymentCtrl = TextEditingController();

  String _paymentMethod = 'cash';
  CustomerModel? _selectedCustomer;
  String _selectedPurity = GoldCalc.defaultPurity;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final inventory = context.read<InventoryProvider>();
      final goldRateProvider = context.read<GoldRateProvider>();
      final saleProvider = context.read<SaleProvider>();
      final customerProvider = context.read<CustomerProvider>();

      await Future.wait([
        inventory.loadItems(),
        goldRateProvider.loadRates(),
        customerProvider.loadCustomers(),
      ]);
      if (!mounted) return;

      saleProvider.setPurity(
        _selectedPurity,
        goldRateProvider.rateFor(_selectedPurity),
        rate24k: goldRateProvider.effectiveRate?.rate24k ?? 0,
      );
      setState(() => _isLoading = false);
    });
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _paymentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saleProvider = context.watch<SaleProvider>();
    final inventoryProvider = context.watch<InventoryProvider>();
    final goldRateProvider = context.watch<GoldRateProvider>();
    final latestRate = goldRateProvider.rates.isNotEmpty
        ? goldRateProvider.rates.first
        : null;

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'New Sale'),
      title: 'New sale',
      subtitle: saleProvider.cartItems.isEmpty
          ? 'Empty cart'
          : '${saleProvider.cartItems.length} in cart',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      actions: [
        MobileAppBarAction(
          icon: Icons.qr_code_scanner_rounded,
          tooltip: 'Scan barcode',
          onTap: _scanBarcode,
        ),
        MobileScreenGuide.actionFor(context, ScreenGuides.newSale),
      ],
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                DsSpacing.md,
                DsSpacing.md,
                DsSpacing.md,
                DsSpacing.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (latestRate != null)
                    _RatesBanner(latestRate: latestRate),
                  if (latestRate != null) const SizedBox(height: DsSpacing.md),
                  _searchAndPurity(inventoryProvider),
                  const SizedBox(height: DsSpacing.lg),
                  _SectionTitle('Available items'),
                  const SizedBox(height: DsSpacing.sm),
                  _productGrid(inventoryProvider),
                  const SizedBox(height: DsSpacing.xl),
                  _SectionTitle('Customer'),
                  const SizedBox(height: DsSpacing.sm),
                  _customerRow(),
                  const SizedBox(height: DsSpacing.xl),
                  _SectionTitle('Order items'),
                  const SizedBox(height: DsSpacing.sm),
                  _cartItems(saleProvider, inventoryProvider),
                  const SizedBox(height: DsSpacing.xl),
                  _SectionTitle('Billing'),
                  const SizedBox(height: DsSpacing.sm),
                  _billing(saleProvider),
                  const SizedBox(height: DsSpacing.xl),
                  _SectionTitle('Payment'),
                  const SizedBox(height: DsSpacing.sm),
                  _payment(saleProvider),
                  const SizedBox(height: DsSpacing.xl),
                  AppButton.primary(
                    label: 'Complete sale',
                    icon: Icons.check_circle_outline_rounded,
                    size: AppButtonSize.lg,
                    fullWidth: true,
                    onPressed: saleProvider.cartItems.isEmpty
                        ? null
                        : () => _completeSale(saleProvider),
                  ),
                ],
              ),
            ),
    );
  }

  // ─── BUILDER SLICES ────────────────────────────────────────────

  Widget _searchAndPurity(InventoryProvider inventory) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            style: DsType.body(),
            onChanged: inventory.setSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Search item, tag…',
              prefixIcon: Icon(Icons.search_rounded, size: 18),
            ),
          ),
        ),
        const SizedBox(width: DsSpacing.sm),
        Expanded(
          flex: 2,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: DsColors.surface0,
              borderRadius: DsRadius.smR,
              border: Border.all(color: DsColors.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedPurity,
                isExpanded: true,
                style: DsType.bodyStrong(),
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                items: [
                  for (final code in GoldCalc.purityCodes)
                    DropdownMenuItem(
                      value: code,
                      child: Text(GoldCalc.purityLabel(code)),
                    ),
                ],
                onChanged: (v) =>
                    _changePurity(v ?? GoldCalc.defaultPurity),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _productGrid(InventoryProvider inventory) {
    if (inventory.filteredItems.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: DsSpacing.xl),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: DsColors.surface0,
          borderRadius: DsRadius.mdR,
          border: Border.all(color: DsColors.border),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.inventory_2_outlined,
              size: 32,
              color: DsColors.textSecondary,
            ),
            const SizedBox(height: 6),
            Text(
              'No items match.',
              style: DsType.small(color: DsColors.textSecondary),
            ),
          ],
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: DsSpacing.sm,
        mainAxisSpacing: DsSpacing.sm,
        childAspectRatio: 0.74,
      ),
      itemCount: inventory.filteredItems.length,
      itemBuilder: (context, index) {
        final item = inventory.filteredItems[index];
        if (!inventory.itemImages.containsKey(item.id)) {
          inventory.loadItemImages(item.id!);
        }
        final imagePath =
            inventory.itemImages[item.id]?.isNotEmpty == true
                ? inventory.itemImages[item.id]!.first.imagePath
                : null;
        return _ProductCard(
          item: item,
          imagePath: imagePath,
          onTap: () => _weightPopup(item),
        );
      },
    );
  }

  Widget _customerRow() {
    final customerProvider = context.watch<CustomerProvider>();
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: DsColors.surface0,
              borderRadius: DsRadius.smR,
              border: Border.all(color: DsColors.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<CustomerModel>(
                isExpanded: true,
                hint: Row(
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 16,
                      color: DsColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Select customer',
                      style: DsType.body(color: DsColors.textSecondary),
                    ),
                  ],
                ),
                value: _selectedCustomer,
                style: DsType.body(),
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                items: customerProvider.customers
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(c.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  setState(() => _selectedCustomer = val);
                  context.read<SaleProvider>().setCustomer(val?.id);
                },
              ),
            ),
          ),
        ),
        const SizedBox(width: DsSpacing.sm),
        SizedBox(
          height: 48,
          child: AppButton.secondary(
            label: 'Add',
            icon: Icons.person_add_alt_1_outlined,
            onPressed: () => _showAddCustomerSheet(),
          ),
        ),
      ],
    );
  }

  Widget _cartItems(SaleProvider saleProvider, InventoryProvider inventory) {
    if (saleProvider.cartItems.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: DsSpacing.xl),
        decoration: BoxDecoration(
          color: DsColors.surface0,
          borderRadius: DsRadius.mdR,
          border: Border.all(color: DsColors.border),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.shopping_bag_outlined,
              size: 32,
              color: DsColors.textSecondary,
            ),
            const SizedBox(height: 6),
            Text(
              'Your cart is empty.',
              style: DsType.small(color: DsColors.textSecondary),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < saleProvider.cartItems.length; i++) ...[
          if (i > 0) const SizedBox(height: DsSpacing.sm),
          _CartItemTile(
            item: inventory.items.firstWhere(
              (x) => x.id == saleProvider.cartItems[i].itemId,
              orElse: () => JewelleryItemModel(name: 'Item'),
            ),
            cartItem: saleProvider.cartItems[i],
            onTap: () => _editWeightPopup(
              i,
              saleProvider.cartItems[i].weight ?? 0,
            ),
            onRemove: () => saleProvider.removeItemFromCart(i),
          ),
        ],
      ],
    );
  }

  Widget _billing(SaleProvider saleProvider) {
    final total = saleProvider.calculateTotal();
    final discount = double.tryParse(_discountCtrl.text) ?? 0;
    final finalAmount = total - discount;

    return Container(
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        children: [
          _BillingRow(
            label: 'Sub total',
            value: 'Rs ${total.toStringAsFixed(0)}',
          ),
          const SizedBox(height: DsSpacing.md),
          TextField(
            controller: _discountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
            ],
            style: DsType.body(),
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Discount',
              hintText: '0',
              prefixText: 'Rs ',
              prefixIcon: Icon(Icons.discount_outlined, size: 18),
            ),
          ),
          const SizedBox(height: DsSpacing.md),
          const Divider(color: DsColors.divider, height: 1),
          const SizedBox(height: DsSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Grand total', style: DsType.bodyStrong()),
              Text(
                'Rs ${finalAmount.toStringAsFixed(0)}',
                style: DsType.h2(color: DsColors.gold700),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _payment(SaleProvider saleProvider) {
    final total = saleProvider.calculateTotal();
    final discount = double.tryParse(_discountCtrl.text) ?? 0;
    final finalAmount = total - discount;

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: DsColors.surface0,
              borderRadius: DsRadius.smR,
              border: Border.all(color: DsColors.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _paymentMethod,
                isExpanded: true,
                style: DsType.bodyStrong(),
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'card', child: Text('Card')),
                  DropdownMenuItem(value: 'bank', child: Text('Bank')),
                ],
                onChanged: (v) =>
                    setState(() => _paymentMethod = v ?? 'cash'),
              ),
            ),
          ),
        ),
        const SizedBox(width: DsSpacing.sm),
        Expanded(
          flex: 3,
          child: TextField(
            controller: _paymentCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
            ],
            style: DsType.body(),
            decoration: InputDecoration(
              labelText: 'Received',
              hintText: '0',
              prefixText: 'Rs ',
              floatingLabelBehavior: FloatingLabelBehavior.always,
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: TextButton(
                  onPressed: () => setState(
                    () => _paymentCtrl.text = finalAmount.toStringAsFixed(0),
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 32),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'FULL',
                    style: DsType.label(color: DsColors.gold700),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── LOGIC ──────────────────────────────────────────────────────

  void _changePurity(String purity) {
    setState(() => _selectedPurity = purity);
    final rateProvider = context.read<GoldRateProvider>();
    context.read<SaleProvider>().setPurity(
          purity,
          rateProvider.rateFor(purity),
          rate24k: rateProvider.effectiveRate?.rate24k ?? 0,
        );
  }

  Future<void> _completeSale(SaleProvider saleProvider) async {
    if (saleProvider.cartItems.isEmpty) {
      _toast('Cart is empty.');
      return;
    }
    final total = saleProvider.calculateTotal();
    final discount = double.tryParse(_discountCtrl.text) ?? 0;
    final finalAmount = total - discount;
    final paymentAmount = double.tryParse(_paymentCtrl.text) ?? 0;
    if (paymentAmount < 0) {
      _toast('Invalid payment amount.');
      return;
    }

    // Snapshots taken before any async gaps so context isn't reused later.
    final selectedCustomer = _selectedCustomer;
    final inventorySnapshot =
        List.of(context.read<InventoryProvider>().items);
    final settings = context.read<SettingsProvider>().settings;
    final cartSnapshot = List.of(saleProvider.cartItems);

    final remaining = finalAmount - paymentAmount;
    final invoiceNumber = await InvoiceHelper.generateInvoiceNumber();
    if (!mounted) return;

    final sale = SaleModel(
      customerId: selectedCustomer?.id,
      invoiceNumber: invoiceNumber,
      totalAmount: total,
      discount: discount,
      finalAmount: finalAmount,
      paymentMethod: _paymentMethod,
      paymentStatus: paymentAmount >= finalAmount ? 'paid' : 'partial',
      remainingAmount: remaining > 0 ? remaining : 0,
      // Stamped here (not only inside createSale) so the receipt built
      // from this object right after the save carries the date and the
      // rates the sale was priced at.
      createdOn: DateTime.now().toIso8601String(),
      goldRate24k: saleProvider.rate24k,
      goldRateUsed: saleProvider.goldRate,
    );
    final payment = PaymentModel(
      amount: paymentAmount,
      method: _paymentMethod,
      paymentDate: DateTime.now().toString(),
    );

    final success = await saleProvider.createSale(
      sale: sale,
      payments: [payment],
    );
    if (!mounted) return;

    if (!success) {
      _toast('Sale could not be saved. Please try again.');
      return;
    }

    final receiptData = ReceiptBuilder.fromSale(
      sale: sale.copyWith(invoiceNumber: invoiceNumber),
      saleItems: cartSnapshot,
      payments: [payment],
      inventory: inventorySnapshot,
      customer: selectedCustomer,
      settings: settings,
    );

    _paymentCtrl.clear();
    _discountCtrl.clear();
    setState(() => _selectedCustomer = null);

    await MobilePostSaleReceiptSheet.show(context, receiptData);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ─── DIALOGS / SHEETS ────────────────────────────────────────────

  void _scanBarcode() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: DsColors.scrim,
      builder: (_) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: const BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: DsSpacing.sm),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(DsSpacing.md),
                child: Row(
                  children: [
                    const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: DsColors.gold400,
                      size: 18,
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    Text(
                      'Scan barcode',
                      style: DsType.bodyStrong(color: Colors.white),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ClipRRect(
                  child: MobileScanner(
                    onDetect: (capture) {
                      final code = capture.barcodes.first.rawValue;
                      if (code != null) {
                        final item = context
                            .read<InventoryProvider>()
                            .items
                            .firstWhere(
                              (e) =>
                                  e.tagNumber == code || e.barcode == code,
                              orElse: () =>
                                  JewelleryItemModel(name: 'Unknown'),
                            );
                        Navigator.pop(context);
                        if (item.id != null) _weightPopup(item);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _weightPopup(JewelleryItemModel item) {
    final controller = TextEditingController(text: item.netWeight.toString());
    MobileSheetShell.show(
      context,
      builder: (sheetCtx) => MobileSheetShell(
        title: 'Add ${item.name ?? "item"}',
        subtitle: 'Confirm the selling weight for this piece.',
        icon: Icons.shopping_bag_outlined,
        primaryLabel: 'Add to cart',
        primaryIcon: Icons.add_rounded,
        onPrimary: () {
          context.read<SaleProvider>().addItemToCart(
                item: item,
                netWeight:
                    double.tryParse(controller.text) ?? item.netWeight,
              );
          Navigator.of(sheetCtx).pop();
          _toast('Added to cart.');
        },
        body: AppFormField(
          label: 'Weight (g)',
          controller: controller,
          prefixIcon: Icons.scale_outlined,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
          ],
          autofocus: true,
        ),
      ),
    );
  }

  void _editWeightPopup(int index, double weight) {
    final controller = TextEditingController(text: weight.toString());
    MobileSheetShell.show(
      context,
      builder: (sheetCtx) => MobileSheetShell(
        title: 'Edit weight',
        subtitle: 'Update the selling weight for this cart item.',
        icon: Icons.edit_outlined,
        primaryLabel: 'Update',
        primaryIcon: Icons.check_rounded,
        onPrimary: () {
          context.read<SaleProvider>().updateCartItem(
                index,
                double.tryParse(controller.text) ?? weight,
              );
          Navigator.of(sheetCtx).pop();
        },
        body: AppFormField(
          label: 'Weight (g)',
          controller: controller,
          prefixIcon: Icons.scale_outlined,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
          ],
          autofocus: true,
        ),
      ),
    );
  }

  void _showAddCustomerSheet() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    MobileSheetShell.show(
      context,
      builder: (sheetCtx) => MobileSheetShell(
        title: 'Quick add customer',
        subtitle: 'Name and phone are enough to get going.',
        icon: Icons.person_add_alt_1_outlined,
        primaryLabel: 'Create',
        primaryIcon: Icons.check_rounded,
        onPrimary: () async {
          if (!(formKey.currentState?.validate() ?? false)) return;
          final cp = context.read<CustomerProvider>();
          await cp.addCustomer(
            CustomerModel(
              name: nameCtrl.text.trim(),
              phone: phoneCtrl.text.trim(),
              createdOn: DateTime.now().toIso8601String(),
            ),
          );
          await cp.loadCustomers();
          if (sheetCtx.mounted && Navigator.of(sheetCtx).canPop()) {
            Navigator.of(sheetCtx).pop();
          }
        },
        body: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppFormField(
                label: 'Customer name',
                controller: nameCtrl,
                prefixIcon: Icons.person_outline_rounded,
                required: true,
                textCapitalization: TextCapitalization.words,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Name is required'
                    : null,
              ),
              const SizedBox(height: DsSpacing.md),
              AppFormField(
                label: 'Phone',
                controller: phoneCtrl,
                prefixIcon: Icons.call_outlined,
                required: true,
                keyboardType: TextInputType.phone,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Phone is required'
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────
// Supporting widgets
// ────────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(text, style: DsType.h3()),
    );
  }
}

class _RatesBanner extends StatelessWidget {
  const _RatesBanner({required this.latestRate});
  final dynamic latestRate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.md,
        vertical: DsSpacing.sm + 4,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [DsColors.ink900, DsColors.ink800],
        ),
        borderRadius: DsRadius.mdR,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: DsColors.gold500.withValues(alpha: .18),
              borderRadius: DsRadius.smR,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.show_chart_rounded,
              color: DsColors.gold400,
              size: 16,
            ),
          ),
          const SizedBox(width: DsSpacing.sm + 2),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _RateItem(label: '24K', rate: latestRate.rate24k),
                Container(width: 1, height: 26, color: Colors.white12),
                _RateItem(label: '22K', rate: latestRate.rate22k),
                Container(width: 1, height: 26, color: Colors.white12),
                _RateItem(label: '21K', rate: latestRate.rate21k),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RateItem extends StatelessWidget {
  const _RateItem({required this.label, required this.rate});
  final String label;
  final double rate;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: DsType.label(color: Colors.white60)),
        const SizedBox(height: 2),
        Text(
          'Rs ${rate.toStringAsFixed(0)}',
          style: DsType.bodyStrong(color: Colors.white),
        ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.item,
    required this.imagePath,
    required this.onTap,
  });
  final JewelleryItemModel item;
  final String? imagePath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: DsColors.surface0,
          borderRadius: DsRadius.mdR,
          border: Border.all(color: DsColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
                child: imagePath != null
                    ? ItemImageView(
                        imagePath: imagePath,
                        width: double.infinity,
                        placeholder: _placeholder(),
                      )
                    : _placeholder(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(DsSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name ?? 'Item',
                    style: DsType.bodyStrong(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.netWeight}g · ${item.tagNumber ?? "—"}',
                    style: DsType.small(color: DsColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: DsSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: DsColors.gold500.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '+ ADD',
                      style: DsType.label(color: DsColors.gold700)
                          .copyWith(letterSpacing: 1.2),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [DsColors.gold50, DsColors.gold100],
          ),
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.diamond_outlined,
          color: DsColors.gold500,
          size: 28,
        ),
      );
}

class _CartItemTile extends StatelessWidget {
  const _CartItemTile({
    required this.item,
    required this.cartItem,
    required this.onTap,
    required this.onRemove,
  });
  final JewelleryItemModel item;
  final dynamic cartItem;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: DsRadius.mdR,
      child: Container(
        padding: const EdgeInsets.all(DsSpacing.sm + 2),
        decoration: BoxDecoration(
          color: DsColors.surface0,
          borderRadius: DsRadius.mdR,
          border: Border.all(color: DsColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: DsColors.gold500.withValues(alpha: .14),
                borderRadius: DsRadius.smR,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.shopping_bag_outlined,
                color: DsColors.gold700,
                size: 18,
              ),
            ),
            const SizedBox(width: DsSpacing.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name ?? 'Item',
                    style: DsType.bodyStrong(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${cartItem.weight}g · Rs ${cartItem.price?.toStringAsFixed(0)}',
                    style: DsType.small(color: DsColors.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: DsColors.danger,
                size: 20,
              ),
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(6),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillingRow extends StatelessWidget {
  const _BillingRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: DsType.body(color: DsColors.textSecondary)),
        Text(value, style: DsType.bodyStrong()),
      ],
    );
  }
}
