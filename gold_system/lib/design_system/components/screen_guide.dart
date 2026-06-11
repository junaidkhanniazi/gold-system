import 'package:flutter/material.dart';

import '../tokens/tokens.dart';
import 'app_button.dart';
import 'app_card.dart';

/// Per-screen contextual help. Renders as a small gold info chip that
/// the operator can click to open a popup explaining what the screen is
/// for and how to use it. Content comes bilingually — English and Urdu.
///
/// Typical usage:
///
/// ```dart
/// PageHeader(
///   title: 'Inventory',
///   actions: [const ScreenGuide.inventory(), ...],
/// )
/// ```
///
/// The named constructors below carry pre-written guide copy for each
/// screen. Adding a new screen guide = add a new named constructor.
class ScreenGuide extends StatelessWidget {
  const ScreenGuide({
    super.key,
    required this.title,
    required this.titleUrdu,
    required this.bullets,
    required this.bulletsUrdu,
    this.icon = Icons.help_outline_rounded,
  });

  /// Heading shown in the popup (English).
  final String title;

  /// Heading shown in the popup (Urdu).
  final String titleUrdu;

  /// "How to use" bullet list — each entry rendered as a row.
  final List<String> bullets;

  /// Urdu translation of [bullets]. Length should match.
  final List<String> bulletsUrdu;

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'How to use this screen',
      child: _GuideChip(
        icon: icon,
        onTap: () => showDialog<void>(
          context: context,
          barrierColor: DsColors.scrim,
          builder: (_) => _GuideDialog(
            title: title,
            titleUrdu: titleUrdu,
            bullets: bullets,
            bulletsUrdu: bulletsUrdu,
          ),
        ),
      ),
    );
  }
}

