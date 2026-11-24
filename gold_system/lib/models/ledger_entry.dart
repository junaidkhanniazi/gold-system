/// Kind of transaction a ledger line came from. Drives the icon, the
/// colour and the CSV/PDF label.
enum LedgerEntryType {
  sale,
  payment,
  oldGold,
  exchange,
  repair,
  customOrder,
  customOrderAdvance,
  openingBalance,
  manual,
}

extension LedgerEntryTypeLabel on LedgerEntryType {
  String get label => switch (this) {
        LedgerEntryType.sale => 'Sale',
        LedgerEntryType.payment => 'Payment',
        LedgerEntryType.oldGold => 'Old gold purchase',
        LedgerEntryType.exchange => 'Exchange',
        LedgerEntryType.repair => 'Repair',
        LedgerEntryType.customOrder => 'Custom order',
        LedgerEntryType.customOrderAdvance => 'Custom order advance',
        LedgerEntryType.openingBalance => 'Opening balance',
        LedgerEntryType.manual => 'Manual entry',
      };
}

/// One line of a customer's account.
///
/// Sign convention — the shop's books, not the customer's:
/// * **debit** increases what the customer owes us (a sale, repair charges,
///   the new piece in an exchange).
/// * **credit** decreases it (a payment received, old gold we bought from
///   them, the trade-in value in an exchange, an advance already paid).
///
/// [balance] is the running total after this line: positive means the
/// customer owes the shop, negative means the shop owes the customer.
class LedgerEntry {
  LedgerEntry({
    required this.date,
    required this.type,
    required this.description,
    this.reference,
    this.debit = 0,
    this.credit = 0,
    this.balance = 0,
    this.sourceId,
  });

  final DateTime date;
  final LedgerEntryType type;

  /// Human description of the line, e.g. "3 items · 22K".
  final String description;

  /// Invoice/receipt number where one exists.
  final String? reference;

  /// Amount the customer was charged.
  final double debit;

  /// Amount credited to the customer.
  final double credit;

  /// Running balance after this line. Filled in by the builder once the
  /// entries are sorted, so it is always consistent with the order shown.
  double balance;

  /// Local id of the underlying row, for drilling through to it.
  final int? sourceId;

  LedgerEntry copyWithBalance(double value) => LedgerEntry(
        date: date,
        type: type,
        description: description,
        reference: reference,
        debit: debit,
        credit: credit,
        balance: value,
        sourceId: sourceId,
      );
}

/// A customer's complete account: the lines plus the totals a ledger view
/// and its printout both need.
class CustomerLedger {
  const CustomerLedger({
    required this.entries,
    required this.totalDebit,
    required this.totalCredit,
    required this.closingBalance,
    required this.openingBalance,
  });

  final List<LedgerEntry> entries;

  /// Sum of everything charged in the period.
  final double totalDebit;

  /// Sum of everything credited in the period.
  final double totalCredit;

  /// Balance carried in from before the period's start date.
  final double openingBalance;

  /// `openingBalance + totalDebit − totalCredit`. Positive ⇒ receivable.
  final double closingBalance;

  bool get isEmpty => entries.isEmpty;

  /// True when the customer owes the shop money.
  bool get isReceivable => closingBalance > 0.5;

  /// True when the shop owes the customer money.
  bool get isPayable => closingBalance < -0.5;

  static const CustomerLedger empty = CustomerLedger(
    entries: [],
    totalDebit: 0,
    totalCredit: 0,
    closingBalance: 0,
    openingBalance: 0,
  );
}
