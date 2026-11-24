import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_routes.dart';
import '../../core/nav_targets.dart';
import '../../sync/sync_service.dart';
import 'trial_gate.dart';
import '../../design_system/components/command_palette.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/branch_provider.dart';
import '../categroy/add_category_modal.dart';
import '../categroy/category_screen.dart';
import '../custom-order/add_custom_order_modal.dart';
import '../custom-order/custom_orders_screen.dart';
import '../customer/add_customer_modal.dart';
import '../customer/customer_ledger_screen.dart';
import '../customer/customers_screen.dart';
import '../dashboard/dashboard.dart';
import '../exchange/add_exchange_modal.dart';
import '../exchange/exchange_screen.dart';
import '../expenses/add_expense_modal.dart';
import '../expenses/expenses_screen.dart';
import '../gold_lab/gold_lab_screen.dart';
import '../gold_rates/add_gold_rate_modal.dart';
import '../gold_rates/gold_rates_screen.dart';
import '../inventory/add_item_modal.dart';
import '../inventory/inventory_logs_screen.dart';
import '../inventory/inventory_screen.dart';
import '../inventory/tags_barcode_screen.dart';
import '../karigar/karigars_screen.dart';
import '../old_gold/add_old_gold_modal.dart';
import '../old_gold/old_gold_screen.dart';
import '../repairs/add_repair_modal.dart';
import '../repairs/repairs_screen.dart';
import '../reports/reports_screen.dart';
import '../sales/new_sale_screen.dart';
import '../sales/payments_screen.dart';
import '../sales/sales_history_screen.dart';
import '../settings/shop_settings_screen.dart';
import '../sync/sync_status_screen.dart';
import '../users/user_screen.dart';
import 'app_footer.dart';
import 'app_header.dart';
import 'app_sidebar.dart';

/// Desktop shell. Owns the selected-index navigation state, persists it
/// across launches, and exposes a global Cmd/Ctrl+K command palette plus a
/// few productivity shortcuts.
class MainLayout extends StatefulWidget {
  final Widget child;

  const MainLayout({super.key, required this.child});

  /// Opens the in-shell Customer Ledger (index 22) for [customerId], keeping
  /// the sidebar visible. No-op if this context is not under a [MainLayout].
  static void openCustomerLedger(BuildContext context, int? customerId) {
    context
        .findAncestorStateOfType<_MainLayoutState>()
        ?.openCustomerLedger(customerId);
  }

  /// Switches the shell to the screen at [index] (see `kNavTargets`). No-op
  /// if this context is not under a [MainLayout].
  static void goTo(BuildContext context, int index) {
    context.findAncestorStateOfType<_MainLayoutState>()?.changeScreen(index);
  }

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  static const String _prefsSelectedIndexKey = 'shell.selectedIndex';

  int selectedIndex = 0;
  bool _restored = false;
  int? _ledgerCustomerId;

