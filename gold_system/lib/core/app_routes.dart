import 'package:flutter/material.dart';
import 'package:assan_jewel/mobile_screens/mobile_auth_screens/remote_register_screen.dart';
import 'package:assan_jewel/mobile_screens/mobile_customer_screen/mobile_customer_screens.dart';
import 'package:assan_jewel/mobile_screens/mobile_exchange_screen/mobile_exchange_screen.dart';
import 'package:assan_jewel/mobile_screens/mobile_old_rates_screen/mobile_old_gold_screen.dart';
import 'package:assan_jewel/mobile_screens/mobile_repairs_screen/mobile_repairs_screen.dart';
import 'package:assan_jewel/mobile_screens/mobile_sales_screen/mobile_new_sale_screen.dart';
import 'package:assan_jewel/mobile_screens/mobile_sales_screen/mobile_payments_screen.dart';
import 'package:assan_jewel/mobile_screens/mobile_sales_screen/mobile_sales_history_screen.dart';
import 'package:assan_jewel/mobile_screens/mobile_settings_screen/mobile_shop_settings_screen.dart';
import 'package:assan_jewel/mobile_screens/mobile_user_screens/mobile_users_screen.dart';
import 'package:assan_jewel/mobile_screens/mobile_custom_order_screens/mobile_custom_orders_screen.dart'; // ✅ NEW
import 'package:assan_jewel/screens/users/user_screen.dart';

// --- PLATFORM HELPER ---
import 'platform_helper.dart';

// --- DESKTOP SCREENS IMPORT ---
import '../screens/splash/splash_screen_desktop.dart';
import '../screens/auth_screens/login_screen.dart';
import '../screens/auth_screens/remote_register_screen.dart';
import '../screens/dashboard/dashboard.dart';
import '../screens/sales/new_sale_screen.dart';
import '../screens/sales/payments_screen.dart';
import '../screens/sales/sales_history_screen.dart';
import '../screens/inventory/inventory_screen.dart';
import '../screens/inventory/inventory_logs_screen.dart';
import '../screens/inventory/tags_barcode_screen.dart';
import '../screens/categroy/category_screen.dart';
import '../screens/karigar/karigars_screen.dart';
import '../screens/old_gold/old_gold_screen.dart';
import '../screens/repairs/repairs_screen.dart';
import '../screens/exchange/exchange_screen.dart';
import '../screens/gold_rates/gold_rates_screen.dart';
import '../screens/expenses/expenses_screen.dart';
import '../screens/reports/reports_screen.dart';
import '../screens/customer/customer_ledger_screen.dart';
import '../screens/customer/customers_screen.dart';
import '../screens/gold_lab/gold_lab_screen.dart';
import '../screens/settings/shop_settings_screen.dart';
import '../screens/subcriptions/pricing_plans_screen.dart';
import '../screens/subcriptions/subscription_management_screen.dart';
import '../screens/custom-order/custom_orders_screen.dart'; // ✅ NEW

// --- MOBILE SCREENS IMPORT ---
import '../mobile_screens/mobile_splash_screens/mobile_splash_screen.dart';
import '../mobile_screens/mobile_auth_screens/mobile_login_screen.dart';
import '../mobile_screens/mobile_dashboard_screen/mobile_dashboard_screen.dart';
import '../mobile_screens/mobile_inventory_screens/mobile_inventory_screen.dart';
import '../mobile_screens/mobile_inventory_screens/mobile_inventory_logs_screen.dart';
import '../mobile_screens/mobile_inventory_screens/mobile_tags_barcode_screen.dart';
import '../mobile_screens/mobile_category_screens/mobile_category_screens.dart';
import '../mobile_screens/mobile_karigar_screens/mobile_karigars_screen.dart';
import '../mobile_screens/mobile_gold_rates_screens/mobile_gold_rates_screen.dart';
import '../mobile_screens/mobile_expenses_screens/mobile_expenses_screen.dart';
import '../mobile_screens/mobile_reports_screens/mobile_reports_screen.dart';
import '../mobile_screens/mobile_subscriptions_screens/mobile_pricing_plans_screen.dart';
import '../mobile_screens/mobile_subscriptions_screens/mobile_subscription_management_screen.dart';

class AppRoutes {
  /// ---------------- ROUTE CONSTANTS ----------------

  // Auth & System
  static const String splash = '/';
  static const String login = '/login';
  static const String remoteRegister = '/remoteRegisterScreen';
  // Core App
  static const String dashboardScreen = '/dashboard-screen';

  // Sales Module
  static const String newSaleScreen = '/newSaleScreen';
  static const String paymentsScreen = '/paymentsScreen';
  static const String salesHistoryScreen = '/salesHistoryScreen';

  // Inventory Module
  static const String inventoryScreen = '/inventoryScreen';
  static const String inventoryLogsScreen = '/inventoryLogsScreen';
  static const String tagsBarcodeScreen = '/tagsBarcodeScreen';
  static const String categoryScreen = '/categoryScreen';

  // Jewelry Specific Modules
  static const String karigarsScreen = '/karigarsScreen';
  static const String oldGoldScreen = '/oldGoldScreen';
  static const String repairsScreen = '/repairsScreen';
  static const String exchangeScreen = '/exchangeScreen';
  static const String goldRatesScreen = '/goldRatesScreen';

