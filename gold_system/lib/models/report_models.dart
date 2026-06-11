import '../core/json_parsers.dart';

class SalesSummaryReport {
  final String? invoiceNumber;
  final String? customer;
  final double totalAmount;
  final double discount;
  final double finalAmount;
  final String? paymentStatus;
  final String? paymentMethod;
  final String? createdOn;

  SalesSummaryReport({
    this.invoiceNumber,
    this.customer,
    required this.totalAmount,
    required this.discount,
    required this.finalAmount,
    this.paymentStatus,
    this.paymentMethod,
    this.createdOn,
  });

  factory SalesSummaryReport.fromMap(Map<String, dynamic> map) {
    return SalesSummaryReport(
      invoiceNumber: parseString(map['invoiceNumber']),
      customer: parseString(map['customer']),
      totalAmount: parseDouble(map['totalAmount']),
      discount: parseDouble(map['discount']),
      finalAmount: parseDouble(map['finalAmount']),
      paymentStatus: parseString(map['paymentStatus']),
      paymentMethod: parseString(map['paymentMethod']),
      createdOn: parseString(map['createdOn']),
    );
  }
}

class SalesItemReport {
  final String? itemName;
  final String? category;
  final double weight;
  final double makingCharge;
  final double stonePrice;
  final double price;
  final int quantity;
  final String? invoiceNumber;
  final String? createdOn;

  SalesItemReport({
    this.itemName,
    this.category,
    required this.weight,
    required this.makingCharge,
    required this.stonePrice,
    required this.price,
    required this.quantity,
    this.invoiceNumber,
    this.createdOn,
  });

  factory SalesItemReport.fromMap(Map<String, dynamic> map) {
    return SalesItemReport(
      itemName: parseString(map['itemName']),
      category: parseString(map['category']),
      weight: parseDouble(map['weight']),
      makingCharge: parseDouble(map['makingCharge']),
      stonePrice: parseDouble(map['stonePrice']),
      price: parseDouble(map['price']),
      quantity: parseInt(map['quantity'], fallback: 1),
      invoiceNumber: parseString(map['invoiceNumber']),
      createdOn: parseString(map['createdOn']),
    );
  }
}

class PaymentReport {
  final String? invoiceNumber;
  final String? customer;
  final String? method;
  final double amount;
  final String? paymentDate;

  PaymentReport({
    this.invoiceNumber,
    this.customer,
    this.method,
    required this.amount,
    this.paymentDate,
  });

  factory PaymentReport.fromMap(Map<String, dynamic> map) {
    return PaymentReport(
      invoiceNumber: parseString(map['invoiceNumber']),
      customer: parseString(map['customer']),
      method: parseString(map['method']),
      amount: parseDouble(map['amount']),
      paymentDate: parseString(map['paymentDate']),
    );
  }
}

class OldGoldReport {
  final String? customer;
  final double grossWeight;
  final double stoneWeight;
  final double netWeight;
  final double finalWeight;
  final double rateUsed;
  final double totalPaid;
  final String? createdOn;

  OldGoldReport({
    this.customer,
    required this.grossWeight,
    required this.stoneWeight,
    required this.netWeight,
    required this.finalWeight,
    required this.rateUsed,
    required this.totalPaid,
    this.createdOn,
  });

  factory OldGoldReport.fromMap(Map<String, dynamic> map) {
    return OldGoldReport(
      customer: parseString(map['customer']),
      grossWeight: parseDouble(map['grossWeight']),
      stoneWeight: parseDouble(map['stoneWeight']),
      netWeight: parseDouble(map['netWeight']),
      finalWeight: parseDouble(map['finalWeight']),
      rateUsed: parseDouble(map['rateUsed']),
      totalPaid: parseDouble(map['totalPaid']),
      createdOn: parseString(map['createdOn']),
    );
  }
}

class ExchangeReport {
  final String? customer;
  final double oldGoldWeight;
  final double oldGoldRate;
  final double oldGoldValue;
  final double newItemPrice;
  final double balanceAmount;
  final String? createdOn;

  ExchangeReport({
    this.customer,
    required this.oldGoldWeight,
    required this.oldGoldRate,
    required this.oldGoldValue,
    required this.newItemPrice,
    required this.balanceAmount,
    this.createdOn,
  });

