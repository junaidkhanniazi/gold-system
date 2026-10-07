class ApiConstants {
  static const String baseUrl = "https://jewellery.goftechsolutions.com/api/v1";
  static const String baseImageUrl = "https://jewellery.goftechsolutions.com";

  // ================= AUTH =================
  static const String register = '$baseUrl/auth/register';
  static const String login = '$baseUrl/auth/login';

  // ================= USERS =================
  static const String users = '$baseUrl/users';
  static const String createUser = '$baseUrl/users';
  static const String updateUser = '$baseUrl/users';
  static const String deleteUser = '$baseUrl/users';

  // ================= PERMISSIONS =================
  static const String permissions = '$baseUrl/permissions';

  // ================= ACCOUNT (self-service) =================
  static const String account = "$baseUrl/account";
  static const String accountProfile = "$baseUrl/account/profile";
  static const String accountPassword = "$baseUrl/account/password";

  // ================= SUBSCRIPTIONS =================
  static const String subscriptionPlans = "$baseUrl/subscriptions/plans";
  static const String subscriptionMe = "$baseUrl/subscriptions/me";
  static const String subscriptionStatus = "$baseUrl/subscriptions/status";
  static const String subscriptionUpgrade = "$baseUrl/subscriptions/upgrade";
  static const String subscriptionRenew = "$baseUrl/subscriptions/renew";
  static const String subscriptionHistory = "$baseUrl/subscriptions/history";

  // ================= BRANCHES =================
  // Used by RemoteBranchService (file exists; UI wiring still commented).
  static const String branches = '$baseUrl/branches';

  // ================= SETTINGS =================
  static const String settings = "$baseUrl/settings";

  // ================= CUSTOMERS =================
  static const String customers = "$baseUrl/customers";
  static const String createCustomer = "$baseUrl/customers";
  static const String updateCustomer = "$baseUrl/customers";
  static const String deleteCustomer = "$baseUrl/customers";

  // ================= CATEGORIES =================
  static const String categories = "$baseUrl/categories";
  static const String createCategory = "$baseUrl/categories";
  static const String updateCategory = "$baseUrl/categories";
  static const String deleteCategory = "$baseUrl/categories";

  // ================= KARIGARS =================
  static const String karigars = "$baseUrl/karigars";
  static const String createKarigar = "$baseUrl/karigars";
  static const String updateKarigar = "$baseUrl/karigars";
  static const String deleteKarigar = "$baseUrl/karigars";

  // ================= GOLD RATES =================
  static const String goldRates = "$baseUrl/gold-rates";
  static const String createGoldRate = "$baseUrl/gold-rates";
  static const String updateGoldRate = "$baseUrl/gold-rates";
  static const String deleteGoldRate = "$baseUrl/gold-rates";

  // ================= INVENTORY ITEMS =================
  static const String items = "$baseUrl/items";
  static const String createItem = "$baseUrl/items";
  static const String updateItem = "$baseUrl/items";
  static const String deleteItem = "$baseUrl/items";

  // ================= ITEM IMAGES =================
  static const String itemImages = "$baseUrl/items";
  static const String deleteItemImage = "$baseUrl/items/images";

  // ================= INVENTORY LOGS =================
  static const String inventoryLogs = "$baseUrl/items/logs/all";
  static const String createInventoryLog = "$baseUrl/items/logs";

  // ================= SALES =================
  static const String sales = "$baseUrl/sales";
  static const String createSale = "$baseUrl/sales";
  static const String updateSale = "$baseUrl/sales";
  static const String deleteSale = "$baseUrl/sales";

  // ================= SALE DETAILS =================
  static const String saleDetails = "$baseUrl/sales";

  // ================= GOLD EXCHANGES =================
  static const String exchanges = "$baseUrl/exchanges";
  static const String createExchange = "$baseUrl/exchanges";
  static const String updateExchange = "$baseUrl/exchanges";
  static const String deleteExchange = "$baseUrl/exchanges";

  // ================= OLD GOLD PURCHASES =================
  static const String oldGoldPurchases = "$baseUrl/old-gold";
  static const String createOldGoldPurchase = "$baseUrl/old-gold";
  static const String updateOldGoldPurchase = "$baseUrl/old-gold";
  static const String deleteOldGoldPurchase = "$baseUrl/old-gold";

  // ================= EXPENSES =================
  static const String expenses = "$baseUrl/expenses";
  static const String createExpense = "$baseUrl/expenses";
  static const String updateExpense = "$baseUrl/expenses";
  static const String deleteExpense = "$baseUrl/expenses";

  // ================= CUSTOMER LEDGER ENTRIES (manual khata) =================
  static const String customerLedgerEntries = "$baseUrl/customer-ledger-entries";
  static const String createCustomerLedgerEntry = "$baseUrl/customer-ledger-entries";
  static const String deleteCustomerLedgerEntry = "$baseUrl/customer-ledger-entries";

  // ================= REPAIRS =================
  static const String repairs = "$baseUrl/repairs";
  static const String createRepair = "$baseUrl/repairs";
  static const String updateRepair = "$baseUrl/repairs";
  static const String deleteRepair = "$baseUrl/repairs";

  // ================= CUSTOM ORDERS =================
  static const String customOrders = "$baseUrl/custom-orders";
  static const String createCustomOrder = "$baseUrl/custom-orders";
  static const String updateCustomOrder = "$baseUrl/custom-orders";
  static const String deleteCustomOrder = "$baseUrl/custom-orders";

  // ================= SYNC =================
  static const String syncFull = "$baseUrl/sync/full";

  // ================= APP RELEASES (desktop auto-update) =================
  static const String releaseLatest = "$baseUrl/releases/latest";
  static const String releaseDownload = "$baseUrl/releases/download";
}
