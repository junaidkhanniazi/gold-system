import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../models/customer_model.dart';
import '../providers/custom_order_provider.dart';
import '../providers/customer_ledger_entry_provider.dart';
import '../providers/exchange_provider.dart';
import '../providers/old_gold_provider.dart';
import '../providers/repair_provider.dart';
import '../providers/sale_provider.dart';
import '../services/customer_ledger_service.dart';

/// Customer balances computed with the same ledger math as the Ledger
/// screen, so a customer list can never disagree with it (DSK-07). The
/// stored `creditBalance` column is not kept up to date and is not used.
class CustomerBalances {
  /// Loads every module the ledger reads.
  static Future<void> load(BuildContext context) {
    final sales = context.read<SaleProvider>();
    return Future.wait([
      sales.loadSales(),
      sales.loadPayments(),
      context.read<OldGoldProvider>().loadPurchases(),
      context.read<ExchangeProvider>().loadExchanges(),
      context.read<RepairProvider>().loadRepairs(),
      context.read<CustomOrderProvider>().loadOrders(),
      context.read<CustomerLedgerEntryProvider>().loadEntries(),
    ]);
  }

  /// Closing balance per customer id (positive = due from the customer).
  /// Call from build(): it watches the source providers.
  static Map<int, double> watch(
      BuildContext context, List<CustomerModel> customers) {
    const ledger = CustomerLedgerService();
    final sales = context.watch<SaleProvider>();
    final oldGold = context.watch<OldGoldProvider>().purchases;
    final exchanges = context.watch<ExchangeProvider>().exchanges;
    final repairs = context.watch<RepairProvider>().repairs;
    final orders = context.watch<CustomOrderProvider>().orders;
    final manual = context.watch<CustomerLedgerEntryProvider>().entries;
    return {
      for (final c in customers)
        if (c.id != null)
          c.id!: ledger
              .build(
                customerId: c.id!,
                sales: sales.sales,
                payments: sales.allPayments,
                oldGold: oldGold,
                exchanges: exchanges,
                repairs: repairs,
                customOrders: orders,
                manualEntries: manual,
              )
              .closingBalance,
    };
  }
}
