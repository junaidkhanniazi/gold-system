import 'package:assan_jewel/core/app_colors.dart';
import 'package:assan_jewel/core/gold_calc.dart';
import 'package:assan_jewel/core/receipt_builder.dart';
import 'package:assan_jewel/design_system/tokens/tokens.dart';
import 'package:assan_jewel/screens/widgets/item_image_view.dart';
import 'package:assan_jewel/providers/settings_provider.dart';
import 'package:assan_jewel/screens/sales/post_sale_receipt_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:assan_jewel/providers/sale_provider.dart';
import 'package:assan_jewel/providers/inventory_provider.dart';
import 'package:assan_jewel/providers/gold_rate_provider.dart';
import 'package:assan_jewel/providers/customer_provider.dart';

import 'package:assan_jewel/models/jewellery_item_model.dart';
import 'package:assan_jewel/models/sale_item_model.dart';
import 'package:assan_jewel/models/sale_model.dart';
import 'package:assan_jewel/models/payment_model.dart';
import 'package:assan_jewel/models/customer_model.dart';
import 'package:assan_jewel/core/invoice_helper.dart';
import 'package:assan_jewel/core/shortcut_manager.dart';
import 'package:assan_jewel/screens/customer/add_customer_modal.dart';

class NewSaleScreen extends StatefulWidget {
  const NewSaleScreen({super.key});

  @override
  State<NewSaleScreen> createState() => _NewSaleScreenState();
}

class _NewSaleScreenState extends State<NewSaleScreen> {
  final discountController = TextEditingController();
  final paymentController = TextEditingController();
  final searchController = TextEditingController();
  final FocusNode searchFocusNode = FocusNode();
  final FocusNode paymentFocusNode = FocusNode();
  final FocusNode discountFocusNode = FocusNode();
  final FocusNode mainFocusNode = FocusNode();
  final FocusNode customerDropdownFocusNode = FocusNode();

  // Added GlobalKey to programmatically open the customer popup menu
  final GlobalKey<PopupMenuButtonState<CustomerModel>> customerPopupKey =
      GlobalKey<PopupMenuButtonState<CustomerModel>>();

  bool isLoading = true;
  String paymentMethod = "cash";
  CustomerModel? selectedCustomer;
  /// The POS opens on 24K; the operator can switch at any time and every
  /// line in the cart is re-priced at the new karat's rate.
  String selectedPurity = GoldCalc.defaultPurity;

  /// Product Selection State
  int? selectedProductIndex;
  bool isProductSelectionMode = false;

  /// Customer Dropdown State
  bool isCustomerDropdownOpen = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final inventory = context.read<InventoryProvider>();
      final goldRateProvider = context.read<GoldRateProvider>();
      final saleProvider = context.read<SaleProvider>();
      final customerProvider = context.read<CustomerProvider>();

      await inventory.init();
      await goldRateProvider.init();
      await customerProvider.init();
      await inventory.loadItems();
      await goldRateProvider.loadRates();
      await customerProvider.loadCustomers();

      // Price off today's rate automatically. `rateFor` falls back to the
      // most recent rate when today's has not been entered yet, and derives
      // any karat that has no dedicated column from 24K.
      saleProvider.setPurity(
        selectedPurity,
        goldRateProvider.rateFor(selectedPurity),
        rate24k: goldRateProvider.effectiveRate?.rate24k ?? 0,
      );

      if (mounted) {
        setState(() {
          selectedCustomer = null; // No default customer
          isLoading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    searchFocusNode.dispose();
    paymentFocusNode.dispose();
    discountFocusNode.dispose();
    mainFocusNode.dispose();
    customerDropdownFocusNode.dispose();
    super.dispose();
  }

  // ── SHORTCUT HANDLERS ────────────────────────────────────────

  void _focusSearch() {
    searchController.clear();
    searchFocusNode.requestFocus();
    setState(() {
      isProductSelectionMode = false;
      selectedProductIndex = null;
    });
  }

  void _focusCustomerDropdown() {
    _clearProductSelection();
    customerDropdownFocusNode.requestFocus();
    // Programmatically open the dropdown menu
    customerPopupKey.currentState?.showButtonMenu();
  }

  void _switchPurity(String purity) {
    setState(() => selectedPurity = purity);
    final rateProvider = context.read<GoldRateProvider>();
    context.read<SaleProvider>().setPurity(
          purity,
          rateProvider.rateFor(purity),
          rate24k: rateProvider.effectiveRate?.rate24k ?? 0,
        );
  }

  void _selectFirstProduct() {
    final inventoryProvider = context.read<InventoryProvider>();
    if (inventoryProvider.filteredItems.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("No products available")));
      return;
    }
    setState(() {
      isProductSelectionMode = true;
      selectedProductIndex = 0;
    });
    debugPrint("✅ Product Selection Mode ON - First product selected");
  }

  void _navigateProductLeft() {
    if (!isProductSelectionMode || selectedProductIndex == null) {
      return;
    }
    final inventoryProvider = context.read<InventoryProvider>();
    if (inventoryProvider.filteredItems.isEmpty) {
      return;
    }
    setState(() {
      if (selectedProductIndex! > 0) {
        selectedProductIndex = selectedProductIndex! - 1;
      } else {
        selectedProductIndex = inventoryProvider.filteredItems.length - 1;
      }
    });
    debugPrint("⬅️ Navigate Left - Product index: $selectedProductIndex");
  }

  void _navigateProductRight() {
    if (!isProductSelectionMode || selectedProductIndex == null) {
      return;
    }
    final inventoryProvider = context.read<InventoryProvider>();
    if (inventoryProvider.filteredItems.isEmpty) {
      return;
    }
    setState(() {
      if (selectedProductIndex! < inventoryProvider.filteredItems.length - 1) {
        selectedProductIndex = selectedProductIndex! + 1;
      } else {
        selectedProductIndex = 0;
      }
    });
    debugPrint("➡️ Navigate Right - Product index: $selectedProductIndex");
  }

