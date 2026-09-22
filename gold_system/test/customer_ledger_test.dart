import 'package:assan_jewel/models/custom_order.dart';
import 'package:assan_jewel/models/customer_ledger_entry_model.dart';
import 'package:assan_jewel/models/exchange_model.dart';
import 'package:assan_jewel/models/ledger_entry.dart';
import 'package:assan_jewel/models/old_gold_purchase_model.dart';
import 'package:assan_jewel/models/payment_model.dart';
import 'package:assan_jewel/models/repair_model.dart';
import 'package:assan_jewel/models/sale_model.dart';
import 'package:assan_jewel/services/customer_ledger_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The ledger is the customer-facing statement of account, so its sign
/// convention and running balance are pinned here: a wrong sign turns a
/// receivable into a payable on a document handed to a customer.
void main() {
  const service = CustomerLedgerService();

  const alice = 1;
  const bob = 2;

  SaleModel sale({
    required int id,
    required int customerId,
    required String date,
    required double amount,
    String? invoice,
  }) =>
      SaleModel(
        id: id,
        customerId: customerId,
        invoiceNumber: invoice ?? 'INV-$id',
        totalAmount: amount,
        finalAmount: amount,
        createdOn: date,
        paymentStatus: 'partial',
      );

  PaymentModel payment({
    required int saleId,
    required String date,
    required double amount,
    String? method,
  }) =>
      PaymentModel(
        saleId: saleId,
        amount: amount,
        paymentDate: date,
        method: method,
      );

  CustomerLedger build({
    List<SaleModel> sales = const [],
    List<PaymentModel> payments = const [],
    List<OldGoldPurchaseModel> oldGold = const [],
    List<ExchangeModel> exchanges = const [],
    List<RepairModel> repairs = const [],
    List<CustomOrderModel> orders = const [],
    List<CustomerLedgerEntryModel> manualEntries = const [],
    DateTime? from,
    DateTime? to,
    int customerId = alice,
  }) =>
      service.build(
        customerId: customerId,
        sales: sales,
        payments: payments,
        oldGold: oldGold,
        exchanges: exchanges,
        repairs: repairs,
        customOrders: orders,
        manualEntries: manualEntries,
        from: from,
        to: to,
      );

  test('a sale debits the customer and a payment credits them', () {
    final ledger = build(
      sales: [
        sale(id: 1, customerId: alice, date: '2026-03-01T10:00:00', amount: 5000),
      ],
      payments: [
        payment(saleId: 1, date: '2026-03-01T11:00:00', amount: 2000),
      ],
    );

    expect(ledger.entries.length, 2);
    expect(ledger.totalDebit, 5000);
    expect(ledger.totalCredit, 2000);
    expect(ledger.closingBalance, 3000);
    expect(ledger.isReceivable, isTrue);
    expect(ledger.isPayable, isFalse);
  });

  test('the running balance follows the date order', () {
    final ledger = build(
      sales: [
        sale(id: 1, customerId: alice, date: '2026-03-01T10:00:00', amount: 5000),
        sale(id: 2, customerId: alice, date: '2026-03-05T10:00:00', amount: 3000),
      ],
      payments: [
        payment(saleId: 1, date: '2026-03-03T10:00:00', amount: 1000),
      ],
    );

    expect(
      ledger.entries.map((e) => e.balance).toList(),
      [5000.0, 4000.0, 7000.0],
    );
  });

  test('another customer\'s rows never leak in', () {
    final ledger = build(
      sales: [
        sale(id: 1, customerId: alice, date: '2026-03-01T10:00:00', amount: 5000),
        sale(id: 2, customerId: bob, date: '2026-03-02T10:00:00', amount: 9999),
      ],
      // Bob's payment is keyed to Bob's sale, so attributing it by sale
      // rather than by customer id must still exclude it.
      payments: [
        payment(saleId: 2, date: '2026-03-02T11:00:00', amount: 9999),
      ],
    );

    expect(ledger.entries.length, 1);
    expect(ledger.closingBalance, 5000);
  });

  test('old gold bought from the customer is a credit', () {
    final ledger = build(
      oldGold: [
        OldGoldPurchaseModel(
          customerId: alice,
          finalWeight: 10,
          purity: '22k',
          totalPaid: 40000,
          amountPaid: 0,
          remainingAmount: 40000,
          paymentStatus: 'unpaid',
          createdOn: '2026-03-01T10:00:00',
        ),
      ],
    );

    expect(ledger.totalCredit, 40000);
    expect(ledger.closingBalance, -40000);
    expect(ledger.isPayable, isTrue,
        reason: 'the shop owes the customer for metal it bought');
  });

  test('old gold partial payout leaves a payable remainder', () {
    final ledger = build(
      oldGold: [
        OldGoldPurchaseModel(
          id: 1,
          customerId: alice,
          finalWeight: 4,
          purity: '22k',
          totalPaid: 39200,
          amountPaid: 20000,
          remainingAmount: 19200,
          paymentStatus: 'partial',
          createdOn: '2026-03-01T10:00:00',
        ),
      ],
    );

    expect(ledger.totalCredit, 39200);
    expect(ledger.totalDebit, 20000);
    expect(ledger.closingBalance, -19200);
    expect(ledger.isPayable, isTrue);
  });

  test('old gold fully paid nets to zero on the ledger', () {
    final ledger = build(
      oldGold: [
        OldGoldPurchaseModel(
          id: 1,
          customerId: alice,
          finalWeight: 4,
          purity: '22k',
          totalPaid: 39200,
          amountPaid: 39200,
          remainingAmount: 0,
          paymentStatus: 'paid',
          createdOn: '2026-03-01T10:00:00',
        ),
      ],
    );

    expect(ledger.closingBalance, 0);
  });

  test('an exchange books both sides on the same date', () {
    final ledger = build(
      exchanges: [
        ExchangeModel(
          customerId: alice,
          oldGoldWeight: 8,
          oldGoldPurity: '21k',
          oldGoldValue: 30000,
          newItemPrice: 50000,
          createdOn: '2026-03-01T10:00:00',
        ),
      ],
    );

    expect(ledger.entries.length, 2);
    expect(ledger.totalDebit, 50000);
    expect(ledger.totalCredit, 30000);
    expect(ledger.closingBalance, 20000);
  });

  test('repair charges are debited, zero-charge repairs are skipped', () {
    final ledger = build(
      repairs: [
        RepairModel(
          customerId: alice,
          itemDescription: 'Ring resize',
          charges: 1500,
          createdOn: '2026-03-01T10:00:00',
        ),
        RepairModel(
          customerId: alice,
          itemDescription: 'Free polish',
          charges: 0,
          createdOn: '2026-03-02T10:00:00',
        ),
      ],
    );

    expect(ledger.entries.length, 1);
    expect(ledger.totalDebit, 1500);
  });

  test('a custom order contributes its advance only, not the order value', () {
    // Charging the order value here would double-count once it converts
    // into a sale.
    final ledger = build(
      orders: [
        CustomOrderModel(
          customerId: alice,
          designDetails: 'Bangle set',
          estimatedWeight: 40,
          advancePayment: 10000,
          createdOn: '2026-03-01T10:00:00',
        ),
      ],
    );

    expect(ledger.entries.length, 1);
    expect(ledger.entries.single.type, LedgerEntryType.customOrderAdvance);
    expect(ledger.totalCredit, 10000);
    expect(ledger.totalDebit, 0);
  });

  test('rows before the period fold into an opening balance, not oblivion', () {
    final ledger = build(
      sales: [
        sale(id: 1, customerId: alice, date: '2026-01-10T10:00:00', amount: 5000),
        sale(id: 2, customerId: alice, date: '2026-03-10T10:00:00', amount: 2000),
      ],
      payments: [
        payment(saleId: 1, date: '2026-01-15T10:00:00', amount: 1000),
      ],
      from: DateTime(2026, 3, 1),
      to: DateTime(2026, 3, 31, 23, 59, 59),
    );

    expect(ledger.openingBalance, 4000);
    // Opening-balance line + the in-period sale.
    expect(ledger.entries.length, 2);
    expect(ledger.entries.first.type, LedgerEntryType.openingBalance);
    expect(ledger.entries.first.balance, 4000);
    expect(ledger.totalDebit, 2000,
        reason: 'period totals exclude what was carried forward');
    expect(ledger.closingBalance, 6000,
        reason: 'closing balance still reflects the real position');
  });

  test('rows after the period are excluded entirely', () {
    final ledger = build(
      sales: [
        sale(id: 1, customerId: alice, date: '2026-05-10T10:00:00', amount: 5000),
      ],
      from: DateTime(2026, 3, 1),
      to: DateTime(2026, 3, 31, 23, 59, 59),
    );

    expect(ledger.entries, isEmpty);
    expect(ledger.closingBalance, 0);
  });

  test('rows with an unparseable date are skipped rather than crashing', () {
    final ledger = build(
      sales: [
        sale(id: 1, customerId: alice, date: 'not-a-date', amount: 5000),
        sale(id: 2, customerId: alice, date: '', amount: 5000),
      ],
    );

    expect(ledger.entries, isEmpty);
  });

  test('a fully settled account reads as neither receivable nor payable', () {
    final ledger = build(
      sales: [
        sale(id: 1, customerId: alice, date: '2026-03-01T10:00:00', amount: 5000),
      ],
      payments: [
        payment(saleId: 1, date: '2026-03-01T12:00:00', amount: 5000),
      ],
    );

    expect(ledger.closingBalance, 0);
    expect(ledger.isReceivable, isFalse);
    expect(ledger.isPayable, isFalse);
  });

  test('an empty account produces an empty ledger, not a null', () {
    final ledger = build();
    expect(ledger.isEmpty, isTrue);
    expect(ledger.closingBalance, 0);
  });

  test('manual debit and credit lines adjust the running balance', () {
    final ledger = build(
      manualEntries: [
        CustomerLedgerEntryModel(
          id: 1,
          customerId: alice,
          entryDate: '2026-02-01T10:00:00',
          description: 'Old khata owing',
          debit: 10000,
        ),
        CustomerLedgerEntryModel(
          id: 2,
          customerId: alice,
          entryDate: '2026-02-15T10:00:00',
          description: 'Cash received on old khata',
          credit: 4000,
        ),
      ],
      sales: [
        sale(id: 1, customerId: alice, date: '2026-03-01T10:00:00', amount: 2000),
      ],
    );

    expect(ledger.entries.length, 3);
    expect(ledger.entries.first.type, LedgerEntryType.manual);
    expect(ledger.totalDebit, 12000);
    expect(ledger.totalCredit, 4000);
    expect(ledger.closingBalance, 8000);
  });

  test('manual lines before the period fold into opening balance', () {
    final ledger = build(
      manualEntries: [
        CustomerLedgerEntryModel(
          id: 1,
          customerId: alice,
          entryDate: '2026-01-10T10:00:00',
          description: 'Prior khata',
          debit: 7000,
        ),
      ],
      sales: [
        sale(id: 1, customerId: alice, date: '2026-03-05T10:00:00', amount: 1000),
      ],
      from: DateTime(2026, 3, 1),
      to: DateTime(2026, 3, 31, 23, 59, 59),
    );

    expect(ledger.openingBalance, 7000);
    expect(ledger.entries.first.type, LedgerEntryType.openingBalance);
    expect(ledger.closingBalance, 8000);
  });

  test('manual entries for another customer are ignored', () {
    final ledger = build(
      manualEntries: [
        CustomerLedgerEntryModel(
          id: 1,
          customerId: bob,
          entryDate: '2026-03-01T10:00:00',
          debit: 9999,
        ),
      ],
    );
    expect(ledger.isEmpty, isTrue);
  });

  test('zero-amount payments are not shown as payment received', () {
    final ledger = build(
      sales: [
        sale(id: 1, customerId: alice, date: '2026-03-01T10:00:00', amount: 5000),
      ],
      payments: [
        payment(saleId: 1, date: '2026-03-01T10:00:00', amount: 0, method: 'Cash'),
      ],
    );

    expect(ledger.entries.length, 1);
    expect(ledger.entries.first.type, LedgerEntryType.sale);
    expect(ledger.totalCredit, 0);
    expect(ledger.closingBalance, 5000);
  });
}