  factory ExchangeReport.fromMap(Map<String, dynamic> map) {
    return ExchangeReport(
      customer: parseString(map['customer']),
      oldGoldWeight: parseDouble(map['oldGoldWeight']),
      oldGoldRate: parseDouble(map['oldGoldRate']),
      oldGoldValue: parseDouble(map['oldGoldValue']),
      newItemPrice: parseDouble(map['newItemPrice']),
      balanceAmount: parseDouble(map['balanceAmount']),
      createdOn: parseString(map['createdOn']),
    );
  }
}

class GoldMovementReport {
  final double sold;
  final double purchased;
  final double exchanged;

  GoldMovementReport({
    required this.sold,
    required this.purchased,
    required this.exchanged,
  });
}

class InventoryStockReport {
  final String? name;
  final String? category;
  final String? purity;
  final double grossWeight;
  final double netWeight;
  final int quantity;
  final double purchasePrice;
  final double stockValue;

  InventoryStockReport({
    this.name,
    this.category,
    this.purity,
    required this.grossWeight,
    required this.netWeight,
    required this.quantity,
    required this.purchasePrice,
    required this.stockValue,
  });

  factory InventoryStockReport.fromMap(Map<String, dynamic> map) {
    return InventoryStockReport(
      name: parseString(map['name']),
      category: parseString(map['category']),
      purity: parseString(map['purity']),
      grossWeight: parseDouble(map['grossWeight']),
      netWeight: parseDouble(map['netWeight']),
      quantity: parseInt(map['quantity']),
      purchasePrice: parseDouble(map['purchasePrice']),
      stockValue: parseDouble(map['stockValue']),
    );
  }
}

class InventoryMovementReport {
  final String? item;
  final String? action;
  final int quantity;
  final double weight;
  final int? referenceId;
  final String? createdOn;

  InventoryMovementReport({
    this.item,
    this.action,
    required this.quantity,
    required this.weight,
    this.referenceId,
    this.createdOn,
  });

  factory InventoryMovementReport.fromMap(Map<String, dynamic> map) {
    return InventoryMovementReport(
      item: parseString(map['item']),
      action: parseString(map['action']),
      quantity: parseInt(map['quantity']),
      weight: parseDouble(map['weight']),
      referenceId: parseIntOrNull(map['referenceId']),
      createdOn: parseString(map['createdOn']),
    );
  }
}

class ExpenseReport {
  final String? title;
  final String? category;
  final double amount;
  final String? expenseDate;

  ExpenseReport({
    this.title,
    this.category,
    required this.amount,
    this.expenseDate,
  });

  factory ExpenseReport.fromMap(Map<String, dynamic> map) {
    return ExpenseReport(
      title: parseString(map['title']),
      category: parseString(map['category']),
      amount: parseDouble(map['amount']),
      expenseDate: parseString(map['expenseDate']),
    );
  }
}

class ProfitReport {
  final double revenue;
  final double expenses;
  final double profit;

  ProfitReport({
    required this.revenue,
    required this.expenses,
    required this.profit,
  });
}

class CustomerPurchaseReport {
  final String? name;
  final int totalPurchases;
  final double totalAmount;
  final String? lastPurchase;

  CustomerPurchaseReport({
    this.name,
    required this.totalPurchases,
    required this.totalAmount,
    this.lastPurchase,
  });

  factory CustomerPurchaseReport.fromMap(Map<String, dynamic> map) {
    return CustomerPurchaseReport(
      name: parseString(map['name']),
      totalPurchases: parseInt(map['totalPurchases']),
      totalAmount: parseDouble(map['totalAmount']),
      lastPurchase: parseString(map['lastPurchase']),
    );
  }
}

class CustomerBalanceReport {
  final String? name;
  final double totalSales;
  final double totalPaid;
  final double remainingBalance;

  CustomerBalanceReport({
    this.name,
    required this.totalSales,
    required this.totalPaid,
    required this.remainingBalance,
  });

  factory CustomerBalanceReport.fromMap(Map<String, dynamic> map) {
    return CustomerBalanceReport(
      name: parseString(map['name']),
      totalSales: parseDouble(map['totalSales']),
      totalPaid: parseDouble(map['totalPaid']),
      remainingBalance: parseDouble(map['remainingBalance']),
    );
  }
}
