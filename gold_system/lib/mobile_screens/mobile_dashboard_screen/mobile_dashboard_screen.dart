import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/app_routes.dart';
import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../core/gold_calc.dart';
import '../../../screens/dashboard/gold_rate_card.dart';
import '../../../screens/widgets/permission_guard.dart';

import '../mobile_custom_order_screens/mobile_add_custom_order_modal.dart';
import '../mobile_customer_screen/mobile_add_customer_modal.dart';
import '../mobile_exchange_screen/mobile_add_exchange_modal.dart';
import '../mobile_expenses_screens/mobile_add_expense_modal.dart';
import '../mobile_inventory_screens/mobile_add_item_modal.dart';
import '../mobile_old_rates_screen/mobile_add_old_gold_purchase_modal.dart';
import '../mobile_repairs_screen/mobile_add_repair_modal.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import '../widgets/mobile_screen_guide.dart';

/// Modern Atelier mobile dashboard. Modular sections (gold rates banner,
/// quick actions, today stats, tables, ops & finance cards) stacked in
/// a refreshable scroll. Same providers, same business logic — only
/// the surface changed.
class MobileDashboardScreen extends StatefulWidget {
  const MobileDashboardScreen({super.key, this.onMenuTap});

  final Function(int)? onMenuTap;

  @override
  State<MobileDashboardScreen> createState() => _MobileDashboardScreenState();
}