  void _addSelectedProductToCart() {
    if (!isProductSelectionMode || selectedProductIndex == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Press CTRL+A to select a product first"),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final inventoryProvider = context.read<InventoryProvider>();
    if (selectedProductIndex! >= inventoryProvider.filteredItems.length) {
      return;
    }

    final selectedItem = inventoryProvider.filteredItems[selectedProductIndex!];
    _weightPopup(selectedItem);
  }

  void _editLastItem() {
    _clearProductSelection();
    final sp = context.read<SaleProvider>();
    if (sp.cartItems.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Cart is empty")));
      return;
    }
    _editWeightPopup(context, sp.cartItems.length - 1);
  }

  void _clearProductSelection() {
    setState(() {
      isProductSelectionMode = false;
      selectedProductIndex = null;
    });
  }

  void _removeLastItem() {
    _clearProductSelection();
    final sp = context.read<SaleProvider>();
    if (sp.cartItems.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Cart is empty")));
      return;
    }
    sp.removeItemFromCart(sp.cartItems.length - 1);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Item removed from cart")));
  }

  void _clearCart() {
    _clearProductSelection();
    final sp = context.read<SaleProvider>();
    if (sp.cartItems.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Cart is already empty")));
      return;
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Clear Cart?"),
        content: const Text("Are you sure you want to remove all items?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              sp.clearCart();
              Navigator.pop(context);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text("Cart cleared")));
            },
            child: const Text("Clear", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _focusPaymentField() {
    _clearProductSelection();
    paymentFocusNode.requestFocus();
  }

  void _payFull() {
    _clearProductSelection();
    final sp = context.read<SaleProvider>();
    final total = sp.calculateTotal();
    final discount = double.tryParse(discountController.text) ?? 0;
    final finalAmount = total - discount;
    paymentController.text = finalAmount.toStringAsFixed(0);
    paymentFocusNode.requestFocus();
  }

  void _togglePaymentMethod() {
    _clearProductSelection();
    setState(() {
      paymentMethod = paymentMethod == "cash"
          ? "card"
          : paymentMethod == "card"
          ? "bank"
          : "cash";
    });

    final methods = {"cash": "💵 Cash", "card": "💳 Card", "bank": "🏦 Bank"};
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Payment Method: ${methods[paymentMethod]}"),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _focusDiscountField() {
    _clearProductSelection();
    discountFocusNode.requestFocus();
  }

  void _applyQuickDiscount() {
    _clearProductSelection();
    final sp = context.read<SaleProvider>();
    final total = sp.calculateTotal();
    final discount = (total * 0.10).toStringAsFixed(0);
    discountController.text = discount;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("10% Discount Applied: Rs $discount")),
    );
  }

