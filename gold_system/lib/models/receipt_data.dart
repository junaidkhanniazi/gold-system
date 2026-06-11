class ReceiptLineItem {
  final String name;
  final String detail; // e.g. "20g × 1"
  final double price;

  const ReceiptLineItem({
    required this.name,
    required this.detail,
    required this.price,
  });
}

/// Payload for the receipt PDF renderer. Everything except items + totals is
/// optional, so the same struct is reused by every transaction type (sale,
/// repair, exchange, old gold, custom order) — they each pass what's
/// meaningful and leave the rest null.
class ReceiptData {
  final String? shopName;
  final String? shopPhone;
  final String? shopAddress;
  final String? currency;
  final String? invoiceNumber;
  final String? date;
  final String? customerName;
  final String? customerPhone;
  final String receiptTitle;
  final List<ReceiptLineItem> items;
  final double subTotal;
  final double discount;
  final double grandTotal;
  final double paidAmount;
  final double remaining;
  final String? paymentStatus;
  final String? notes;

  // ── Receipt-settings-driven (Shop Settings → Receipt tab) ──────────
  /// One-line note under the shop name.
  final String? headerNote;

  /// Closing message above the terms (e.g. "Thank you for your visit!").
  final String? footerMessage;

  /// Multi-line terms/policy printed at the bottom.
  final String? terms;

  /// Pre-tax line is shown when both `taxRate` and `taxLabel` are set.
  final double? taxRate;
  final String? taxLabel;

  /// Tax amount computed from `(subTotal − discount) * taxRate / 100`. The
  /// caller computes this so the screen and the PDF agree.
  final double taxAmount;

  /// Show the gold "A" wordmark (or uploaded logo) above the shop name.
  final bool showShopLogo;

  /// Absolute path to an uploaded shop logo image. When set and
  /// [showShopLogo] is true, the receipt renders this image instead of
  /// the "A" wordmark fallback.
  final String? shopLogoPath;

  const ReceiptData({
    this.shopName,
    this.shopPhone,
    this.shopAddress,
    this.currency,
    this.invoiceNumber,
    this.date,
    this.customerName,
    this.customerPhone,
    this.receiptTitle = 'INVOICE',
    required this.items,
    required this.subTotal,
    this.discount = 0,
    required this.grandTotal,
    required this.paidAmount,
    required this.remaining,
    this.paymentStatus,
    this.notes,
    this.headerNote,
    this.footerMessage,
    this.terms,
    this.taxRate,
    this.taxLabel,
    this.taxAmount = 0,
    this.showShopLogo = true,
    this.shopLogoPath,
  });
}
