import 'package:assan_jewel/core/app_messenger.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/providers/printer_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:provider/provider.dart';

import 'package:assan_jewel/core/app_pages.dart';
import 'package:assan_jewel/core/app_routes.dart';
import 'package:assan_jewel/core/app_theme.dart';

import 'package:assan_jewel/providers/network_provider.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/providers/user_provider.dart';
import 'package:assan_jewel/providers/settings_provider.dart';
import 'package:assan_jewel/providers/customer_provider.dart';
import 'package:assan_jewel/providers/category_provider.dart';
import 'package:assan_jewel/providers/gold_rate_provider.dart';
import 'package:assan_jewel/providers/inventory_provider.dart';
import 'package:assan_jewel/providers/exchange_provider.dart';
import 'package:assan_jewel/providers/old_gold_provider.dart';
import 'package:assan_jewel/providers/expense_provider.dart';
import 'package:assan_jewel/providers/customer_ledger_entry_provider.dart';
import 'package:assan_jewel/providers/repair_provider.dart';
import 'package:assan_jewel/providers/custom_order_provider.dart';
import 'package:assan_jewel/providers/karigar_provider.dart';
import 'package:assan_jewel/providers/sale_provider.dart';
import 'package:assan_jewel/providers/report_provider.dart';
import 'package:assan_jewel/providers/branch_provider.dart';
import 'package:assan_jewel/providers/sync_provider.dart';
import 'package:assan_jewel/providers/dashboard_provider.dart';

import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
 
  if (PlatformHelper.isDesktop) {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  runApp(const JewelleryApp());
}

class JewelleryApp extends StatelessWidget {
  const JewelleryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SubscriptionProvider()),
        ChangeNotifierProvider(create: (_) => NetworkProvider()),
        ChangeNotifierProvider(create: (_) => SyncProvider()),
        ChangeNotifierProvider(create: (_) => ReportProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
        ChangeNotifierProvider(create: (_) => PrinterProvider()),
        ChangeNotifierProvider(create: (_) => BranchProvider()),

        ChangeNotifierProxyProvider<SubscriptionProvider, UserProvider>(
          create: (context) =>
              UserProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? UserProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, SettingsProvider>(
          create: (context) =>
              SettingsProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? SettingsProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, CustomerProvider>(
          create: (context) =>
              CustomerProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? CustomerProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, CategoryProvider>(
          create: (context) =>
              CategoryProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? CategoryProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, GoldRateProvider>(
          create: (context) =>
              GoldRateProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? GoldRateProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, InventoryProvider>(
          create: (context) =>
              InventoryProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) =>
              previous ?? InventoryProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, ExchangeProvider>(
          create: (context) =>
              ExchangeProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? ExchangeProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, OldGoldProvider>(
          create: (context) =>
              OldGoldProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? OldGoldProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, ExpenseProvider>(
          create: (context) =>
              ExpenseProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? ExpenseProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider,
            CustomerLedgerEntryProvider>(
          create: (context) =>
              CustomerLedgerEntryProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) =>
              previous ?? CustomerLedgerEntryProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, RepairProvider>(
          create: (context) =>
              RepairProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? RepairProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, CustomOrderProvider>(
          create: (context) =>
              CustomOrderProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) =>
              previous ?? CustomOrderProvider(sub),
        ),

        ChangeNotifierProxyProvider<SubscriptionProvider, KarigarProvider>(
          create: (context) =>
              KarigarProvider(context.read<SubscriptionProvider>()),
          update: (context, sub, previous) => previous ?? KarigarProvider(sub),
        ),

        ChangeNotifierProxyProvider2<
          SubscriptionProvider,
          InventoryProvider,
          SaleProvider
        >(
          create: (context) => SaleProvider(
            context.read<SubscriptionProvider>(),
            context.read<InventoryProvider>(),
          ),
          update: (context, sub, inv, previous) =>
              previous ?? SaleProvider(sub, inv),
        ),
      ],

      child: ScreenUtilInit(
        designSize: PlatformHelper.isDesktop
            ? const Size(1440, 900)
            : const Size(375, 812),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (context, child) {
          context.read<UserProvider>().loadCurrentUser();
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: "Jewellery Manager",
            theme: AppTheme.lightTheme,
            initialRoute: AppRoutes.splash,
            routes: AppPages.routes,
            // Prominent, colour-coded snackbars app-wide (IMP-03).
            builder: (context, child) =>
                AppScaffoldMessenger(child: child ?? const SizedBox()),
          );
        },
      ),
    );
  }
}