  void _showTotalsSummary() {
    _clearProductSelection();
    final sp = context.read<SaleProvider>();
    final total = sp.calculateTotal();
    final discount = double.tryParse(discountController.text) ?? 0;
    final finalAmount = total - discount;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Sale Summary"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _summaryLine("Subtotal", "Rs ${total.toStringAsFixed(0)}"),
            const SizedBox(height: 8),
            _summaryLine("Discount", "Rs ${discount.toStringAsFixed(0)}"),
            const Divider(height: 16),
            _summaryLine(
              "Total Payable",
              "Rs ${finalAmount.toStringAsFixed(0)}",
              isBold: true,
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(context),
            child: const Text("Done", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _summaryLine(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: isBold ? AppColors.primary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  void _completeSaleLogic(
    SaleProvider saleProvider,
    double total,
    double discount,
    double finalAmount,
    double paymentAmount,
  ) async {
    final remaining = finalAmount - paymentAmount;
    final invoiceNumber = await InvoiceHelper.generateInvoiceNumber();
    final sale = SaleModel(
      customerId: selectedCustomer?.id,
      invoiceNumber: invoiceNumber,
      totalAmount: total,
      discount: discount,
      finalAmount: finalAmount,
      paymentMethod: paymentMethod,
      paymentStatus: paymentAmount >= finalAmount ? "paid" : "partial",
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
      method: paymentMethod,
      paymentDate: DateTime.now().toString(),
    );
    // Capture the cart snapshot BEFORE createSale (which clears it).
    final cartSnapshot = List.of(saleProvider.cartItems);

    final success = await saleProvider.createSale(
      sale: sale,
      payments: [payment],
    );
    if (!mounted) return;

    if (!success) {
      _showError('Sale could not be saved. Please try again.');
      return;
    }

    // Build the rich ReceiptData from the snapshot + receipt settings
    // (header / footer / tax / showShopLogo all flow in here).
    final inventoryProvider = context.read<InventoryProvider>();
    final settingsProvider = context.read<SettingsProvider>();
    final settings = settingsProvider.settings;

    final receiptData = ReceiptBuilder.fromSale(
      sale: sale.copyWith(invoiceNumber: invoiceNumber),
      saleItems: cartSnapshot,
      payments: [payment],
      inventory: inventoryProvider.items,
      customer: selectedCustomer,
      settings: settings,
    );

    discountController.clear();
    paymentController.clear();
    setState(() {
      selectedCustomer = null;
      paymentMethod = 'cash';
      isProductSelectionMode = false;
      selectedProductIndex = null;
    });

    // Auto-show the premium receipt dialog with print / save / WhatsApp.
    await PostSaleReceiptDialog.show(context, receiptData);
  }

  void _completeSale() {
    _clearProductSelection();
    final sp = context.read<SaleProvider>();
    final total = sp.calculateTotal();
    final discount = double.tryParse(discountController.text) ?? 0;
    final finalAmount = total - discount;

    if (sp.cartItems.isEmpty) {
      _showError('Add at least one item before completing the sale.');
      return;
    }

    final paymentAmount = double.tryParse(paymentController.text) ?? 0;
    if (paymentAmount < 0) {
      _showError('Payment amount cannot be negative.');
      return;
    }

    _completeSaleLogic(sp, total, discount, finalAmount, paymentAmount);
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline_rounded,
                color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _resetNewSale() {
    final sp = context.read<SaleProvider>();
    sp.cartItems.clear();
    discountController.clear();
    paymentController.clear();
    setState(() {
      selectedCustomer = null;
      paymentMethod = "cash";
      isProductSelectionMode = false;
      selectedProductIndex = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Sale reset - ready for new transaction")),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saleProvider = context.watch<SaleProvider>();
    final inventoryProvider = context.watch<InventoryProvider>();
    final customerProvider = context.watch<CustomerProvider>();

    final total = saleProvider.calculateTotal();
    final discount = double.tryParse(discountController.text) ?? 0;
    final finalAmount = total - discount;

    final goldRateProvider = context.watch<GoldRateProvider>();
    final latestRate = goldRateProvider.effectiveRate;

    return Shortcuts(
      shortcuts: GoldPosShortcuts.getShortcuts(),
      child: Actions(
        actions: GoldPosActions.build(
          onFocusSearch: _focusSearch,
          onOpenBarcodeScanner: _scanBarcode,
          onSwitch24K: () => _switchPurity('24k'),
          onSwitch22K: () => _switchPurity('22k'),
          onSwitch21K: () => _switchPurity('21k'),
          onProductSelect: _selectFirstProduct,
          onProductNavigateLeft: _navigateProductLeft,
          onProductNavigateRight: _navigateProductRight,
          onEditLastItem: _editLastItem,
          onRemoveLastItem: _removeLastItem,
          onClearCart: _clearCart,
          onAddNewCustomer: () => _showAddCustomerModal(context),
          onFocusCustomerDropdown: _focusCustomerDropdown,
          onFocusPaymentField: _focusPaymentField,
          onPayFull: _payFull,
          onTogglePaymentMethod: _togglePaymentMethod,
          onFocusDiscountField: _focusDiscountField,
          onApplyQuickDiscount: _applyQuickDiscount,
          onShowTotalsSummary: _showTotalsSummary,
          onCompleteSale: _completeSale,
          onResetNewSale: _resetNewSale,
          onShowShortcutsHelp: () {
            GoldPosShortcutsDialog.show(
              context,
              onDismiss: () {
                mainFocusNode.requestFocus();
              },
            );
          },
        ),
        child: Focus(
          focusNode: mainFocusNode,
          autofocus: true,
          onKeyEvent: (node, event) {
            // Handle ENTER key when a product is selected via Ctrl+A flow.
            if (event is KeyDownEvent &&
                isProductSelectionMode &&
                selectedProductIndex != null &&
                event.logicalKey == LogicalKeyboardKey.enter) {
              _addSelectedProductToCart();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Scaffold(
            backgroundColor: DsColors.surface1,
            body: Column(
              children: [
                /// ── HEADER ────────────────────────────────
                _HeaderStrip(
                  onBack: () => Navigator.pop(context),
                  onShowShortcuts: () => GoldPosShortcutsDialog.show(context),
                  latestRate: latestRate,
                ),

                /// ── MAIN BODY ────────────────────────────
                if (isLoading)
                  const Expanded(
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                        strokeWidth: 2,
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          /// ── LEFT: PRODUCT PANEL ──────────────────
                          Expanded(
                            flex: 3,
                            child: _ProductPanel(
                              selectedPurity: selectedPurity,
                              saleProvider: saleProvider,
                              inventoryProvider: inventoryProvider,
                              searchController: searchController,
                              searchFocusNode: searchFocusNode,
                              selectedProductIndex: selectedProductIndex,
                              isProductSelectionMode: isProductSelectionMode,
                              onPurityChanged: (value) {
                                _switchPurity(value!);
                              },
                              onScanBarcode: _scanBarcode,
                              onItemTap: _weightPopup,
                            ),
                          ),

                          const SizedBox(width: 20),

                          /// ── RIGHT: CART PANEL ────────────────────
                          SizedBox(
                            width: 420,
                            child: _CartPanel(
                              saleProvider: saleProvider,
                              inventoryProvider: inventoryProvider,
                              customerProvider: customerProvider,
                              selectedCustomer: selectedCustomer,
                              discountController: discountController,
                              discountFocusNode: discountFocusNode,
                              paymentController: paymentController,
                              paymentFocusNode: paymentFocusNode,
                              customerDropdownFocusNode:
                                  customerDropdownFocusNode,
                              customerPopupKey:
                                  customerPopupKey, // Pass Key here
                              isCustomerDropdownOpen: isCustomerDropdownOpen,
                              onCustomerDropdownOpened: () {
                                setState(() {
                                  isCustomerDropdownOpen = false;
                                });
                              },
                              paymentMethod: paymentMethod,
                              total: total,
                              discount: discount,
                              finalAmount: finalAmount,
                              onCustomerChanged: (value) {
                                setState(() {
                                  selectedCustomer = value;
                                  isCustomerDropdownOpen = false;
                                });
                                context.read<SaleProvider>().setCustomer(
                                  value?.id,
                                );
                              },
                              onAddCustomer: () =>
                                  _showAddCustomerModal(context),
                              onPaymentMethodChanged: (value) {
                                setState(
                                  () => paymentMethod = value.toString(),
                                );
                              },
                              onDiscountChanged: (_) => setState(() {}),
                              onPayFull: _payFull,
                              onEditCartItem: (index, _) =>
                                  _editWeightPopup(context, index),
                              onCompleteSale: _completeSale,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                /// ── KEYBOARD HINT STRIP ───────────────────
                if (!isLoading)
                  _ShortcutHintBar(
                    onShowAll: () => GoldPosShortcutsDialog.show(context),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── BARCODE SCANNER ────────────────────────────────────────

  void _scanBarcode() {
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            width: 420,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                /// HEADER
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.qr_code_scanner,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        "Scan Barcode / QR",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),

                /// SCANNER AREA
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(20),
                  ),
                  child: SizedBox(
                    height: 340,
                    child: MobileScanner(
                      onDetect: (BarcodeCapture capture) {
                        final barcode = capture.barcodes.first;
                        final code = barcode.rawValue;
                        if (code == null) return;
                        final inventory = context.read<InventoryProvider>();
                        final item = inventory.items.firstWhere(
                          (e) => e.tagNumber == code || e.barcode == code,
                          orElse: () => JewelleryItemModel(name: "Unknown"),
                        );
                        Navigator.pop(context);
                        if (item.id != null) _weightPopup(item);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Opens the Modern Atelier `AddCustomerModal`, then auto-selects the
  /// newly-created customer for this sale so the cashier doesn't have
  /// to open the customer picker after creation.
  Future<void> _showAddCustomerModal(BuildContext context) async {
    final customerProvider = context.read<CustomerProvider>();
    final saleProvider = context.read<SaleProvider>();
    final beforeIds =
        customerProvider.customers.map((c) => c.id).whereType<int>().toSet();

    await showDialog<void>(
      context: context,
      barrierColor: DsColors.scrim,
      builder: (_) => const AddCustomerModal(),
    );

    if (!mounted) return;
    await customerProvider.loadCustomers();
    if (!mounted) return;

    // Newly created customer = the one whose id wasn't in the snapshot.
    CustomerModel? created;
    for (final c in customerProvider.customers) {
      if (c.id != null && !beforeIds.contains(c.id)) {
        created = c;
        break;
      }
    }
    if (created == null) return;

    setState(() => selectedCustomer = created);
    saleProvider.setCustomer(created.id);
  }

  void _weightPopup(JewelleryItemModel item) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AddToCartDialog(item: item, purity: selectedPurity),
    );
  }

  void _editWeightPopup(BuildContext context, int index) {
    final cart = context.read<SaleProvider>().cartItems;
    if (index < 0 || index >= cart.length) return;
    final line = cart[index];
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EditCartLineDialog(index: index, line: line),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// HEADER STRIP
// ══════════════════════════════════════════════════════════════════════════════

class _HeaderStrip extends StatelessWidget {
  final VoidCallback onBack;
  final VoidCallback onShowShortcuts;
  final dynamic latestRate;

  const _HeaderStrip({
    required this.onBack,
    required this.onShowShortcuts,
    required this.latestRate,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final date = "${now.day}/${now.month}/${now.year}";
    final h = now.hour.toString().padLeft(2, '0');
    final m = now.minute.toString().padLeft(2, '0');
    final time = "$h:$m";

    return Container(
      height: 56,
      decoration: const BoxDecoration(
        color: DsColors.ink900,
        border: Border(
          bottom: BorderSide(color: Color(0x22FFFFFF), width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
      child: Row(
        children: [
          /// BACK BUTTON
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onBack,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: DsSpacing.sm),

          /// APP MARK
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: DsColors.gold500.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(7),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.diamond_outlined,
              color: DsColors.gold400,
              size: 14,
            ),
          ),
          const SizedBox(width: DsSpacing.sm),
          Text(
            'NEW SALE',
            style: DsType.label(color: Colors.white).copyWith(
              letterSpacing: 1.8,
            ),
          ),

          _vDivider(),

          /// RATES LABEL
          const Icon(Icons.show_chart_rounded,
              color: DsColors.gold400, size: 14),
          const SizedBox(width: 6),
          Text(
            "TODAY'S RATES",
            style: DsType.label(color: DsColors.gold400)
                .copyWith(letterSpacing: 1.6),
          ),
          const SizedBox(width: DsSpacing.sm),

          /// RATES
          if (latestRate != null) ...[
            _rateItem('24K', '${latestRate.rate24k}'),
            _vDivider(),
            _rateItem('22K', '${latestRate.rate22k}'),
            _vDivider(),
            _rateItem('21K', '${latestRate.rate21k}'),
            _vDivider(),
            _rateItem('Silver', '${latestRate.silverRate}'),
          ],

          const Spacer(),

          /// SHORTCUTS BUTTON
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onShowShortcuts,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Tooltip(
                  message: 'Keyboard shortcuts (F12)',
                  child: Icon(
                    Icons.keyboard_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(width: DsSpacing.sm),

          /// DATE & TIME
          _infoChip(Icons.calendar_today_rounded, date),
          const SizedBox(width: DsSpacing.md),
          _infoChip(Icons.access_time_rounded, time),
        ],
      ),
    );
  }

  Widget _vDivider() {
    return Container(
      height: 22,
      width: 1,
      color: Colors.white.withValues(alpha: .12),
      margin: const EdgeInsets.symmetric(horizontal: DsSpacing.md),
    );
  }

  Widget _rateItem(String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: DsType.label(color: Colors.white60),
        ),
        const SizedBox(width: 5),
        Text(
          value,
          style: DsType.smallStrong(color: Colors.white),
        ),
      ],
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white60, size: 13),
        const SizedBox(width: 5),
        Text(
          label,
          style: DsType.small(color: Colors.white70),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// PRODUCT PANEL
// ══════════════════════════════════════════════════════════════════════════════

class _ProductPanel extends StatelessWidget {
  final String selectedPurity;
  final SaleProvider saleProvider;
  final InventoryProvider inventoryProvider;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final int? selectedProductIndex;
  final bool isProductSelectionMode;
  final ValueChanged<String?> onPurityChanged;
  final VoidCallback onScanBarcode;
  final Function(JewelleryItemModel) onItemTap;

  const _ProductPanel({
    required this.selectedPurity,
    required this.saleProvider,
    required this.inventoryProvider,
    required this.searchController,
    required this.searchFocusNode,
    required this.selectedProductIndex,
    required this.isProductSelectionMode,
    required this.onPurityChanged,
    required this.onScanBarcode,
    required this.onItemTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        /// ── TOOLBAR ROW ──────────────────────────────────────────
        Row(
          children: [
            /// SEARCH
            Expanded(
              child: SizedBox(
                height: 44,
                child: TextField(
                  controller: searchController,
                  focusNode: searchFocusNode,
                  decoration: InputDecoration(
                    hintText: "Search item, tag or barcode…",
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: inventoryProvider.setSearchQuery,
                ),
              ),
            ),
            const SizedBox(width: 12),

            /// PURITY DROPDOWN
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: selectedPurity,
                  icon: const Icon(
                    Icons.keyboard_arrow_down,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  items: [
                    for (final code in GoldCalc.purityCodes)
                      DropdownMenuItem(
                        value: code,
                        child: Text('${GoldCalc.purityLabel(code)} Gold'),
                      ),
                  ],
                  onChanged: onPurityChanged,
                ),
              ),
            ),
            const SizedBox(width: 10),

            /// SCAN BUTTON
            SizedBox(
              height: 44,
              child: ElevatedButton.icon(
                onPressed: onScanBarcode,
                icon: const Icon(
                  Icons.qr_code_scanner,
                  size: 17,
                  color: Colors.white,
                ),
                label: const Text(
                  "Scan",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                  overlayColor: Colors.white10,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        /// ── ACTIVE RATE BADGE ─────────────────────────────────────
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: DsColors.gold50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.primary.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.monetization_on_outlined,
                size: 14,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'Active rate: ${GoldCalc.purityLabel(selectedPurity)} '
                '@ Rs ${saleProvider.goldRate.toStringAsFixed(0)}/g',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDark,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        /// ── GRID ─────────────────────────────────────────────────
        Expanded(
          child: inventoryProvider.filteredItems.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 48,
                        color: AppColors.border,
                      ),
                      SizedBox(height: 12),
                      Text(
                        "No items found",
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    // Card content is fixed-height (image 120 + info ~94), so
                    // pin the cell height instead of deriving it from width —
                    // a width-derived aspect ratio left it ~27px short and
                    // overflowed at narrower windows.
                    mainAxisExtent: 226,
                  ),
                  itemCount: inventoryProvider.filteredItems.length,
                  itemBuilder: (context, index) {
                    final item = inventoryProvider.filteredItems[index];
                    if (!inventoryProvider.itemImages.containsKey(item.id)) {
                      inventoryProvider.loadItemImages(item.id!);
                    }
                    final images = inventoryProvider.itemImages[item.id] ?? [];
                    final imagePath = images.isNotEmpty
                        ? images.first.imagePath
                        : null;
                    final isSelected =
                        isProductSelectionMode && selectedProductIndex == index;
                    return _ItemCard(
                      item: item,
                      imagePath: imagePath,
                      isSelected: isSelected,
                      onTap: () => onItemTap(item),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// ITEM CARD
// ══════════════════════════════════════════════════════════════════════════════

class _ItemCard extends StatefulWidget {
  final JewelleryItemModel item;
  final String? imagePath;
  final bool isSelected;
  final VoidCallback onTap;

  const _ItemCard({
    required this.item,
    required this.imagePath,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<_ItemCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: DsColors.surface0,
          borderRadius: DsRadius.lgR,
          border: Border.all(
            color: widget.isSelected
                ? DsColors.gold500
                : _hovered
                    ? DsColors.gold500.withValues(alpha: .5)
                    : DsColors.border,
            width: widget.isSelected ? 2 : 1,
          ),
          boxShadow: widget.isSelected
              ? [
                  BoxShadow(
                    color: DsColors.gold500.withValues(alpha: .22),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : _hovered
                  ? [
                      BoxShadow(
                        color: DsColors.gold500.withValues(alpha: .1),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : const [
                      BoxShadow(
                        color: Color(0x0D000000),
                        blurRadius: 6,
                        offset: Offset(0, 1),
                      ),
                    ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// IMAGE
            SizedBox(
              height: 120,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(13),
                ),
                child: widget.imagePath != null
                    ? ItemImageView(
                        imagePath: widget.imagePath,
                        width: double.infinity,
                        placeholder: Container(
                          color: DsColors.surface1,
                          child: Center(
                            child: Icon(
                              Icons.diamond_outlined,
                              size: 36,
                              color: DsColors.gold500.withValues(alpha: .55),
                            ),
                          ),
                        ),
                      )
                    : Container(
                        color: DsColors.surface1,
                        child: Center(
                          child: Icon(
                            Icons.diamond_outlined,
                            size: 36,
                            color: DsColors.gold500.withValues(alpha: .55),
                          ),
                        ),
                      ),
              ),
            ),

            /// INFO
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.item.name ?? "Item",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DsType.bodyStrong().copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(
                        Icons.sell_outlined,
                        size: 11,
                        color: DsColors.textSecondary,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          widget.item.tagNumber ?? "—",
                          overflow: TextOverflow.ellipsis,
                          style: DsType.small(color: DsColors.textSecondary)
                              .copyWith(fontSize: 11),
                        ),
                      ),
                      Text(
                        "${widget.item.netWeight.toStringAsFixed(2)}g",
                        style: DsType.smallStrong(color: DsColors.gold700)
                            .copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 32,
                    child: ElevatedButton(
                      onPressed: widget.onTap,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _hovered
                            ? DsColors.gold700
                            : DsColors.gold500,
                        foregroundColor: DsColors.ink900,
                        elevation: 0,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        "Add to Cart",
                        style: TextStyle(
                          color: DsColors.ink900,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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
}

// ══════════════════════════════════════════════════════════════════════════════
// CART PANEL
// ══════════════════════════════════════════════════════════════════════════════

class _CartPanel extends StatelessWidget {
  final SaleProvider saleProvider;
  final InventoryProvider inventoryProvider;
  final CustomerProvider customerProvider;
  final CustomerModel? selectedCustomer;
  final TextEditingController discountController;
  final FocusNode discountFocusNode;
  final TextEditingController paymentController;
  final FocusNode paymentFocusNode;
  final FocusNode customerDropdownFocusNode;
  final GlobalKey<PopupMenuButtonState<CustomerModel>>
  customerPopupKey; // Receive Key here
  final bool isCustomerDropdownOpen;
  final VoidCallback? onCustomerDropdownOpened;
  final String paymentMethod;
  final double total;
  final double discount;
  final double finalAmount;
  final ValueChanged<CustomerModel?> onCustomerChanged;
  final VoidCallback onAddCustomer;
  final ValueChanged<Object?> onPaymentMethodChanged;
  final ValueChanged<String> onDiscountChanged;
  final VoidCallback onPayFull;
  final Function(int, double) onEditCartItem;
  final VoidCallback onCompleteSale;

  const _CartPanel({
    required this.saleProvider,
    required this.inventoryProvider,
    required this.customerProvider,
    required this.selectedCustomer,
    required this.discountController,
    required this.discountFocusNode,
    required this.paymentController,
    required this.paymentFocusNode,
    required this.customerDropdownFocusNode,
    required this.customerPopupKey, // Added this required param
    required this.isCustomerDropdownOpen,
    this.onCustomerDropdownOpened,
    required this.paymentMethod,
    required this.total,
    required this.discount,
    required this.finalAmount,
    required this.onCustomerChanged,
    required this.onAddCustomer,
    required this.onPaymentMethodChanged,
    required this.onDiscountChanged,
    required this.onPayFull,
    required this.onEditCartItem,
    required this.onCompleteSale,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DsColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 24,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          /// ── CART HEADER ──────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: const BoxDecoration(
              color: DsColors.ink900,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [DsColors.gold300, DsColors.gold700],
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.shopping_cart_outlined,
                    color: DsColors.ink900,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  "Current Sale",
                  style: DsType.h3(color: Colors.white).copyWith(fontSize: 15),
                ),
                const Spacer(),
                if (saleProvider.cartItems.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: DsColors.gold500.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: DsColors.gold500.withValues(alpha: .35),
                      ),
                    ),
                    child: Text(
                      "${saleProvider.cartItems.length} item${saleProvider.cartItems.length == 1 ? '' : 's'}",
                      style: DsType.label(color: DsColors.gold300)
                          .copyWith(letterSpacing: 1.1),
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// ── CUSTOMER ROW ─────────────────────────────────
                  _sectionLabel("Customer"),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Focus(
                          focusNode: customerDropdownFocusNode,
                          child: PopupMenuButton<CustomerModel>(
                            key: customerPopupKey, // Attached Key here
                            initialValue: selectedCustomer,
                            onSelected: (customer) {
                              onCustomerChanged(customer);
                            },
                            enabled: customerProvider.customers.isNotEmpty,
                            child: Container(
                              height: 48,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                color: DsColors.surface0,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.person_outline_rounded,
                                    size: 16,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      selectedCustomer?.name ??
                                          "Select customer",
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: selectedCustomer != null
                                            ? AppColors.textPrimary
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.keyboard_arrow_down,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                            itemBuilder: (context) => customerProvider.customers
                                .map(
                                  (c) => PopupMenuItem<CustomerModel>(
                                    value: c,
                                    child: Text(
                                      c.name,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _iconActionButton(
                        icon: Icons.person_add_alt_1_outlined,
                        onTap: onAddCustomer,
                        tooltip: "Add Customer",
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  /// ── CART ITEMS ───────────────────────────────────
                  _sectionLabel("Items"),
                  const SizedBox(height: 8),

                  saleProvider.cartItems.isEmpty
                      ? Container(
                          padding: const EdgeInsets.symmetric(vertical: 22),
                          decoration: BoxDecoration(
                            color: DsColors.surface1,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: DsColors.border),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: DsColors.gold500
                                        .withValues(alpha: .12),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.shopping_cart_outlined,
                                    color: DsColors.gold700,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  "Cart is empty",
                                  style: DsType.bodyStrong()
                                      .copyWith(fontSize: 13),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "Pick a product or scan a barcode",
                                  style:
                                      DsType.small(color: DsColors.textSecondary)
                                          .copyWith(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: saleProvider.cartItems.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final cartItem = saleProvider.cartItems[index];
                            final item = inventoryProvider.items.firstWhere(
                              (i) => i.id == cartItem.itemId,
                              orElse: () => JewelleryItemModel(name: "Item"),
                            );
                            return _CartItemTile(
                              item: item,
                              cartItem: cartItem,
                              goldRate: saleProvider.goldRate,
                              onEdit: () =>
                                  onEditCartItem(index, cartItem.weight ?? 0),
                              onDelete: () =>
                                  saleProvider.removeItemFromCart(index),
                            );
                          },
                        ),

                  const SizedBox(height: 16),

                  /// ── TOTALS ───────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: DsColors.surface1,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        _summaryRow(
                          "Subtotal",
                          "Rs ${total.toStringAsFixed(0)}",
                        ),
                        const SizedBox(height: 10),

                        /// DISCOUNT INPUT
                        Row(
                          children: [
                            const Text(
                              "Discount",
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SizedBox(
                                height: 44,
                                child: TextField(
                                  controller: discountController,
                                  focusNode: discountFocusNode,
                                  textAlign: TextAlign.right,
                                  onChanged: onDiscountChanged,
                                  keyboardType: TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d*\.?\d*$'),
                                    ),
                                  ],
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: "0",
                                    prefixText: "Rs ",
                                    prefixStyle: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 12,
                                    ),
                                    filled: true,
                                    fillColor: DsColors.surface0,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: const BorderSide(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: const BorderSide(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: const BorderSide(
                                        color: AppColors.primary,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1, color: AppColors.border),
                        ),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Total Payable",
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              "Rs ${finalAmount.toStringAsFixed(0)}",
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  /// ── PAYMENT ──────────────────────────────────────
                  _sectionLabel("Payment"),
                  const SizedBox(height: 8),

                  _styledDropdown<String>(
                    hint: "Payment method",
                    value: paymentMethod,
                    items: const [
                      DropdownMenuItem(
                        value: "cash",
                        child: Row(
                          children: [
                            Icon(
                              Icons.payments_outlined,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                            SizedBox(width: 8),
                            Text("Cash", style: TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: "card",
                        child: Row(
                          children: [
                            Icon(
                              Icons.credit_card_outlined,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                            SizedBox(width: 8),
                            Text("Card", style: TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: "bank",
                        child: Row(
                          children: [
                            Icon(
                              Icons.account_balance_outlined,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              "Bank Transfer",
                              style: TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                    onChanged: onPaymentMethodChanged,
                  ),

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: paymentController,
                          focusNode: paymentFocusNode,
                          keyboardType: TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*$'),
                            ),
                          ],
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            labelText: "Amount received",
                            labelStyle: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                            floatingLabelBehavior:
                                FloatingLabelBehavior.always,
                            hintText: "0",
                            prefixText: "Rs ",
                            prefixStyle: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                            isDense: false,
                            filled: true,
                            fillColor: DsColors.surface0,
                            contentPadding: const EdgeInsets.fromLTRB(
                                14, 14, 14, 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: AppColors.primary,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 56,
                        child: OutlinedButton(
                          onPressed: onPayFull,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: AppColors.primary,
                              width: 1.3,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          child: const Text(
                            "Full",
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),

          /// ── COMPLETE SALE BUTTON ─────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: onCompleteSale,
                icon: const Icon(
                  Icons.check_circle_outline,
                  color: Colors.white,
                  size: 20,
                ),
                label: const Text(
                  "Complete Sale",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _styledDropdown<T>({
    required String hint,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isExpanded: true,
          hint: Text(
            hint,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          value: value,
          icon: const Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: AppColors.textSecondary,
          ),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _iconActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
            color: DsColors.surface1,
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// CART ITEM TILE
// ══════════════════════════════════════════════════════════════════════════════

class _CartItemTile extends StatelessWidget {
  final JewelleryItemModel item;
  final SaleItemModel cartItem;
  final dynamic goldRate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CartItemTile({
    required this.item,
    required this.cartItem,
    required this.goldRate,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              /// QTY BADGE
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: Text(
                    "${cartItem.quantity ?? 1}",
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 10),

              /// DETAILS
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name ?? "",
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        _miniChip(
                          'Net ${GoldCalc.trimWeight(cartItem.effectiveNetWeight)}g',
                        ),
                        if ((cartItem.wastageGrams ?? 0) > 0)
                          _miniChip(
                            'Polish ${GoldCalc.trimWeight(cartItem.wastageGrams ?? 0)}g',
                          ),
                        _miniChip(
                          'Total ${GoldCalc.trimWeight(cartItem.effectiveTotalWeight)}g',
                        ),
                        _miniChip(
                          'Mkng ${(cartItem.makingCharge ?? 0).toStringAsFixed(0)}',
                        ),
                        if ((cartItem.stonePrice ?? 0) > 0)
                          _miniChip(
                            'Stn ${(cartItem.stonePrice ?? 0).toStringAsFixed(0)}',
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              /// PRICE
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "Rs ${cartItem.price?.toStringAsFixed(0) ?? '0'}",
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  InkWell(
                    onTap: onDelete,
                    borderRadius: BorderRadius.circular(4),
                    child: const Icon(
                      Icons.delete_outline,
                      size: 16,
                      color: AppColors.error,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// SHORTCUT HINT BAR
//
// Pinned at the bottom of the New Sale screen. Surfaces the four most
// useful shortcuts at a glance so first-time cashiers discover them
// without opening F12. Tapping the "View all" chip opens the full
// keyboard shortcuts dialog.
// ══════════════════════════════════════════════════════════════════════════════

class _ShortcutHintBar extends StatelessWidget {
  const _ShortcutHintBar({required this.onShowAll});
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: const BoxDecoration(
        color: DsColors.ink900,
        border: Border(
          top: BorderSide(color: Color(0xFF1F1F1F)),
        ),
      ),
      child: Row(
        children: [
          const _HintKey(keys: 'F1', label: 'Search'),
          const SizedBox(width: 14),
          const _HintKey(keys: 'F2', label: 'Scan'),
          const SizedBox(width: 14),
          const _HintKey(keys: 'Ctrl+A', label: 'Select product'),
          const SizedBox(width: 14),
          const _HintKey(keys: 'Ctrl+Enter', label: 'Complete sale'),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: onShowAll,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'View all',
                    style: DsType.label(color: DsColors.gold400)
                        .copyWith(letterSpacing: 1.2),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111111),
                      border: Border.all(
                        color: DsColors.gold700.withValues(alpha: .4),
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'F12',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: DsColors.gold300,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HintKey extends StatelessWidget {
  const _HintKey({required this.keys, required this.label});
  final String keys;
  final String label;

  @override
  Widget build(BuildContext context) {
    final parts = keys.split('+');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                '+',
                style: TextStyle(color: Color(0xFF555555), fontSize: 10),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF111111),
              border: Border.all(
                color: DsColors.gold700.withValues(alpha: .4),
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              parts[i],
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: DsColors.gold300,
              ),
            ),
          ),
        ],
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFFB0B0B0),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// ADD TO CART / EDIT LINE DIALOGS
//
// Both show the same live breakdown the receipt prints — net weight,
// polish/wastage, chargeable total weight, metal value, making charge and
// line total — so the operator can see how the number was reached before
// committing it, and correct a wastage figure on the spot.
// ══════════════════════════════════════════════════════════════════════════════

class _AddToCartDialog extends StatefulWidget {
  const _AddToCartDialog({required this.item, required this.purity});

  final JewelleryItemModel item;
  final String purity;

  @override
  State<_AddToCartDialog> createState() => _AddToCartDialogState();
}

class _AddToCartDialogState extends State<_AddToCartDialog> {
  late final TextEditingController _net = TextEditingController(
    text: GoldCalc.trimWeight(widget.item.netWeight),
  );
  late final TextEditingController _wastage = TextEditingController(
    text: GoldCalc.trimWeight(widget.item.wastageGrams),
  );

  @override
  void dispose() {
    _net.dispose();
    _wastage.dispose();
    super.dispose();
  }

  void _add() {
    final sp = context.read<SaleProvider>();
    sp.addItemToCart(
      item: widget.item,
      netWeight: double.tryParse(_net.text) ?? widget.item.netWeight,
      wastageGrams: double.tryParse(_wastage.text) ?? widget.item.wastageGrams,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final sp = context.watch<SaleProvider>();
    final priced = sp.priceLine(
      netWeight: double.tryParse(_net.text) ?? 0,
      wastageGrams: double.tryParse(_wastage.text) ?? 0,
      makingChargeType: widget.item.makingChargeType,
      makingCharge: widget.item.makingCharge,
      stonePrice: widget.item.stonePrice,
    );

    return _PosLineDialog(
      title: 'Add — ${widget.item.name ?? ''}',
      icon: Icons.add_shopping_cart_rounded,
      netController: _net,
      wastageController: _wastage,
      onChanged: () => setState(() {}),
      priced: priced,
      purity: widget.item.purity ?? widget.purity,
      makingChargeType: widget.item.makingChargeType,
      unitMakingCharge: widget.item.makingCharge,
      primaryLabel: 'Add to Cart',
      onPrimary: _add,
    );
  }
}

class _EditCartLineDialog extends StatefulWidget {
  const _EditCartLineDialog({required this.index, required this.line});

  final int index;
  final SaleItemModel line;

  @override
  State<_EditCartLineDialog> createState() => _EditCartLineDialogState();
}

class _EditCartLineDialogState extends State<_EditCartLineDialog> {
  late final TextEditingController _net = TextEditingController(
    text: GoldCalc.trimWeight(widget.line.effectiveNetWeight),
  );
  late final TextEditingController _wastage = TextEditingController(
    text: GoldCalc.trimWeight(widget.line.wastageGrams ?? 0),
  );

  @override
  void dispose() {
    _net.dispose();
    _wastage.dispose();
    super.dispose();
  }

  void _update() {
    context.read<SaleProvider>().updateCartItem(
          widget.index,
          double.tryParse(_net.text) ?? widget.line.effectiveNetWeight,
          wastageGrams: double.tryParse(_wastage.text) ?? 0,
        );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final sp = context.watch<SaleProvider>();
    final priced = sp.priceLine(
      netWeight: double.tryParse(_net.text) ?? 0,
      wastageGrams: double.tryParse(_wastage.text) ?? 0,
      makingChargeType: widget.line.makingChargeType,
      makingCharge: widget.line.unitMakingCharge,
      stonePrice: widget.line.unitStonePrice,
      quantity: widget.line.quantity ?? 1,
    );

    return _PosLineDialog(
      title: 'Edit line',
      icon: Icons.edit_rounded,
      netController: _net,
      wastageController: _wastage,
      onChanged: () => setState(() {}),
      priced: priced,
      purity: widget.line.purity ?? sp.purity,
      makingChargeType: widget.line.makingChargeType,
      unitMakingCharge: widget.line.unitMakingCharge,
      primaryLabel: 'Update',
      onPrimary: _update,
    );
  }
}

/// Shared chrome + breakdown table for the two dialogs above.
class _PosLineDialog extends StatelessWidget {
  const _PosLineDialog({
    required this.title,
    required this.icon,
    required this.netController,
    required this.wastageController,
    required this.onChanged,
    required this.priced,
    required this.purity,
    required this.makingChargeType,
    required this.unitMakingCharge,
    required this.primaryLabel,
    required this.onPrimary,
  });

  final String title;
  final IconData icon;
  final TextEditingController netController;
  final TextEditingController wastageController;
  final VoidCallback onChanged;
  final PricedLine priced;
  final String purity;
  final String? makingChargeType;
  final double unitMakingCharge;
  final String primaryLabel;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final makingLabel = makingChargeType == 'fixed'
        ? 'Making (fixed Rs ${unitMakingCharge.toStringAsFixed(0)})'
        : 'Making (Rs ${unitMakingCharge.toStringAsFixed(0)}/g)';

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: DsSpacing.lg,
                  vertical: DsSpacing.md,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Row(
                  children: [
                    Icon(icon, color: Colors.white, size: 17),
                    const SizedBox(width: DsSpacing.sm),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        GoldCalc.purityLabel(purity),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(DsSpacing.lg),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _numField(
                            controller: netController,
                            label: 'Net weight (g)',
                            autofocus: true,
                            onSubmit: onPrimary,
                          ),
                        ),
                        const SizedBox(width: DsSpacing.sm),
                        Expanded(
                          child: _numField(
                            controller: wastageController,
                            label: 'Polish / wastage (g)',
                            onSubmit: onPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: DsSpacing.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DsSpacing.md,
                        vertical: DsSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: DsColors.surface1,
                        borderRadius: DsRadius.mdR,
                        border: Border.all(color: DsColors.border),
                      ),
                      child: Column(
                        children: [
                          _row('Total weight',
                              '${GoldCalc.trimWeight(priced.totalWeight)} g'),
                          _row(
                            'Gold @ Rs ${priced.ratePerGram.toStringAsFixed(0)}/g',
                            'Rs ${priced.goldValue.toStringAsFixed(0)}',
                          ),
                          _row(makingLabel,
                              'Rs ${priced.makingCharge.toStringAsFixed(0)}'),
                          if (priced.stonePrice > 0)
                            _row('Stone',
                                'Rs ${priced.stonePrice.toStringAsFixed(0)}'),
                          const Divider(height: DsSpacing.lg),
                          _row(
                            'Item total',
                            'Rs ${priced.lineTotal.toStringAsFixed(0)}',
                            strong: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: DsSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: DsSpacing.sm),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: onPrimary,
                            child: Text(
                              primaryLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numField({
    required TextEditingController controller,
    required String label,
    required VoidCallback onSubmit,
    bool autofocus = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      autofocus: autofocus,
      onChanged: (_) => onChanged(),
      onSubmitted: (_) => onSubmit(),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')),
      ],
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12,
        ),
        isDense: true,
        filled: true,
        fillColor: DsColors.surface1,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool strong = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: strong
                  ? DsType.bodyStrong()
                  : DsType.small(color: DsColors.textSecondary),
            ),
          ),
          Text(
            value,
            style: strong
                ? DsType.bodyStrong(color: DsColors.gold700)
                : DsType.mono(size: 12),
          ),
        ],
      ),
    );
  }
}
