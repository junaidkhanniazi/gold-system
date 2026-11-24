import '../core/gold_calc.dart';
import '../models/custom_order.dart';
import '../models/customer_ledger_entry_model.dart';
import '../models/exchange_model.dart';
import '../models/ledger_entry.dart';
import '../models/old_gold_purchase_model.dart';
import '../models/payment_model.dart';
import '../models/repair_model.dart';
import '../models/sale_model.dart';

/// Assembles a customer's complete account from every module that can move
/// money between the shop and that customer.
///
/// Deliberately a pure function over already-loaded provider lists: it
/// works identically on desktop (SQLite-backed providers) and mobile
/// (REST-backed providers), and it is straightforward to test.
class CustomerLedgerService {
  const CustomerLedgerService();

  /// Builds the ledger for [customerId].
  ///
  /// [from]/[to] bound the *displayed* period. Anything before [from] is
  /// folded into the opening balance rather than dropped, so the running
  /// balance on screen always reconciles with the customer's real position.
  CustomerLedger build({
    required int customerId,
    required List<SaleModel> sales,
    required List<PaymentModel> payments,
    required List<OldGoldPurchaseModel> oldGold,
    required List<ExchangeModel> exchanges,
    required List<RepairModel> repairs,
    required List<CustomOrderModel> customOrders,
    List<CustomerLedgerEntryModel> manualEntries = const [],
    DateTime? from,
    DateTime? to,
  }) {
    final all = <LedgerEntry>[];

    // Payments are keyed to a sale, not a customer, so build the lookup
    // once and use it to attribute each receipt.
    final saleById = <int, SaleModel>{};
    for (final s in sales) {
      if (s.id != null) saleById[s.id!] = s;
    }

    // ── Sales: the customer is charged the final (post-discount) amount.
    for (final sale in sales) {
      if (sale.customerId != customerId) continue;
      final date = _parse(sale.createdOn);
      if (date == null) continue;
      all.add(
        LedgerEntry(
          date: date,
          type: LedgerEntryType.sale,
          reference: sale.invoiceNumber,
          description: _saleDescription(sale),
          debit: sale.finalAmount ?? sale.totalAmount ?? 0,
          sourceId: sale.id,
        ),
      );
    }

    // ── Payments received against those sales.
    // Zero-amount rows are saved when a sale is created with "Cash" selected
    // but nothing paid yet — they must not appear as "Payment received".
    for (final payment in payments) {
      final saleId = payment.saleId;
      if (saleId == null) continue;
      final sale = saleById[saleId];
      if (sale == null || sale.customerId != customerId) continue;
      final amount = payment.amount ?? 0;
      if (amount <= 0) continue;
      final date = _parse(payment.paymentDate ?? payment.createdOn);
      if (date == null) continue;
      all.add(
        LedgerEntry(
          date: date,
          type: LedgerEntryType.payment,
          reference: sale.invoiceNumber,
          description: payment.method == null || payment.method!.isEmpty
              ? 'Payment received'
              : 'Payment received · ${_titleCase(payment.method!)}',
          credit: amount,
          sourceId: payment.id,
        ),
      );
    }

    // ── Old gold bought from the customer.
    //    Credit = agreed payout (shop owes). Debit = cash already paid out.
    //    Net credit left is what the shop still owes (payable), mirroring a
    //    sale's remaining receivable but with inverted signs.
    for (final purchase in oldGold) {
      if (purchase.customerId != customerId) continue;
      final date = _parse(purchase.createdOn);
      if (date == null) continue;
      final weight = purchase.finalWeight ?? purchase.netWeight ?? 0;
      final due = purchase.totalPaid ?? 0;
      if (due > 0) {
        all.add(
          LedgerEntry(
            date: date,
            type: LedgerEntryType.oldGold,
            description: 'Old gold '
                '${GoldCalc.trimWeight(weight)}g'
                '${purchase.purity == null ? '' : ' · ${GoldCalc.purityLabel(purchase.purity)}'}',
            credit: due,
            sourceId: purchase.id,
          ),
        );
      }
      final paidOut = purchase.amountPaid ?? 0;
      if (paidOut > 0) {
        all.add(
          LedgerEntry(
            date: date,
            type: LedgerEntryType.oldGold,
            description: 'Payout to customer'
                '${(purchase.paymentStatus ?? '').isEmpty ? '' : ' · ${purchase.paymentStatus}'}',
            debit: paidOut,
            sourceId: purchase.id,
          ),
        );
      }
    }

    // ── Exchange: two sides on one date. The new piece is charged, the
    //    trade-in metal is credited; the net is the balance the customer
    //    settles.
    for (final ex in exchanges) {
      if (ex.customerId != customerId) continue;
      final date = _parse(ex.createdOn);
      if (date == null) continue;
      final newPrice = ex.newItemPrice ?? 0;
      final oldValue = ex.oldGoldValue ?? 0;
      if (newPrice > 0) {
        all.add(
          LedgerEntry(
            date: date,
            type: LedgerEntryType.exchange,
            description: 'Exchange · new piece',
            debit: newPrice,
            sourceId: ex.id,
          ),
        );
      }
      if (oldValue > 0) {
        all.add(
          LedgerEntry(
            date: date,
            type: LedgerEntryType.exchange,
            description: 'Exchange · trade-in '
                '${GoldCalc.trimWeight(ex.oldGoldWeight ?? 0)}g'
                '${(ex.oldGoldPurity ?? '').isEmpty ? '' : ' · ${GoldCalc.purityLabel(ex.oldGoldPurity)}'}',
            credit: oldValue,
            sourceId: ex.id,
          ),
        );
      }
    }

    // ── Repairs: charged to the customer.
    for (final repair in repairs) {
      if (repair.customerId != customerId) continue;
      final date = _parse(repair.createdOn);
      if (date == null) continue;
      final charges = repair.charges ?? 0;
      if (charges <= 0) continue;
      all.add(
        LedgerEntry(
          date: date,
          type: LedgerEntryType.repair,
          description: (repair.itemDescription ?? '').isEmpty
              ? 'Repair charges'
              : 'Repair · ${repair.itemDescription}',
          debit: charges,
          sourceId: repair.id,
        ),
      );
    }

    // ── Custom orders: the agreed price less discount is charged to the
    //    customer; the advance is credited against it.
    for (final order in customOrders) {
      if (order.customerId != customerId) continue;
      final date = _parse(order.createdOn);
      if (date == null) continue;
      final net = (order.totalPrice ?? 0) - (order.discount ?? 0);
      if (net > 0) {
        all.add(
          LedgerEntry(
            date: date,
            type: LedgerEntryType.customOrder,
            description: (order.designDetails ?? '').isEmpty
                ? 'Custom order'
                : 'Custom order · ${_truncate(order.designDetails!)}',
            debit: net,
            sourceId: order.id,
          ),
        );
      }
      final advance = order.advancePayment ?? 0;
      if (advance <= 0) continue;
      all.add(
        LedgerEntry(
          date: date,
          type: LedgerEntryType.customOrderAdvance,
          description: (order.designDetails ?? '').isEmpty
              ? 'Custom order advance'
              : 'Custom order advance · ${_truncate(order.designDetails!)}',
          credit: advance,
          sourceId: order.id,
        ),
      );
    }

    // ── Manual prior-khata / adjustment lines.
    for (final m in manualEntries) {
      if (m.customerId != customerId) continue;
      final date = _parse(m.entryDate ?? m.createdOn);
      if (date == null) continue;
      if (m.debit <= 0 && m.credit <= 0) continue;
      all.add(
        LedgerEntry(
          date: date,
          type: LedgerEntryType.manual,
          description: (m.description ?? '').trim().isEmpty
              ? 'Manual entry'
              : m.description!.trim(),
          debit: m.debit,
          credit: m.credit,
          sourceId: m.id,
        ),
      );
    }

    all.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      // A charge before its receipt on the same timestamp reads correctly.
      return a.debit > 0 && b.debit == 0 ? -1 : 0;
    });

    // Fold everything before `from` into the opening balance.
    var opening = 0.0;
    final inPeriod = <LedgerEntry>[];
    for (final e in all) {
      if (from != null && e.date.isBefore(from)) {
        opening += e.debit - e.credit;
        continue;
      }
      if (to != null && e.date.isAfter(to)) continue;
      inPeriod.add(e);
    }

    var running = opening;
    var totalDebit = 0.0;
    var totalCredit = 0.0;
    final withBalance = <LedgerEntry>[];

    if (from != null && inPeriod.isNotEmpty && opening.abs() > 0.005) {
      withBalance.add(
        LedgerEntry(
          date: from,
          type: LedgerEntryType.openingBalance,
          description: 'Balance brought forward',
          balance: opening,
        ),
      );
    }

    for (final e in inPeriod) {
      running += e.debit - e.credit;
      totalDebit += e.debit;
      totalCredit += e.credit;
      withBalance.add(e.copyWithBalance(running));
    }

    return CustomerLedger(
      entries: withBalance,
      totalDebit: totalDebit,
      totalCredit: totalCredit,
      openingBalance: opening,
      closingBalance: running,
    );
  }

  String _saleDescription(SaleModel sale) {
    final parts = <String>[];
    if ((sale.paymentStatus ?? '').isNotEmpty) {
      parts.add(_titleCase(sale.paymentStatus!));
    }
    if ((sale.discount ?? 0) > 0) {
      parts.add('disc ${(sale.discount ?? 0).toStringAsFixed(0)}');
    }
    if ((sale.goldRateUsed ?? 0) > 0) {
      parts.add('@ ${(sale.goldRateUsed ?? 0).toStringAsFixed(0)}/g');
    }
    return parts.isEmpty ? 'Sale' : 'Sale · ${parts.join(' · ')}';
  }

  static DateTime? _parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return DateTime.parse(raw);
    } catch (_) {
      return null;
    }
  }

  static String _titleCase(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static String _truncate(String s, [int max = 40]) =>
      s.length <= max ? s : '${s.substring(0, max)}…';
}