  // Finance & People
  static const String expensesScreen = '/expensesScreen';
  static const String reportsScreen = '/reportsScreen';
  static const String userScreen = '/userScreen';
  static const String customersScreen = '/customersScreen';
  static const String customerLedgerScreen = '/customerLedgerScreen';
  static const String goldLabScreen = '/goldLabScreen';

  // Work Module
  static const String customOrdersScreen = '/customOrdersScreen'; // ✅ NEW

  // Settings & Subs
  static const String shopSettingsScreen = '/shopSettingsScreen';
  static const String pricingPlansScreen = '/pricingPlansScreen';
  static const String subscriptionManagementScreen =
      '/subscriptionManagementScreen';

  /// ---------------- ROUTE MAP ----------------
  static Map<String, WidgetBuilder> getRoutes() {
    return {
      /// SPLASH & AUTH
      splash: (context) => PlatformHelper.isDesktop
          ? const SplashScreen()
          : const MobileSplashScreen(),
      login: (context) => PlatformHelper.isDesktop
          ? const LoginScreen()
          : const MobileLoginScreen(),
      remoteRegister: (context) => PlatformHelper.isDesktop
          ? const RemoteRegisterScreen()
          : const MobileRemoteRegisterScreen(),

         /// DASHBOARD
           dashboardScreen: (context) => PlatformHelper.isDesktop
          ? DashboardScreen(onMenuTap: (_) {})
          : const MobileDashboardScreen(),

      /// SALES & TRANSACTIONS
      newSaleScreen: (context) => PlatformHelper.isDesktop
          ? const NewSaleScreen()
          : const MobileNewSaleScreen(),
      paymentsScreen: (context) => PlatformHelper.isDesktop
          ? const PaymentsScreen()
          : const MobilePaymentsScreen(),
      salesHistoryScreen: (context) => PlatformHelper.isDesktop
          ? const SalesHistoryScreen()
          : const MobileSalesHistoryScreen(),

      /// INVENTORY & STOCK
      inventoryScreen: (context) => PlatformHelper.isDesktop
          ? const InventoryScreen()
          : const MobileInventoryScreen(),
      inventoryLogsScreen: (context) => PlatformHelper.isDesktop
          ? const InventoryLogsScreen()
          : const MobileInventoryLogsScreen(),
      tagsBarcodeScreen: (context) => PlatformHelper.isDesktop
          ? const TagsBarcodeScreen()
          : const MobileTagsBarcodeScreen(),
      categoryScreen: (context) => PlatformHelper.isDesktop
          ? const CategoriesScreen()
          : const MobileCategoryScreens(),

      /// JEWELRY SPECIFIC WORKFLOWS
      karigarsScreen: (context) => PlatformHelper.isDesktop
          ? const KarigarsScreen()
          : const MobileKarigarsScreen(),
      oldGoldScreen: (context) => PlatformHelper.isDesktop
          ? const OldGoldScreen()
          : const MobileOldGoldScreen(),
      repairsScreen: (context) => PlatformHelper.isDesktop
          ? const RepairsScreen()
          : const MobileRepairsScreen(),
      exchangeScreen: (context) => PlatformHelper.isDesktop
          ? const ExchangeScreen()
          : const MobileExchangeScreen(),
      goldRatesScreen: (context) => PlatformHelper.isDesktop
          ? const GoldRatesScreen()
          : const MobileGoldRatesScreen(),

      /// WORK MODULE ✅ NEW
      customOrdersScreen: (context) => PlatformHelper.isDesktop
          ? const CustomOrdersScreen()
          : const MobileCustomOrdersScreen(),

      /// FINANCE, REPORTS & STAKEHOLDERS
      expensesScreen: (context) => PlatformHelper.isDesktop
          ? const ExpensesScreen()
          : const MobileExpensesScreen(),
      reportsScreen: (context) => PlatformHelper.isDesktop
          ? const ReportsScreen()
          : const MobileReportsScreen(),
      userScreen: (context) => PlatformHelper.isDesktop
          ? const UsersScreen()
          : const MobileUsersScreen(),
      customersScreen: (context) => PlatformHelper.isDesktop
          ? const CustomersScreen()
          : const MobileCustomerScreens(),

      /// LEDGER & LAB
      /// Desktop-shell screens with no Scaffold of their own; on mobile they
      /// get one (app bar + back button) or they render broken.
      customerLedgerScreen: (context) => PlatformHelper.isDesktop
          ? const CustomerLedgerScreen()
          : const _MobileShell(
              title: 'Customer Ledger', child: CustomerLedgerScreen()),
      goldLabScreen: (context) => PlatformHelper.isDesktop
          ? const GoldLabScreen()
          : const _MobileShell(title: 'Gold Lab', child: GoldLabScreen()),

      /// CONFIGURATION & BILLING
      shopSettingsScreen: (context) => PlatformHelper.isDesktop
          ? const ShopSettingsScreen()
          : const MobileShopSettingsScreen(),
      pricingPlansScreen: (context) => PlatformHelper.isDesktop
          ? const PricingPlansScreen()
          : const MobilePricingPlansScreen(),
      subscriptionManagementScreen: (context) => PlatformHelper.isDesktop
          ? const SubscriptionManagementScreen()
          : const MobileSubscriptionManagementScreen(),
    };
  }
}

/// Gives a desktop-only screen a mobile Scaffold, app bar and safe padding.
class _MobileShell extends StatelessWidget {
  const _MobileShell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: child,
        ),
      ),
    );
  }
}