class _GuideChip extends StatefulWidget {
  const _GuideChip({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_GuideChip> createState() => _GuideChipState();
}

class _GuideChipState extends State<_GuideChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 32,
          width: 32,
          decoration: BoxDecoration(
            color: _hover ? DsColors.gold50 : Colors.transparent,
            border: Border.all(
              color: _hover ? DsColors.gold300 : DsColors.border,
              width: 1,
            ),
            borderRadius: DsRadius.mdR,
          ),
          alignment: Alignment.center,
          child: Icon(
            widget.icon,
            size: 16,
            color: _hover ? DsColors.gold700 : DsColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _GuideDialog extends StatelessWidget {
  const _GuideDialog({
    required this.title,
    required this.titleUrdu,
    required this.bullets,
    required this.bulletsUrdu,
  });

  final String title;
  final String titleUrdu;
  final List<String> bullets;
  final List<String> bulletsUrdu;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: DsColors.surface0,
      shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(
                DsSpacing.xxl,
                DsSpacing.xl,
                DsSpacing.lg,
                DsSpacing.lg,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [DsColors.gold50, DsColors.surface0],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: DsColors.gold100,
                      borderRadius: DsRadius.mdR,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 20,
                      color: DsColors.gold700,
                    ),
                  ),
                  const SizedBox(width: DsSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, style: DsType.h2()),
                        const SizedBox(height: 2),
                        Text(
                          'How to use this screen',
                          style:
                              DsType.small(color: DsColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: DsColors.divider),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(DsSpacing.xxl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Section(
                      label: 'ENGLISH',
                      heading: title,
                      bullets: bullets,
                      direction: TextDirection.ltr,
                    ),
                    const SizedBox(height: DsSpacing.xxl),
                    _Section(
                      label: 'اردو',
                      heading: titleUrdu,
                      bullets: bulletsUrdu,
                      direction: TextDirection.rtl,
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DsSpacing.xxl,
                vertical: DsSpacing.lg,
              ),
              decoration: const BoxDecoration(
                color: DsColors.surface1,
                border:
                    Border(top: BorderSide(color: DsColors.border, width: 1)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: DsColors.textSecondary,
                  ),
                  const SizedBox(width: DsSpacing.sm),
                  Expanded(
                    child: Text(
                      'Tip: Press Ctrl+K anywhere in the app to jump between screens.',
                      style:
                          DsType.small(color: DsColors.textSecondary),
                    ),
                  ),
                  AppButton.primary(
                    label: 'Got it',
                    icon: Icons.check_rounded,
                    onPressed: () => Navigator.of(context).maybePop(),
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

class _Section extends StatelessWidget {
  const _Section({
    required this.label,
    required this.heading,
    required this.bullets,
    required this.direction,
  });

  final String label;
  final String heading;
  final List<String> bullets;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) {
    final isUrdu = direction == TextDirection.rtl;
    final bulletColor = DsColors.gold500;
    return AppCard(
      variant: AppCardVariant.muted,
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Directionality(
        textDirection: direction,
        child: Column(
          crossAxisAlignment: isUrdu
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: DsType.label(color: DsColors.gold700),
            ),
            const SizedBox(height: DsSpacing.sm),
            Text(
              heading,
              textAlign: isUrdu ? TextAlign.right : TextAlign.left,
              style: isUrdu
                  ? DsType.urdu(size: 18, weight: FontWeight.w600)
                  : DsType.h3(),
            ),
            const SizedBox(height: DsSpacing.md),
            for (final b in bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: DsSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: bulletColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    SizedBox(width: isUrdu ? 10 : DsSpacing.sm),
                    Expanded(
                      child: Text(
                        b,
                        textAlign:
                            isUrdu ? TextAlign.right : TextAlign.left,
                        style: isUrdu
                            ? DsType.urdu(size: 15)
                            : DsType.body(color: DsColors.ink700),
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

// ════════════════════════════════════════════════════════════════════════
// PRE-BUILT SCREEN GUIDES
// ════════════════════════════════════════════════════════════════════════

/// Curated, bilingual help content for every major screen in the app.
/// Each entry is a static getter so screens can reference them inline:
///
/// ```dart
/// PageHeader(actions: [ScreenGuides.inventory, ...])
/// ```
class ScreenGuides {
  ScreenGuides._();

  static const dashboard = ScreenGuide(
    title: 'Dashboard',
    titleUrdu: 'ڈیش بورڈ',
    bullets: [
      "This is your daily home — every metric on this screen is for today.",
      "Use 'Start a new sale' to open the point-of-sale workspace.",
      "The pending card shows repairs, custom orders and old-gold awaiting action today.",
      "Quick actions at the bottom are shortcuts for common entries — Add customer, Add inventory, Record expense, etc.",
      "Low-stock and Latest-sales tables refresh automatically — click an item to drill in.",
    ],
    bulletsUrdu: [
      "یہ آپ کا روزانہ صفحہ ہے — اس میں دکھائی گئی ہر چیز آج کے دن کی ہے۔",
      "نیا سیل شروع کرنے کے لیے 'Start a new sale' دبائیں۔",
      "Pending کارڈ میں آج کے بقایا مرمت، کسٹم آرڈر اور پرانے سونے کی خریداری دکھائی جاتی ہے۔",
      "نیچے دیے گئے Quick actions روزمرہ اندراج کے شارٹ کٹ ہیں — کسٹمر، انوینٹری، خرچہ وغیرہ۔",
      "Low stock اور Latest sales کے ٹیبل خود بخود اپ ڈیٹ ہوتے ہیں۔",
    ],
  );

  static const inventory = ScreenGuide(
    title: 'Inventory',
    titleUrdu: 'انوینٹری (سونے کی اشیاء)',
    bullets: [
      "Manage every jewelry item in your shop — name, weight, purity, barcode, price, quantity.",
      "Use search at the top, then narrow further with Category, Purity, Stock and Sync filters.",
      "Rows with a gold left bar are not yet synced to the server.",
      "Click 'Add item' (top right) to register new stock. Edit and delete via the row icons on hover.",
      "Export the current (filtered) view to CSV or PDF for stock takes.",
    ],
    bulletsUrdu: [
      "اپنی دکان کی ہر اشیاء کا ریکارڈ یہاں ہے — نام، وزن، خالصیت، بارکوڈ، قیمت، مقدار۔",
      "اوپر سرچ سے اور پھر Category، Purity، Stock اور Sync فلٹرز سے مزید چھان لیں۔",
      "بائیں جانب گولڈن لکیر والی قطاریں ابھی سرور سے سنک نہیں ہوئیں۔",
      "نئی اشیاء داخل کرنے کے لیے 'Add item' دبائیں۔ ترمیم اور حذف کے بٹن قطار پر کرسر رکھنے سے ظاہر ہوں گے۔",
      "موجودہ فلٹر شدہ فہرست کو CSV یا PDF کے طور پر ڈاؤن لوڈ کر سکتے ہیں۔",
    ],
  );

  static const salesHistory = ScreenGuide(
    title: 'Sales history',
    titleUrdu: 'فروخت کی تاریخ',
    bullets: [
      "Every sale you've recorded — newest first.",
      "Filter by date range, payment status (Paid / Partial / Unpaid) and payment method.",
      "Click the eye icon to view the receipt, the WhatsApp icon to send it to the customer, or the PDF icon to save a copy.",
      "Unsynced rows have a gold left bar. Click 'Sync' in the header to push them to the server.",
      "Use the column headers to sort by invoice number, customer, amount or date.",
    ],
    bulletsUrdu: [
      "آپ کی تمام فروخت — تازہ ترین سب سے اوپر۔",
      "تاریخ کی حد، ادائیگی کی حیثیت (مکمل / ادھوری / غیر ادا شدہ) اور طریقۂ ادائیگی سے فلٹر کریں۔",
      "آنکھ کے بٹن سے رسید دیکھیں، واٹس ایپ سے کسٹمر کو بھیجیں، یا PDF بٹن سے محفوظ کریں۔",
      "بائیں جانب گولڈن لکیر والی قطاریں ابھی سنک نہیں ہوئیں۔ 'Sync' دبا کر سرور پر بھیجیں۔",
      "کالم کے ہیڈر پر کلک سے انوائس، کسٹمر، رقم یا تاریخ کے حساب سے ترتیب دیں۔",
    ],
  );

  static const payments = ScreenGuide(
    title: 'Payments',
    titleUrdu: 'ادائیگیاں',
    bullets: [
      "Every payment recorded against a sale — including partial / installment payments.",
      "Filter by date range and payment method.",
      "The header shows your total collection for the visible period.",
      "Deleting a payment automatically recalculates that sale's remaining balance.",
    ],
    bulletsUrdu: [
      "کسی بھی فروخت کے مقابل وصول کی گئی ہر ادائیگی — بشمول جزوی / قسط کی ادائیگی۔",
      "تاریخ اور طریقۂ ادائیگی سے فلٹر کریں۔",
      "اوپر کل وصولی اس فلٹر کے مطابق دکھائی جاتی ہے۔",
      "ادائیگی حذف کرنے پر اس فروخت کا بقایا خود بخود دوبارہ شمار ہو جاتا ہے۔",
    ],
  );

  static const customers = ScreenGuide(
    title: 'Customers',
    titleUrdu: 'کسٹمرز',
    bullets: [
      "All customers you've registered — their phone, address and outstanding credit balance.",
      "Customers with a positive balance owe you money; with a negative one, you owe them.",
      "Click 'Add customer' to register a new one. Edit name/phone/address from the row's edit icon.",
      "Deleting a customer keeps their past sales — they just show as 'Walk-in' afterwards.",
    ],
    bulletsUrdu: [
      "آپ کے درج شدہ تمام کسٹمرز — فون، پتہ اور بقایا رقم۔",
      "مثبت بیلنس کا مطلب کسٹمر آپ کا قرض دار ہے؛ منفی کا مطلب آپ ان کے۔",
      "نئے کسٹمر کے لیے 'Add customer' دبائیں۔ ترمیم کے لیے قطار کے Edit بٹن سے۔",
      "کسٹمر حذف کرنے سے اس کی پچھلی فروخت محفوظ رہے گی — صرف 'Walk-in' دکھائی دے گی۔",
    ],
  );

  static const exchange = ScreenGuide(
    title: 'Gold exchange',
    titleUrdu: 'سونے کی تبدیلی',
    bullets: [
      "Record exchanges — when a customer trades old gold for a new piece.",
      "The Old-Gold side captures weight, purity, rate and computed value.",
      "The New Item side captures the price; the balance is auto-calculated.",
      "If the balance is positive the customer pays you; negative means you pay them back.",
      "Use the WhatsApp / PDF icons to share the exchange receipt with the customer.",
    ],
    bulletsUrdu: [
      "تبدیلی کا ریکارڈ — جب کسٹمر پرانا سونا دے کر نئی اشیاء لے۔",
      "Old Gold حصے میں وزن، خالصیت، ریٹ اور قیمت درج کریں۔",
      "New Item کی قیمت لکھیں؛ Balance خود بخود نکل آئے گا۔",
      "مثبت بیلنس = کسٹمر آپ کو دے گا؛ منفی = آپ کسٹمر کو دیں گے۔",
      "WhatsApp یا PDF کے بٹن سے رسید کسٹمر کو بھیج سکتے ہیں۔",
    ],
  );

  static const oldGold = ScreenGuide(
    title: 'Old gold purchase',
    titleUrdu: 'پرانا سونا خریدنا',
    bullets: [
      "Record purchases when you buy scrap or old gold from a customer.",
      "Enter the gross weight; the system deducts a percentage to give the final weight.",
      "The total payable is gross × rate, automatically computed.",
      "Issue a receipt to the customer via PDF or WhatsApp once the cash is paid.",
    ],
    bulletsUrdu: [
      "جب آپ کسی کسٹمر سے پرانا یا سکریپ سونا خریدیں تو یہاں درج کریں۔",
      "Gross weight درج کریں؛ سسٹم نقصان فیصد کاٹ کر Final weight نکالے گا۔",
      "کل قابل ادائیگی رقم وزن × ریٹ سے خود بخود نکل آتی ہے۔",
      "ادائیگی کے بعد کسٹمر کو PDF یا واٹس ایپ سے رسید بھیجیں۔",
    ],
  );

  static const repairs = ScreenGuide(
    title: 'Repairs',
    titleUrdu: 'مرمت',
    bullets: [
      "Track every jewelry repair — what item, what problem, who the customer is, expected charges.",
      "Status flows from Pending → In progress → Completed (or Cancelled).",
      "Filter by status and date range to focus on what's due today or this week.",
      "Use WhatsApp / PDF to share a repair receipt with the customer.",
    ],
    bulletsUrdu: [
      "ہر مرمت کا ریکارڈ — کون سی اشیاء، کیا مسئلہ، کس کسٹمر کی، متوقع چارجز۔",
      "حالت Pending → In progress → Completed (یا Cancelled) کے ترتیب میں چلتی ہے۔",
      "Status اور تاریخ سے فلٹر کر کے آج / اس ہفتے کے کاموں پر توجہ دیں۔",
      "WhatsApp یا PDF سے مرمت کی رسید کسٹمر کو بھیج سکتے ہیں۔",
    ],
  );

  static const customOrders = ScreenGuide(
    title: 'Custom orders',
    titleUrdu: 'کسٹم آرڈرز',
    bullets: [
      "Bespoke orders — when a customer wants a piece made specifically for them.",
      "Each order has a customer, a karigar (craftsman), an estimated weight and a delivery date.",
      "Record an advance payment so you know what's still owed.",
      "Mark the order Completed when delivered.",
    ],
    bulletsUrdu: [
      "خصوصی آرڈرز — جب کسٹمر اپنی پسند کا زیور بنوانا چاہے۔",
      "ہر آرڈر میں کسٹمر، کاریگر، متوقع وزن اور ڈلیوری کی تاریخ ہوتی ہے۔",
      "ایڈوانس رقم درج کریں تاکہ بقایا واضح رہے۔",
      "ڈلیوری کے بعد آرڈر Completed مارک کریں۔",
    ],
  );

  static const karigars = ScreenGuide(
    title: 'Karigars',
    titleUrdu: 'کاریگر',
    bullets: [
      "Your roster of craftsmen — name, phone and address.",
      "Karigars are referenced when assigning custom orders and (optionally) repairs.",
      "Removing a karigar keeps their past orders linked — just nobody to assign new work to.",
    ],
    bulletsUrdu: [
      "آپ کے کاریگروں کی فہرست — نام، فون اور پتہ۔",
      "کسٹم آرڈر اور مرمت دیتے وقت کاریگر یہاں سے منتخب کیے جاتے ہیں۔",
      "کاریگر حذف کرنے سے پچھلے آرڈر منسلک رہتے ہیں — صرف نیا کام تفویض نہیں ہو گا۔",
    ],
  );

  static const categories = ScreenGuide(
    title: 'Categories',
    titleUrdu: 'کیٹیگریز',
    bullets: [
      "Group your inventory — Rings, Necklaces, Bracelets, etc.",
      "Every item must belong to a category; use these to filter Inventory and Reports.",
      "Keep names short — they show on receipts and stock takes.",
    ],
    bulletsUrdu: [
      "اپنی انوینٹری کو گروپ کریں — انگوٹھیاں، ہار، چوڑیاں وغیرہ۔",
      "ہر اشیاء کا ایک کیٹیگری ہونا چاہیے؛ اسی سے انوینٹری اور رپورٹس فلٹر ہوتی ہیں۔",
      "نام مختصر رکھیں — یہ رسید اور اسٹاک چیک پر بھی دکھائی دیتے ہیں۔",
    ],
  );

  static const tagsBarcode = ScreenGuide(
    title: 'Tags & barcodes',
    titleUrdu: 'ٹیگ اور بارکوڈ',
    bullets: [
      "Generate and print barcode labels for inventory items.",
      "By default only items with a barcode set are shown; toggle 'All items' to see every item.",
      "Click 'Print labels' on a card, pick how many copies you need (use quick chips for 1/5/10/25/50), and a print-ready PDF opens.",
    ],
    bulletsUrdu: [
      "انوینٹری اشیاء کے بارکوڈ لیبل بنائیں اور پرنٹ کریں۔",
      "صرف وہی اشیاء دکھائی دیتی ہیں جن کا بارکوڈ سیٹ ہے۔ All items سے سب دیکھیں۔",
      "کارڈ پر 'Print labels' دبائیں، تعداد منتخب کریں (1/5/10/25/50 کے فوری بٹن دستیاب)، PDF تیار ہو جائے گا۔",
    ],
  );

  static const inventoryLogs = ScreenGuide(
    title: 'Inventory logs',
    titleUrdu: 'انوینٹری لاگ',
    bullets: [
      "An audit trail of every change to your inventory — additions, edits and deletes.",
      "Each entry records the item ID, the action, quantity and weight at the time, and the date.",
      "Read-only — useful for end-of-month checks and to spot accidental edits.",
    ],
    bulletsUrdu: [
      "آپ کی انوینٹری میں ہر تبدیلی کا ریکارڈ — اضافہ، ترمیم اور حذف۔",
      "ہر اندراج میں اشیاء کا ID، عمل، وقت کے وزن/مقدار اور تاریخ موجود ہوتی ہے۔",
      "صرف پڑھنے کے لیے — مہینے کے آخر میں جانچ اور غلطیاں پکڑنے کے لیے مفید۔",
    ],
  );

  static const goldRates = ScreenGuide(
    title: 'Gold rates',
    titleUrdu: 'سونے کے ریٹ',
    bullets: [
      "Daily gold rates for 24K / 22K / 21K and silver.",
      "Update the rate at the start of every day — sales pricing uses the latest rate.",
      "Filter by date to see the rate that was used on a specific day.",
      "Editing a past rate doesn't change historical sales; only future ones.",
    ],
    bulletsUrdu: [
      "روزانہ کے سونے کے ریٹ — 24 کیرٹ، 22 کیرٹ، 21 کیرٹ اور چاندی۔",
      "ہر صبح ریٹ اپ ڈیٹ کریں — فروخت میں تازہ ترین ریٹ استعمال ہوتا ہے۔",
      "کسی خاص دن کا ریٹ دیکھنے کے لیے تاریخ سے فلٹر کریں۔",
      "پرانا ریٹ تبدیل کرنے سے گزشتہ فروخت متاثر نہیں ہوتی، صرف نئے سودے۔",
    ],
  );

  static const expenses = ScreenGuide(
    title: 'Expenses',
    titleUrdu: 'اخراجات',
    bullets: [
      "Track shop spending against your monthly budget — rent, utilities, salaries, marketing and more.",
      "Categorize each expense so monthly reports group them properly.",
      "Filter by date range and category to compare months.",
      "Click an expense row to edit the amount, date or category.",
    ],
    bulletsUrdu: [
      "دکان کے تمام اخراجات کا ریکارڈ — کرایہ، بل، تنخواہیں، تشہیر وغیرہ۔",
      "ہر خرچے کی کیٹیگری متعین کریں تاکہ ماہانہ رپورٹ میں صحیح گروپ ہو سکے۔",
      "تاریخ اور کیٹیگری سے فلٹر کر کے مہینوں کا موازنہ کریں۔",
      "خرچے کی قطار پر کلک کر کے رقم، تاریخ یا کیٹیگری ترمیم کریں۔",
    ],
  );

  static const reports = ScreenGuide(
    title: 'Reports & analytics',
    titleUrdu: 'رپورٹس اور تجزیہ',
    bullets: [
      "All your business reports in one place — sales, items sold, payments, exchanges, old gold, inventory, expenses, customers.",
      "Pick a date range using the presets (Today / Last 7 / Last 30 / This month / This year) or a custom range.",
      "The stat strip at the top is for the selected date range, not all-time.",
      "Use 'Export CSV' or 'Export PDF' to save the current report for accounting.",
    ],
    bulletsUrdu: [
      "آپ کی پوری رپورٹنگ ایک جگہ — فروخت، آئٹم، ادائیگی، تبدیلی، پرانا سونا، انوینٹری، خرچے، کسٹمرز۔",
      "Preset (آج، پچھلے 7 دن، 30 دن، مہینہ، سال) یا اپنی پسند کی تاریخ منتخب کریں۔",
      "اوپر دکھائی گئی KPI آپ کی منتخب تاریخ کی ہیں — تمام عرصے کی نہیں۔",
      "حسابات کے لیے 'Export CSV' یا 'Export PDF' سے رپورٹ محفوظ کریں۔",
    ],
  );

  static const users = ScreenGuide(
    title: 'Team & users',
    titleUrdu: 'ٹیم اور صارفین',
    bullets: [
      "Manage the people who can sign in to this shop — your staff and managers.",
      "The shop owner can add staff and set fine-grained permissions per module (read, create, update, delete).",
      "Owners themselves manage their own profile in Settings → Account, not here.",
      "Removing a user revokes their access immediately but keeps the sales they recorded.",
    ],
    bulletsUrdu: [
      "اس دکان میں سائن ان کرنے والے افراد — آپ کا اسٹاف اور مینیجر۔",
      "مالک نیا اسٹاف شامل کر کے ہر ماڈیول پر اجازت (پڑھنا، بنانا، ترمیم، حذف) دے سکتا ہے۔",
      "مالک خود کا پروفائل Settings → Account سے سنبھالتا ہے، یہاں سے نہیں۔",
      "صارف حذف کرنے سے اس کی رسائی فوراً ختم ہو جاتی ہے لیکن اس کی فروخت محفوظ رہتی ہے۔",
    ],
  );

  static const newSale = ScreenGuide(
    title: 'New sale',
    titleUrdu: 'نئی فروخت',
    bullets: [
      "The point-of-sale workspace — scan or pick items on the left, build the cart on the right.",
      "Pick a customer at the top (or leave as Walk-in). Add a new customer in-line if needed.",
      "Change purity (24K / 22K / 21K) to apply the right rate.",
      "Enter discount and payment received. Remaining balance is computed automatically.",
      "Press Complete sale to record it — the receipt opens for printing or sharing.",
      "Keyboard shortcuts: Ctrl+/ shows the full list.",
    ],
    bulletsUrdu: [
      "فروخت کا ورک اسپیس — بائیں طرف سے اشیاء سکین یا منتخب کریں، دائیں طرف کارٹ بنائیں۔",
      "اوپر کسٹمر منتخب کریں (یا 'Walk-in' چھوڑ دیں)۔ ضرورت ہو تو نیا کسٹمر بھی فوراً شامل کریں۔",
      "Purity (24K / 22K / 21K) منتخب کریں تاکہ صحیح ریٹ لگے۔",
      "Discount اور وصول شدہ رقم لکھیں۔ بقایا خود بخود نکل آئے گا۔",
      "Complete sale دبائیں — رسید پرنٹ یا شیئر کرنے کے لیے کھل جائے گی۔",
      "کی بورڈ شارٹ کٹ کی پوری فہرست Ctrl+/ سے کھولیں۔",
    ],
  );
}
