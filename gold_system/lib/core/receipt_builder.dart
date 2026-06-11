import '../models/customer_model.dart';
import '../models/jewellery_item_model.dart';
import '../models/payment_model.dart';
import '../models/receipt_data.dart';
import '../models/sale_item_model.dart';
import '../models/sale_model.dart';
import '../models/setting_model.dart';

/// Single place to assemble a [ReceiptData] payload from the various
/// pieces a sale produces. The receipt PDF service, the post-sale dialog
/// and the Sales History "view" dialog all funnel through this so the
/// header / footer / tax fields from `Settings → Receipt` are applied
/// consistently everywhere.
class ReceiptBuilder {
  ReceiptBuilder._();

  static ReceiptData fromSale({
    required SaleModel sale,
    required List<SaleItemModel> saleItems,
    required List<PaymentModel> payments,
    required List<JewelleryItemModel> inventory,
    required CustomerModel? customer,
    required SettingsModel? settings,
  }) {
    final cur = settings?.currency ?? 'Rs';

    final items = saleItems.map((line) {
      final inv = inventory.firstWhere(
        (i) => i.id == line.itemId,
        orElse: () => JewelleryItemModel(name: 'Item ${line.itemId}'),
      );
      final qty = line.quantity ?? 1;
      final weight = (line.weight ?? 0).toStringAsFixed(1);
      return ReceiptLineItem(
        name: inv.name ?? 'Item',
        detail: '${weight}g × $qty',
        price: line.price ?? 0,
      );
    }).toList();

    final paid = payments.fold<double>(0, (acc, p) => acc + (p.amount ?? 0));
    final total = sale.finalAmount ?? 0;
    final remaining = total - paid;
    final taxBase =
        (sale.totalAmount ?? 0) - (sale.discount ?? 0);
    final taxAmount = settings?.taxRate != null
        ? (taxBase * (settings!.taxRate! / 100))
        : 0.0;

    return ReceiptData(
      shopName: settings?.shopName,
      shopPhone: settings?.shopPhone,
      shopAddress: settings?.shopAddress,
      currency: cur,
      invoiceNumber: sale.invoiceNumber,
      date: _formatDate(sale.createdOn),
      customerName: customer?.name ?? 'Walk-in customer',
      customerPhone: customer?.phone,
      receiptTitle: 'INVOICE',
      paymentStatus: sale.paymentStatus,
      items: items,
      subTotal: sale.totalAmount ?? 0,
      discount: sale.discount ?? 0,
      grandTotal: total,
      paidAmount: paid,
      remaining: remaining,
      headerNote: settings?.receiptHeader,
      footerMessage: settings?.receiptFooter,
      terms: settings?.receiptTerms,
      taxRate: settings?.taxRate,
      taxLabel: settings?.taxLabel,
      taxAmount: taxAmount,
      showShopLogo: settings?.showShopLogo ?? true,
      shopLogoPath: settings?.shopLogoPath,
    );
  }

  static String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    try {
      final dt = DateTime.parse(raw);
      final m = _months[dt.month - 1];
      return '${dt.day.toString().padLeft(2, '0')} $m ${dt.year}'
          ' · ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return raw.split('T').first;
    }
  }

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
}