class _MobileDashboardScreenState extends State<MobileDashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late Connectivity _connectivity;
  late Stream<List<ConnectivityResult>> _connectivityStream;
  List<ConnectivityResult> _currentConnectivity = [];

  @override
  void initState() {
    super.initState();
    _connectivity = Connectivity();
    _connectivityStream = _connectivity.onConnectivityChanged;
    _initConnectivity();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DashboardProvider>().loadDashboard(context);
      context.read<SettingsProvider>().loadSettings();
    });
  }

  Future<void> _initConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      if (!mounted) return;
      setState(() => _currentConnectivity = result);
    } catch (e) {
      debugPrint('Connectivity error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();

    return StreamBuilder<List<ConnectivityResult>>(
      stream: _connectivityStream,
      initialData: _currentConnectivity,
      builder: (context, snapshot) {
        final results = snapshot.data ?? [];
        final isOnline = results.isNotEmpty &&
            results.every((r) => r != ConnectivityResult.none);

        return MobileScaffold(
          scaffoldKey: _scaffoldKey,
          drawer: const MobileDrawer(activeMenu: 'Dashboard'),
          title: 'Dashboard',
          subtitle: dashboard.isViewingToday
              ? 'Today at a glance'
              : 'Viewing ${DateFormat('d MMM yyyy').format(dashboard.selectedDate)}',
          onMenu: () => _scaffoldKey.currentState?.openDrawer(),
          actions: [
            IconButton(
              tooltip: 'Pick date',
              icon: Icon(
                Icons.calendar_today_rounded,
                color: dashboard.isViewingToday
                    ? DsColors.textSecondary
                    : DsColors.gold700,
                size: 20,
              ),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: dashboard.selectedDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  helpText: 'View dashboard for date',
                );
                if (picked == null || !context.mounted) return;
                await context
                    .read<DashboardProvider>()
                    .setSelectedDate(context, picked);
              },
            ),
            _ConnectivityChip(online: isOnline),
            MobileScreenGuide.actionFor(context, ScreenGuides.dashboard),
          ],
          body: dashboard.isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  color: DsColors.gold500,
                  onRefresh: () => context
                      .read<DashboardProvider>()
                      .loadDashboard(context),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(
                      DsSpacing.lg,
                      DsSpacing.lg,
                      DsSpacing.lg,
                      DsSpacing.xxl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!dashboard.isViewingToday) ...[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => context
                                  .read<DashboardProvider>()
                                  .selectToday(context),
                              icon: const Icon(Icons.today_rounded, size: 16),
                              label: const Text('Back to today'),
                            ),
                          ),
                          const SizedBox(height: DsSpacing.sm),
                        ],
                        _ShopSetupAlert(),
                        _GoldRatesBanner(dashboard: dashboard),
                        const SizedBox(height: DsSpacing.xl),
                        _SectionTitle('Quick actions'),
                        const SizedBox(height: DsSpacing.md),
                        _quickActions(),
                        const SizedBox(height: DsSpacing.xl),
                        _SectionTitle(
                          dashboard.isViewingToday
                              ? "Today's overview"
                              : '${DateFormat('d MMM').format(dashboard.selectedDate)} overview',
                        ),
                        const SizedBox(height: DsSpacing.md),
                        _overviewStats(dashboard),
                        const SizedBox(height: DsSpacing.xl),
                        _SectionTitle('Stock by category'),
                        const SizedBox(height: DsSpacing.md),
                        _MobileCategoryList(dashboard: dashboard),
                        const SizedBox(height: DsSpacing.xl),
                        _SectionTitle('Inventory & sales'),
                        const SizedBox(height: DsSpacing.md),
                        _lowStockCard(dashboard),
                        const SizedBox(height: DsSpacing.md),
                        _latestSalesCard(dashboard),
                        const SizedBox(height: DsSpacing.md),
                        _topCustomersCard(dashboard),
                        const SizedBox(height: DsSpacing.xl),
                        _SectionTitle('Operations'),
                        const SizedBox(height: DsSpacing.md),
                        _pendingWorkCard(dashboard),
                        const SizedBox(height: DsSpacing.md),
                        _oldGoldCard(dashboard),
                        const SizedBox(height: DsSpacing.xl),
                        _SectionTitle('Customers & finance'),
                        const SizedBox(height: DsSpacing.md),
                        _customerInsights(dashboard),
                        const SizedBox(height: DsSpacing.md),
                        _monthlyFinancial(dashboard),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }

  // ─── Quick actions ─────────────────────────────────────────────────
  Future<void> _openQuickSheet(WidgetBuilder builder) async {
    final dashboard = context.read<DashboardProvider>();
    await MobileSheetShell.show(context, builder: builder);
    if (!mounted) return;
    await dashboard.loadDashboard(context);
  }

  Widget _quickActions() {
    final actions = <_QuickActionData>[
      _QuickActionData(
        title: 'New sale',
        icon: Icons.shopping_bag_outlined,
        module: 'Sales',
        permission: PermissionAction.create,
        onTap: () => Navigator.pushNamed(context, AppRoutes.newSaleScreen),
      ),
      _QuickActionData(
        title: 'Customer',
        icon: Icons.person_add_alt_1_outlined,
        module: 'Customers',
        permission: PermissionAction.create,
        onTap: () => _openQuickSheet(
          (_) => const MobileAddCustomerModal(),
        ),
      ),
      _QuickActionData(
        title: 'Inventory',
        icon: Icons.diamond_outlined,
        module: 'Inventory',
        permission: PermissionAction.create,
        onTap: () => _openQuickSheet(
          (_) => const MobileAddItemModal(),
        ),
      ),
      _QuickActionData(
        title: 'Expense',
        icon: Icons.account_balance_wallet_outlined,
        module: 'Finance',
        permission: PermissionAction.create,
        onTap: () => _openQuickSheet(
          (_) => const MobileAddExpenseModal(),
        ),
      ),
      _QuickActionData(
        title: 'Old gold',
        icon: Icons.workspace_premium_outlined,
        module: 'Sales',
        permission: PermissionAction.create,
        onTap: () => _openQuickSheet(
          (_) => const MobileAddOldGoldPurchaseModal(),
        ),
      ),
      _QuickActionData(
        title: 'Exchange',
        icon: Icons.swap_horiz_rounded,
        module: 'Sales',
        permission: PermissionAction.create,
        onTap: () => _openQuickSheet(
          (_) => const MobileAddExchangeModal(),
        ),
      ),
      _QuickActionData(
        title: 'Repair',
        icon: Icons.build_outlined,
        module: 'Work',
        permission: PermissionAction.create,
        onTap: () => _openQuickSheet(
          (_) => const MobileAddRepairModal(),
        ),
      ),
      _QuickActionData(
        title: 'Custom',
        icon: Icons.design_services_outlined,
        module: 'Work',
        permission: PermissionAction.create,
        onTap: () => _openQuickSheet(
          (_) => const MobileAddCustomOrderModal(),
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final cross = c.maxWidth < 360 ? 3 : 4;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cross,
            crossAxisSpacing: DsSpacing.sm,
            mainAxisSpacing: DsSpacing.sm,
            childAspectRatio: 0.95,
          ),
          itemCount: actions.length,
          itemBuilder: (_, i) => PermissionGuard(
            module: actions[i].module,
            action: actions[i].permission,
            child: _QuickActionTile(data: actions[i]),
          ),
        );
      },
    );
  }

  // ─── Overview stats (stock + day KPIs) ─────────────────────────────
  Widget _overviewStats(DashboardProvider d) {
    final stats = <_StatData>[
      _StatData(
        label: 'Gold in shop',
        value: d.isLoading
            ? '—'
            : '${GoldCalc.trimWeight(d.totalGoldWeight)} g',
        icon: Icons.scale_rounded,
        tone: DsColors.gold600,
      ),
      _StatData(
        label: 'Purchase value',
        value: d.isLoading
            ? '—'
            : 'Rs ${d.totalPurchaseValue.toStringAsFixed(0)}',
        icon: Icons.account_balance_wallet_rounded,
        tone: DsColors.gold700,
      ),
      _StatData(
        label: 'Sales amount',
        value: 'Rs ${d.todaySalesAmount.toStringAsFixed(0)}',
        icon: Icons.payments_outlined,
        tone: DsColors.success,
      ),
      _StatData(
        label: 'Sales count',
        value: d.todaySalesCount.toString(),
        icon: Icons.shopping_bag_outlined,
        tone: DsColors.gold600,
      ),
      _StatData(
        label: 'Payments',
        value: 'Rs ${d.todayPayments.toStringAsFixed(0)}',
        icon: Icons.receipt_long_outlined,
        tone: DsColors.warning,
      ),
      _StatData(
        label: 'Expenses',
        value: 'Rs ${d.todayExpenses.toStringAsFixed(0)}',
        icon: Icons.trending_down_rounded,
        tone: DsColors.danger,
      ),
      _StatData(
        label: 'Profit',
        value: 'Rs ${d.todayProfit.toStringAsFixed(0)}',
        icon: Icons.trending_up_rounded,
        tone: DsColors.gold700,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: DsSpacing.sm,
        mainAxisSpacing: DsSpacing.sm,
        childAspectRatio: 1.75,
      ),
      itemCount: stats.length,
      itemBuilder: (_, i) => _StatTile(data: stats[i]),
    );
  }

  // ─── Table cards ───────────────────────────────────────────────────
  Widget _lowStockCard(DashboardProvider d) {
    return _DashboardCard(
      title: 'Low stock items',
      icon: Icons.warning_amber_rounded,
      iconTone: DsColors.danger,
      child: d.lowStockProducts.isEmpty
          ? _EmptyHint(text: 'All items are well stocked.')
          : Column(
              children: [
                for (final item in d.lowStockProducts)
                  _DashboardRow(
                    leading: Text(
                      item.name ?? '—',
                      style: DsType.bodyStrong(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    middle: Text(
                      '${item.netWeight}g',
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: DsColors.danger.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${item.quantity}',
                        style: DsType.smallStrong(color: DsColors.danger),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _latestSalesCard(DashboardProvider d) {
    return _DashboardCard(
      title: 'Latest sales',
      icon: Icons.history_rounded,
      iconTone: DsColors.gold600,
      child: d.latestSales.isEmpty
          ? _EmptyHint(text: 'No sales yet.')
          : Column(
              children: [
                for (final sale in d.latestSales)
                  _DashboardRow(
                    leading: Text(
                      d.customerNames[sale.customerId] ?? 'Unknown',
                      style: DsType.bodyStrong(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    middle: Text(
                      sale.createdOn?.split('T').first ?? '—',
                      style: DsType.small(color: DsColors.textSecondary),
                    ),
                    trailing: Text(
                      'Rs ${sale.totalAmount ?? 0}',
                      style: DsType.bodyStrong(color: DsColors.success),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _topCustomersCard(DashboardProvider d) {
    return _DashboardCard(
      title: 'Top customers',
      icon: Icons.star_outline_rounded,
      iconTone: DsColors.warning,
      child: d.topSellingItems.isEmpty
          ? _EmptyHint(text: 'No customer data yet.')
          : Column(
              children: [
                for (final sale in d.topSellingItems)
                  _DashboardRow(
                    leading: Text(
                      d.customerNames[sale.customerId] ?? 'Unknown',
                      style: DsType.bodyStrong(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Text(
                      'Rs ${sale.totalAmount ?? 0}',
                      style: DsType.bodyStrong(),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _pendingWorkCard(DashboardProvider d) {
    return _DashboardCard(
      title: 'Pending work',
      icon: Icons.assignment_outlined,
      iconTone: DsColors.gold600,
      child: Column(
        children: [
          _InfoRow(
            label: 'Pending repairs',
            value: d.pendingRepairs.toString(),
            icon: Icons.build_outlined,
            tone: DsColors.gold700,
          ),
          const Divider(color: DsColors.divider, height: DsSpacing.lg),
          _InfoRow(
            label: 'Custom orders',
            value: d.pendingCustomOrders.toString(),
            icon: Icons.design_services_outlined,
            tone: DsColors.gold500,
          ),
        ],
      ),
    );
  }

  Widget _oldGoldCard(DashboardProvider d) {
    return _DashboardCard(
      title: 'Old gold today',
      icon: Icons.account_balance_outlined,
      iconTone: DsColors.gold700,
      child: Column(
        children: [
          _InfoRow(
            label: 'Transactions',
            value: d.oldGoldTransactionsToday.toString(),
            icon: Icons.swap_horiz_rounded,
            tone: DsColors.gold600,
          ),
          const Divider(color: DsColors.divider, height: DsSpacing.lg),
          _InfoRow(
            label: 'Total weight',
            value: '${d.oldGoldWeightToday} g',
            icon: Icons.scale_outlined,
            tone: DsColors.gold500,
          ),
          const Divider(color: DsColors.divider, height: DsSpacing.lg),
          _InfoRow(
            label: 'Exchanges',
            value: d.exchangesToday.toString(),
            icon: Icons.compare_arrows_rounded,
            tone: DsColors.gold600,
          ),
        ],
      ),
    );
  }

  Widget _customerInsights(DashboardProvider d) {
    return _DashboardCard(
      title: 'Customer insights',
      icon: Icons.people_outline_rounded,
      iconTone: DsColors.gold600,
      child: Column(
        children: [
          _InfoRow(
            label: 'Total customers',
            value: d.totalCustomers.toString(),
            icon: Icons.people_outline_rounded,
            tone: DsColors.gold600,
          ),
          const Divider(color: DsColors.divider, height: DsSpacing.lg),
          _InfoRow(
            label: 'With active balance',
            value: d.customersWithBalance.toString(),
            icon: Icons.person_outline_rounded,
            tone: DsColors.warning,
          ),
          const Divider(color: DsColors.divider, height: DsSpacing.lg),
          _InfoRow(
            label: 'Pending balance',
            value: 'Rs ${d.totalPendingBalance.toStringAsFixed(0)}',
            icon: Icons.account_balance_wallet_outlined,
            tone: DsColors.danger,
          ),
        ],
      ),
    );
  }

  Widget _monthlyFinancial(DashboardProvider d) {
    return _DashboardCard(
      title: 'Overall summary',
      icon: Icons.account_balance_wallet_rounded,
      iconTone: DsColors.gold700,
      child: Column(
        children: [
          _InfoRow(
            label: 'Revenue',
            value: 'Rs ${d.overallRevenue.toStringAsFixed(0)}',
            icon: Icons.trending_up_rounded,
            tone: DsColors.success,
          ),
          const Divider(color: DsColors.divider, height: DsSpacing.lg),
          _InfoRow(
            label: 'Expenses',
            value: 'Rs ${d.overallExpenses.toStringAsFixed(0)}',
            icon: Icons.trending_down_rounded,
            tone: DsColors.danger,
          ),
          const Divider(color: DsColors.divider, height: DsSpacing.lg),
          _InfoRow(
            label: 'Net profit',
            value: 'Rs ${d.overallProfit.toStringAsFixed(0)}',
            icon: Icons.savings_outlined,
            tone: DsColors.gold700,
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────
// Supporting widgets
// ────────────────────────────────────────────────────────────────────

class _ConnectivityChip extends StatelessWidget {
  const _ConnectivityChip({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    final color = online ? DsColors.success : DsColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            online ? 'Online' : 'Offline',
            style: DsType.label(color: color),
          ),
        ],
      ),
    );
  }
}

class _ShopSetupAlert extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, s, _) {
        if (!s.isInitialized || s.isLoading) return const SizedBox.shrink();
        if (s.isShopSetupComplete) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: DsSpacing.lg),
          child: Container(
            padding: const EdgeInsets.all(DsSpacing.md),
            decoration: BoxDecoration(
              color: DsColors.warning.withValues(alpha: .12),
              borderRadius: DsRadius.mdR,
              border: Border(
                left: BorderSide(color: DsColors.warning, width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: DsColors.warning,
                      size: 18,
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Complete shop setup',
                            style: DsType.bodyStrong(),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s.setupMessage,
                            style: DsType.small(
                              color: DsColors.textSecondary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DsSpacing.sm),
                AppButton.secondary(
                  label: 'Set up now',
                  icon: Icons.arrow_forward_rounded,
                  size: AppButtonSize.sm,
                  fullWidth: true,
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.shopSettingsScreen,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Rate strip. Mirrors the desktop rate desk: today's rates, how they moved
/// against the last recorded day, and a tap to set today's rate.
class _GoldRatesBanner extends StatelessWidget {
  const _GoldRatesBanner({required this.dashboard});
  final DashboardProvider dashboard;

  static final _dayFmt = DateFormat('d MMM');

  double? get _change {
    final prev = dashboard.previousRate?.rate24k ?? 0;
    if (prev <= 0 || dashboard.goldRate24k <= 0) return null;
    return dashboard.goldRate24k - prev;
  }

  @override
  Widget build(BuildContext context) {
    final change = _change;
    return InkWell(
      onTap: () => UpdateGoldRateDialog.show(context),
      borderRadius: DsRadius.lgR,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _banner(context, change),
          if (!dashboard.hasTodayRate) ...[
            const SizedBox(height: DsSpacing.sm),
            Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 14,
                  color: DsColors.warning,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    dashboard.previousRateDate == null
                        ? 'No gold rate recorded yet — tap to set one.'
                        : "Today's rate is not set; still pricing at the "
                            '${_dayFmt.format(dashboard.previousRateDate!)} '
                            'rate. Tap to update.',
                    style: DsType.small(color: DsColors.warning),
                  ),
                ),
              ],
            ),
          ] else if (change != null) ...[
            const SizedBox(height: DsSpacing.sm),
            Row(
              children: [
                Icon(
                  change.abs() < 0.5
                      ? Icons.remove_rounded
                      : change > 0
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                  size: 14,
                  color: change.abs() < 0.5
                      ? DsColors.textSecondary
                      : change > 0
                          ? DsColors.success
                          : DsColors.danger,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    change.abs() < 0.5
                        ? '24K unchanged since '
                            '${dashboard.previousRateDate == null ? 'the last rate' : _dayFmt.format(dashboard.previousRateDate!)}'
                        : '24K ${change > 0 ? 'up' : 'down'} Rs '
                            '${change.abs().toStringAsFixed(0)} vs '
                            '${dashboard.previousRateDate == null ? 'the last rate' : _dayFmt.format(dashboard.previousRateDate!)}',
                    style: DsType.small(color: DsColors.textSecondary),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _banner(BuildContext context, double? change) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.lg,
        vertical: DsSpacing.md,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [DsColors.ink900, DsColors.ink800],
        ),
        borderRadius: DsRadius.lgR,
        boxShadow: [
          BoxShadow(
            color: DsColors.ink900.withValues(alpha: .2),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: DsColors.gold500.withValues(alpha: .18),
              borderRadius: DsRadius.smR,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.show_chart_rounded,
              color: DsColors.gold400,
              size: 18,
            ),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _RateItem(label: '24K', rate: dashboard.goldRate24k),
                Container(
                  width: 1,
                  height: 30,
                  color: Colors.white.withValues(alpha: .12),
                ),
                _RateItem(label: '22K', rate: dashboard.goldRate22k),
                Container(
                  width: 1,
                  height: 30,
                  color: Colors.white.withValues(alpha: .12),
                ),
                _RateItem(label: '21K', rate: dashboard.goldRate21k),
                Container(
                  width: 1,
                  height: 30,
                  color: Colors.white.withValues(alpha: .12),
                ),
                _RateItem(
                  label: 'Silver',
                  rate: dashboard.silverRate,
                ),
              ],
            ),
          ),
          const SizedBox(width: DsSpacing.sm),
          const Icon(
            Icons.edit_rounded,
            size: 15,
            color: DsColors.gold400,
          ),
        ],
      ),
    );
  }
}

class _RateItem extends StatelessWidget {
  const _RateItem({required this.label, required this.rate});
  final String label;
  final double rate;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: DsType.label(color: Colors.white60),
        ),
        const SizedBox(height: 2),
        Text(
          'Rs ${rate.toStringAsFixed(0)}',
          style: DsType.bodyStrong(color: Colors.white),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(text, style: DsType.h3()),
    );
  }
}

class _QuickActionData {
  const _QuickActionData({
    required this.title,
    required this.icon,
    required this.module,
    required this.permission,
    required this.onTap,
  });
  final String title;
  final IconData icon;
  final String module;
  final PermissionAction permission;
  final VoidCallback onTap;
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.data});
  final _QuickActionData data;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: DsRadius.mdR,
      onTap: data.onTap,
      child: Container(
        padding: const EdgeInsets.all(DsSpacing.sm),
        decoration: BoxDecoration(
          color: DsColors.surface0,
          borderRadius: DsRadius.mdR,
          border: Border.all(color: DsColors.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: DsColors.gold500.withValues(alpha: .14),
                borderRadius: DsRadius.smR,
              ),
              alignment: Alignment.center,
              child: Icon(data.icon, color: DsColors.gold700, size: 20),
            ),
            const SizedBox(height: DsSpacing.xs + 2),
            Text(
              data.title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DsType.smallStrong(),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatData {
  const _StatData({
    required this.label,
    required this.value,
    required this.icon,
    required this.tone,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color tone;
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.data, this.fullWidth = false});
  final _StatData data;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(DsSpacing.md),
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  data.label,
                  style: DsType.label(color: DsColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: data.tone.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(data.icon, color: data.tone, size: 14),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm),
          Text(
            data.value,
            style: DsType.h3(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.title,
    required this.icon,
    required this.iconTone,
    required this.child,
  });
  final String title;
  final IconData icon;
  final Color iconTone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: iconTone.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: iconTone, size: 16),
                ),
                const SizedBox(width: DsSpacing.sm),
                Text(title, style: DsType.bodyStrong()),
              ],
            ),
          ),
          const Divider(color: DsColors.divider, height: 1),
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _DashboardRow extends StatelessWidget {
  const _DashboardRow({
    required this.leading,
    this.middle,
    required this.trailing,
  });
  final Widget leading;
  final Widget? middle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs + 2),
      child: Row(
        children: [
          Expanded(flex: 4, child: leading),
          if (middle != null)
            Expanded(flex: 3, child: middle!),
          trailing,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.tone,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: tone.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, color: tone, size: 14),
        ),
        const SizedBox(width: DsSpacing.sm),
        Expanded(
          child: Text(
            label,
            style: DsType.body(color: DsColors.textSecondary),
          ),
        ),
        Text(value, style: DsType.bodyStrong()),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.sm),
      child: Text(
        text,
        style: DsType.small(color: DsColors.textSecondary),
      ),
    );
  }
}

/// Compact stock-by-category list for the phone: the same figures as the
/// desktop cards, stacked so they stay readable on a narrow screen.
class _MobileCategoryList extends StatelessWidget {
  const _MobileCategoryList({required this.dashboard});

  final DashboardProvider dashboard;

  static final _money = NumberFormat.decimalPattern();

  @override
  Widget build(BuildContext context) {
    final stats = dashboard.categoryStats;
    if (stats.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(DsSpacing.lg),
        child: Text(
          'No stock to summarise yet. Add categories and inventory items to '
          'see them broken down here.',
          style: DsType.small(color: DsColors.textSecondary),
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.lg,
        vertical: DsSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: DsColors.divider),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: DsSpacing.md),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: DsColors.gold50,
                      borderRadius: DsRadius.smR,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.category_rounded,
                      size: 16,
                      color: DsColors.gold700,
                    ),
                  ),
                  const SizedBox(width: DsSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                stats[i].name,
                                style: DsType.bodyStrong(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (stats[i].lowStockCount > 0)
                              AppChip(
                                label: '${stats[i].lowStockCount} low',
                                tone: AppChipTone.warning,
                                dense: true,
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${stats[i].productCount} '
                          '${stats[i].productCount == 1 ? "product" : "products"}'
                          ' · ${stats[i].totalQuantity} pcs'
                          ' · ${GoldCalc.trimWeight(stats[i].totalWeight)} g',
                          style: DsType.small(color: DsColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: DsSpacing.sm),
                  Text(
                    _money.format(stats[i].stockValue.round()),
                    style: DsType.mono(size: 13, weight: FontWeight.w600)
                        .copyWith(color: DsColors.gold700),
                  ),
                ],
              ),
            ),
          ],
          const Divider(height: 1, color: DsColors.divider),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: DsSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Purchase value',
                    style: DsType.bodyStrong(),
                  ),
                ),
                Text(
                  _money.format(dashboard.totalPurchaseValue.round()),
                  style: DsType.mono(size: 14, weight: FontWeight.w700)
                      .copyWith(color: DsColors.gold700),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: DsSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Retail value',
                    style: DsType.small(color: DsColors.textSecondary),
                  ),
                ),
                Text(
                  _money.format(dashboard.totalStockValue.round()),
                  style: DsType.mono(size: 13, weight: FontWeight.w600)
                      .copyWith(color: DsColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
