/// One printed line on a receipt.
///
/// Sales carry a full metal breakdown (net / polish / total weight, the
/// rate applied, making charge). Other transaction types — repair,
/// exchange, custom order — only fill [name], [detail] and [price], and
/// the renderers collapse to the simple two-column layout for them.
class ReceiptLineItem {
  const ReceiptLineItem({
    required this.name,
    required this.detail,
    required this.price,
    this.purity,
    this.netWeight,
    this.wastageGrams,
    this.totalWeight,
    this.ratePerGram,
    this.goldValue,
    this.makingCharge,
    this.stonePrice,
    this.quantity = 1,
  });

  final String name;

  /// Short free-text descriptor, e.g. `12.5g × 1`. Used as the fallback
  /// when there is no metal breakdown.
  final String detail;

  /// Line total — what the customer pays for this row.
  final double price;

  // ── Metal breakdown (sales only; null elsewhere) ─────────────────

  /// Karat the line was priced at, e.g. `22k`.
  final String? purity;

  /// Metal weight excluding stones and polish/wastage.
  final double? netWeight;

  /// Polish / wastage in grams.
  final double? wastageGrams;

  /// `netWeight + wastageGrams` — the weight gold was priced on.
  final double? totalWeight;

  /// Rate applied to this line, per gram.
  final double? ratePerGram;

  /// `totalWeight × ratePerGram`.
  final double? goldValue;

  /// Making charge in currency for the whole line.
  final double? makingCharge;

  /// Stone price in currency for the whole line.
  final double? stonePrice;

  final int quantity;

  /// True when this line has enough detail to print the full weight
  /// breakdown rather than the plain name/detail/amount row.
  bool get hasMetalBreakdown => totalWeight != null && totalWeight! > 0;
}

/// Payload for the receipt renderers. Everything except items + totals is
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

  // ── Rate footer ───────────────────────────────────────────────────

  /// 24K rate per gram on the day of the transaction. Printed so the
  /// customer can verify the metal valuation.
  final double? goldRate24k;

  /// The rate per gram actually applied to the items.
  final double? goldRateUsed;

  /// Purity the [goldRateUsed] belongs to, e.g. `22k`.
  final String? goldRatePurity;

  /// True when at least one rate is known, so the renderers can skip the
  /// whole rate strip rather than printing "Rs 0".
  bool get hasRateInfo =>
      (goldRate24k ?? 0) > 0 || (goldRateUsed ?? 0) > 0;

  /// True when any line carries a metal breakdown, which switches the
  /// items table to the detailed column layout.
  bool get hasMetalBreakdown => items.any((i) => i.hasMetalBreakdown);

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
    this.goldRate24k,
    this.goldRateUsed,
    this.goldRatePurity,
  });
}