  @override
  void initState() {
    super.initState();
    _restoreSelectedIndex();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<BranchProvider>().load();
    });
    // Header pill needs the waiting count before the first sync pass ends.
    SyncService.refreshPending();
  }

  Future<void> _restoreSelectedIndex() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final saved = prefs.getInt(_prefsSelectedIndexKey);
    setState(() {
      if (saved != null && navTargetForIndex(saved) != null) {
        selectedIndex = saved;
      }
      _restored = true;
    });
  }

  Future<void> _persistSelectedIndex(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsSelectedIndexKey, index);
  }

  void changeScreen(int index) {
    setState(() {
      selectedIndex = index;
      // Leaving the ledger via the sidebar clears the pinned customer so the
      // next visit starts on the picker (unless opened again from Customers).
      if (index != 22) _ledgerCustomerId = null;
    });
    _persistSelectedIndex(index);
    // Fresh KPIs whenever the operator returns to the dashboard.
    if (index == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<DashboardProvider>().loadDashboard(context);
      });
    }
  }

  void openCustomerLedger(int? customerId) {
    setState(() {
      _ledgerCustomerId = customerId;
      selectedIndex = 22;
    });
    _persistSelectedIndex(22);
  }

  Widget getScreen() {
    switch (selectedIndex) {
      case 0:
        return DashboardScreen(onMenuTap: changeScreen);
      case 1:
        return const NewSaleScreen();
      case 2:
        return const SalesHistoryScreen();
      case 3:
        return const PaymentsScreen();
      case 4:
        return const ExchangeScreen();
      case 5:
        return const OldGoldScreen();
      case 6:
        return const InventoryScreen();
      case 7:
        return const CategoriesScreen();
      case 8:
        return const TagsBarcodeScreen();
      case 9:
        return const InventoryLogsScreen();
      case 10:
        return const GoldRatesScreen();
      case 11:
        return const CustomersScreen();
      case 12:
        return const Center(child: Text('Installments Screen'));
      case 13:
        return const RepairsScreen();
      case 14:
        return const CustomOrdersScreen();
      case 15:
        return const KarigarsScreen();
      case 16:
        return const GoldLabScreen();
      case 17:
        return const ExpensesScreen();
      case 18:
        return const ReportsScreen();
      case 19:
        return const UsersScreen();
      case 20:
        return const ShopSettingsScreen();
      case 21:
        return const ShopSettingsScreen(
          initialTab: ShopSettingsTab.subscription,
        );
      case 22:
        return CustomerLedgerScreen(
          key: ValueKey(_ledgerCustomerId),
          customerId: _ledgerCustomerId,
        );
      case kSyncScreenIndex:
        return const SyncStatusScreen();
      default:
        return const Center(child: Text('Page Not Found'));
    }
  }

  // â”€â”€ Command palette â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  void _openCommandPalette() {
    final user = context.read<UserProvider>();
    final isOwner = user.currentUser?.role == 'owner';
    final commands = <CommandItem>[];

    // Quick "Start New Sale" is the standout primary command.
    if (isOwner || user.canCreate('Sales')) {
      commands.add(CommandItem(
        id: 'new-sale',
        title: 'Start a new sale',
        subtitle: 'Open the point-of-sale screen',
        icon: Icons.point_of_sale_rounded,
        group: 'Quick actions',
        keywords: const ['pos', 'sell', 'transaction', 'cart'],
        isPrimary: true,
        onRun: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NewSaleScreen()),
        ),
      ));
    }

    if (isOwner || user.canCreate('Customers')) {
      commands.add(CommandItem(
        id: 'add-customer',
        title: 'Add customer',
        icon: Icons.person_add_rounded,
        group: 'Quick actions',
        onRun: () => showDialog(
          context: context,
          builder: (_) => const AddCustomerModal(),
        ),
      ));
    }
    if (isOwner || user.canCreate('Inventory')) {
      commands.add(CommandItem(
        id: 'add-item',
        title: 'Add inventory item',
        icon: Icons.diamond_outlined,
        group: 'Quick actions',
        onRun: () => showDialog(
          context: context,
          builder: (_) => const AddItemModal(),
        ),
      ));
      commands.add(CommandItem(
        id: 'add-category',
        title: 'Add category',
        icon: Icons.category_outlined,
        group: 'Quick actions',
        onRun: () => showDialog(
          context: context,
          builder: (_) => const AddCategoryModal(),
        ),
      ));
      commands.add(CommandItem(
        id: 'update-gold-rate',
        title: 'Update gold rate',
        icon: Icons.attach_money_rounded,
        group: 'Quick actions',
        onRun: () => showDialog(
          context: context,
          builder: (_) => const AddGoldRateModal(),
        ),
      ));
    }
    if (isOwner || user.canCreate('Sales')) {
      commands.add(CommandItem(
        id: 'old-gold-purchase',
        title: 'Record old gold purchase',
        icon: Icons.workspace_premium_outlined,
        group: 'Quick actions',
        onRun: () => showDialog(
          context: context,
          builder: (_) => const AddOldGoldPurchaseModal(),
        ),
      ));
      commands.add(CommandItem(
        id: 'gold-exchange',
        title: 'Record gold exchange',
        icon: Icons.swap_horiz_rounded,
        group: 'Quick actions',
        onRun: () => showDialog(
          context: context,
          builder: (_) => const AddExchangeModal(),
        ),
      ));
    }
    if (isOwner || user.canCreate('Work')) {
      commands.add(CommandItem(
        id: 'add-repair',
        title: 'New repair',
        icon: Icons.build_outlined,
        group: 'Quick actions',
        onRun: () => showDialog(
          context: context,
          builder: (_) => const AddRepairModal(),
        ),
      ));
      commands.add(CommandItem(
        id: 'add-custom-order',
        title: 'New custom order',
        icon: Icons.design_services_outlined,
        group: 'Quick actions',
        onRun: () => showDialog(
          context: context,
          builder: (_) => const AddCustomOrderModal(),
        ),
      ));
    }
    if (isOwner || user.canCreate('Finance')) {
      commands.add(CommandItem(
        id: 'add-expense',
        title: 'Record expense',
        icon: Icons.money_off_outlined,
        group: 'Quick actions',
        onRun: () => showDialog(
          context: context,
          builder: (_) => const AddExpenseModal(),
        ),
      ));
    }

    // Navigation commands from the canonical registry.
    for (final t in kNavTargets) {
      if (t.requiresOwner && !isOwner) continue;
      if (t.module.isNotEmpty && !isOwner && !user.canRead(t.module)) continue;
      commands.add(CommandItem(
        id: 'nav-${t.index}',
        title: t.title,
        subtitle: t.group == null ? 'Go to dashboard' : 'Go to ${t.group}',
        icon: t.icon,
        group: 'Navigation',
        keywords: ['go to', 'open', ...t.keywords],
        onRun: () => changeScreen(t.index),
      ));
    }

    // Account
    commands.add(CommandItem(
      id: 'sign-out',
      title: 'Sign out',
      icon: Icons.logout_rounded,
      group: 'Account',
      onRun: () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        if (!mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.login,
          (route) => false,
        );
      },
    ));

    CommandPalette.show(context, commands: commands);
  }

  // â”€â”€ Build â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  @override
  Widget build(BuildContext context) {
    // Hold the first frame until we've consulted SharedPreferences â€” keeps
    // the user from briefly seeing the dashboard before being snapped to
    // their last screen.
    if (!_restored) {
      return const Scaffold(
        backgroundColor: DsColors.surface1,
        body: SizedBox.shrink(),
      );
    }

    return Scaffold(
      body: Shortcuts(
        shortcuts: <ShortcutActivator, Intent>{
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
              const _OpenPaletteIntent(),
          const SingleActivator(LogicalKeyboardKey.keyK, control: true):
              const _OpenPaletteIntent(),
          // Home â€” Cmd/Ctrl+H gets you back to dashboard fast.
          const SingleActivator(LogicalKeyboardKey.keyH, meta: true):
              const _GoToIntent(0),
          const SingleActivator(LogicalKeyboardKey.keyH, control: true):
              const _GoToIntent(0),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            _OpenPaletteIntent: CallbackAction<_OpenPaletteIntent>(
              onInvoke: (_) {
                _openCommandPalette();
                return null;
              },
            ),
            _GoToIntent: CallbackAction<_GoToIntent>(
              onInvoke: (intent) {
                changeScreen(intent.index);
                return null;
              },
            ),
          },
          child: Focus(
            autofocus: true,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  AppHeader(onOpenCommandPalette: _openCommandPalette),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppSidebar(
                          selectedIndex: selectedIndex,
                          onMenuTap: changeScreen,
                        ),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(
                              DsSpacing.xl,
                              DsSpacing.lg,
                              DsSpacing.xl,
                              DsSpacing.xl,
                            ),
                            color: DsColors.surface1,
                            child: TrialGate(child: getScreen()),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const AppFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// â”€â”€ Intents for global shortcuts â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _OpenPaletteIntent extends Intent {
  const _OpenPaletteIntent();
}

class _GoToIntent extends Intent {
  const _GoToIntent(this.index);
  final int index;
}
