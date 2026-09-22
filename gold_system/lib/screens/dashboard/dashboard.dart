import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/gold_calc.dart';
import 'package:provider/provider.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/app_update_service.dart';
import '../widgets/app_update_dialog.dart';
import '../custom-order/add_custom_order_modal.dart';
import '../customer/add_customer_modal.dart';
import '../exchange/add_exchange_modal.dart';
import '../expenses/add_expense_modal.dart';
import '../inventory/add_item_modal.dart';
import '../old_gold/add_old_gold_modal.dart';
import '../repairs/add_repair_modal.dart';
import '../sales/new_sale_screen.dart';
import '../widgets/permission_guard.dart';
import 'gold_rate_card.dart';

/// Modern Atelier dashboard. Business behaviors preserved:
/// • Loads via `DashboardProvider.loadDashboard(context)` on first frame.
/// • Setup-incomplete banner navigates to Shop Settings via [onMenuTap]`(20)`.
/// • Quick-action modals are identical to the legacy screen.
/// • Every action button is wrapped in [PermissionGuard] with the same
///   module + action pair as before.
class DashboardScreen extends StatefulWidget {
  final void Function(int) onMenuTap;

  const DashboardScreen({super.key, required this.onMenuTap});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static final _numberFmt = NumberFormat.decimalPattern();
  static final _dateFmt = DateFormat('EEEE, d MMM yyyy');
  static final _shortDateFmt = DateFormat('d MMM');

  static bool _updateChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DashboardProvider>().loadDashboard(context);
      context.read<SettingsProvider>().loadSettings();
      _maybeCheckForUpdate();
    });
  }

  // Fire-and-forget update check the first time the dashboard mounts in
  // a session. Silently no-ops on any failure so the user can still use
  // the app if the update server is unreachable.
  Future<void> _maybeCheckForUpdate() async {
    if (_updateChecked) return;
    _updateChecked = true;
    final info = await AppUpdateService.check();
    if (!mounted || !info.available) return;
    // Small delay so the dashboard paints first.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    AppUpdateDialog.show(context, info);
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final settings = context.watch<SettingsProvider>();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.xs,
        DsSpacing.xs,
        DsSpacing.xs,
        DsSpacing.x3l,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: _greeting(),
            subtitle: dashboard.isViewingToday
                ? _dateFmt.format(DateTime.now())
                : 'Viewing ${_dateFmt.format(dashboard.selectedDate)}',
            padding: const EdgeInsets.only(bottom: DsSpacing.xl),
            actions: [
              _DashboardDateSelector(dashboard: dashboard),
              const SizedBox(width: DsSpacing.sm),
              // The full-width "Start a new sale" hero gave way to the rate
              // desk, so the POS keeps a one-click entry point here (and
              // Ctrl+N still works from anywhere in the shell).
              PermissionGuard(
                module: 'Sales',
                action: PermissionAction.create,
                child: AppButton.primary(
                  label: 'New sale',
                  icon: Icons.point_of_sale_rounded,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NewSaleScreen()),
                  ),
                ),
              ),
              const SizedBox(width: DsSpacing.sm),
              ScreenGuides.dashboard,
            ],
          ),

          if (_shouldShowSetupBanner(settings)) ...[
            _SetupBanner(
              message: settings.setupMessage,
              onSetup: () => widget.onMenuTap(20),
            ),
            const SizedBox(height: DsSpacing.xl),
          ],

          // ── HERO ROW: Gold rate desk + Pending today ───────────────────
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 980;
              final rateDesk = GoldRateDeskCard(dashboard: dashboard);
              if (isWide) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 3, child: rateDesk),
                      const SizedBox(width: DsSpacing.lg),
                      Expanded(flex: 2, child: _PendingTodayCard(dashboard)),
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  rateDesk,
                  const SizedBox(height: DsSpacing.lg),
                  _PendingTodayCard(dashboard),
                ],
              );
            },
          ),
          const SizedBox(height: DsSpacing.xxl),

          // ── OVERVIEW KPIs (stock + day performance, one compact grid) ──
          Section(
            title: dashboard.isViewingToday
                ? "Today's overview"
                : '${DateFormat('d MMM').format(dashboard.selectedDate)} overview',
            child: _OverviewStatsGrid(
              dashboard: dashboard,
              isLoading: dashboard.isLoading,
            ),
          ),

          // ── CATEGORY BREAKDOWN ─────────────────────────────────────────
          Section(
            title: 'Stock by category',
            child: _CategoryGrid(
              stats: dashboard.categoryStats,
              totalValue: dashboard.totalStockValue,
              isLoading: dashboard.isLoading,
              onOpenInventory: () => widget.onMenuTap(6),
            ),
          ),

          // ── QUICK ACTIONS ──────────────────────────────────────────────
          Section(
            title: 'Quick actions',
            child: _QuickActions(),
          ),

          // ── LOW STOCK + LATEST SALES ───────────────────────────────────
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 980;
              final lowStock = _LowStockCard(dashboard, isLoading: dashboard.isLoading);
              final latest = _LatestSalesCard(dashboard, fmt: _shortDateFmt, isLoading: dashboard.isLoading);
              if (isWide) {
                // Avoid IntrinsicHeight here: DataTable's intrinsic height is
                // slightly shorter than its laid-out height, which caused a
                // ~12px bottom RenderFlex overflow when both cards were stretched.
                return Padding(
                  padding: const EdgeInsets.only(bottom: DsSpacing.xxl),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: lowStock),
                      const SizedBox(width: DsSpacing.lg),
                      Expanded(child: latest),
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: DsSpacing.xxl),
                child: Column(children: [
                  lowStock,
                  const SizedBox(height: DsSpacing.lg),
                  latest,
                ]),
              );
            },
          ),

          // ── GOLD RATES / INSIGHTS / OLD GOLD ───────────────────────────
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 980;
              final cards = [
                // The rate card that used to sit here is now the hero rate
                // desk, so this slot shows what the stock itself is worth.
                _InventoryValueCard(dashboard),
                _CustomerInsightsCard(dashboard),
                _OldGoldTodayCard(dashboard),
              ];
              if (isWide) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: DsSpacing.xxl),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < cards.length; i++) ...[
                          if (i > 0) const SizedBox(width: DsSpacing.lg),
                          Expanded(child: cards[i]),
                        ],
                      ],
                    ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: DsSpacing.xxl),
                child: Column(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: DsSpacing.lg),
                      cards[i],
                    ],
                  ],
                ),
              );
            },
          ),

          // ── TOP SELLING ────────────────────────────────────────────────
          Section(
            title: 'Top selling',
            child: _TopSellingCard(dashboard, isLoading: dashboard.isLoading),
          ),

          // ── OVERALL FINANCIAL ──────────────────────────────────────────
          Section(
            title: 'Overall summary',
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: StatCard(
                      compact: true,
                      label: 'Revenue',
                      value: _fmt(dashboard.overallRevenue),
                      mono: true,
                      icon: Icons.trending_up_rounded,
                    ),
                  ),
                  const SizedBox(width: DsSpacing.md),
                  Expanded(
                    child: StatCard(
                      compact: true,
                      label: 'Expenses',
                      value: _fmt(dashboard.overallExpenses),
                      mono: true,
                      icon: Icons.money_off_rounded,
                    ),
                  ),
                  const SizedBox(width: DsSpacing.md),
                  Expanded(
                    child: StatCard(
                      compact: true,
                      label: 'Profit',
                      value: _fmt(dashboard.overallProfit),
                      mono: true,
                      icon: Icons.savings_rounded,
                      tone: dashboard.overallProfit < 0
                          ? DsColors.danger
                          : DsColors.gold500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _shouldShowSetupBanner(SettingsProvider s) {
    if (!s.isInitialized) return false;
    if (s.isLoading) return false;
    return s.settings == null;
  }

  String _greeting() {
    final hr = DateTime.now().hour;
    if (hr < 5) return 'Good night';
    if (hr < 12) return 'Good morning';
    if (hr < 17) return 'Good afternoon';
    if (hr < 21) return 'Good evening';
    return 'Good night';
  }

  static String _fmt(num? v) {
    if (v == null) return '0';
    final n = v.round();
    return _numberFmt.format(n);
  }
}

// ════════════════════════════════════════════════════════════════════════
//  DATE SELECTOR
// ════════════════════════════════════════════════════════════════════════
class _DashboardDateSelector extends StatelessWidget {
  const _DashboardDateSelector({required this.dashboard});
  final DashboardProvider dashboard;

  static final _chipFmt = DateFormat('d MMM yyyy');

  @override
  Widget build(BuildContext context) {
    final label = dashboard.isViewingToday
        ? 'Today'
        : _chipFmt.format(dashboard.selectedDate);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppButton.secondary(
          label: label,
          icon: Icons.calendar_today_rounded,
          size: AppButtonSize.sm,
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: dashboard.selectedDate,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
              helpText: 'View dashboard for date',
            );
            if (picked == null || !context.mounted) return;
            await context.read<DashboardProvider>().setSelectedDate(
                  context,
                  picked,
                );
          },
        ),
        if (!dashboard.isViewingToday) ...[
          const SizedBox(width: DsSpacing.sm),
          AppButton.ghost(
            label: 'Today',
            icon: Icons.today_rounded,
            size: AppButtonSize.sm,
            onPressed: () =>
                context.read<DashboardProvider>().selectToday(context),
          ),
        ],
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
//  STOCK ASSET CARDS
// ════════════════════════════════════════════════════════════════════════
// ════════════════════════════════════════════════════════════════════════
//  OVERVIEW STATS GRID (stock + day KPIs, compact)
// ════════════════════════════════════════════════════════════════════════
class _OverviewStatsGrid extends StatelessWidget {
  const _OverviewStatsGrid({
    required this.dashboard,
    required this.isLoading,
  });

  final DashboardProvider dashboard;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final jewelleryWeight = dashboard.jewelleryGoldWeight;
    final jewelleryValue = dashboard.jewelleryPurchaseValue;
    final oldWeight = dashboard.oldGoldWeightOnHand;
    final oldValue = dashboard.oldGoldPurchaseValue;

    final stats = <Widget>[
      StatCard(
        compact: true,
        label: 'Gold in shop',
        value: isLoading
            ? '—'
            : '${GoldCalc.trimWeight(dashboard.totalGoldWeight)} g',
        mono: true,
        icon: Icons.scale_rounded,
        tone: DsColors.gold500,
        delta:
            'Jew ${GoldCalc.trimWeight(jewelleryWeight)}g'
            ' · Old ${GoldCalc.trimWeight(oldWeight)}g',
        deltaTrend: StatTrend.flat,
      ),
      StatCard(
        compact: true,
        label: 'Purchase value',
        value: isLoading
            ? '—'
            : _DashboardScreenState._fmt(dashboard.totalPurchaseValue),
        mono: true,
        icon: Icons.account_balance_wallet_rounded,
        tone: DsColors.gold500,
        delta:
            'Jew ${_DashboardScreenState._fmt(jewelleryValue)}'
            ' · Old ${_DashboardScreenState._fmt(oldValue)}',
        deltaTrend: StatTrend.flat,
      ),
      StatCard(
        compact: true,
        label: 'Sales amount',
        value: _DashboardScreenState._fmt(dashboard.todaySalesAmount),
        mono: true,
        icon: Icons.shopping_bag_rounded,
        tone: DsColors.gold500,
      ),
      StatCard(
        compact: true,
        label: 'Payments',
        value: _DashboardScreenState._fmt(dashboard.todayPayments),
        mono: true,
        icon: Icons.payments_rounded,
      ),
      StatCard(
        compact: true,
        label: 'Expenses',
        value: _DashboardScreenState._fmt(dashboard.todayExpenses),
        mono: true,
        icon: Icons.money_off_rounded,
      ),
      StatCard(
        compact: true,
        label: 'Profit',
        value: _DashboardScreenState._fmt(dashboard.todayProfit),
        mono: true,
        icon: dashboard.todayProfit < 0
            ? Icons.trending_down_rounded
            : Icons.trending_up_rounded,
      ),
      StatCard(
        compact: true,
        label: 'Sales count',
        value: '${dashboard.todaySalesCount}',
        mono: true,
        icon: Icons.receipt_long_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final crossAxisCount = w >= 1280
            ? 7
            : w >= 980
                ? 4
                : w >= 640
                    ? 3
                    : 2;
        // Compact cards: wider aspect so they read shorter.
        final aspect = w >= 1280 ? 1.55 : w >= 980 ? 1.7 : 1.85;
        return GridView.count(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: DsSpacing.md,
          crossAxisSpacing: DsSpacing.md,
          childAspectRatio: aspect,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: stats,
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
//  SETUP BANNER
// ════════════════════════════════════════════════════════════════════════
class _SetupBanner extends StatelessWidget {
  const _SetupBanner({required this.message, required this.onSetup});

  final String message;
  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      variant: AppCardVariant.outlined,
      tone: DsColors.warning,
      padding: const EdgeInsets.all(DsSpacing.xl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: DsColors.warningSoft,
              borderRadius: DsRadius.mdR,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.warning_amber_rounded,
              color: DsColors.warning,
              size: 20,
            ),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Complete shop setup', style: DsType.h3()),
                const SizedBox(height: 2),
                Text(
                  message.isEmpty
                      ? 'Add your shop details to start selling and tracking inventory.'
                      : message,
                  style: DsType.body(color: DsColors.textSecondary),
                ),
                const SizedBox(height: DsSpacing.sm),
                Text(
                  'دکان کی ترتیبات مکمل کریں',
                  style: DsType.urdu(color: DsColors.textSecondary, size: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: DsSpacing.lg),
          AppButton.primary(
            label: 'Set up now',
            icon: Icons.arrow_forward_rounded,
            onPressed: onSetup,
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
//  PENDING TODAY
// ════════════════════════════════════════════════════════════════════════
class _PendingTodayCard extends StatelessWidget {
  const _PendingTodayCard(this.dashboard);
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  dashboard.isViewingToday ? 'Pending today' : 'Pending work',
                  style: DsType.label(color: DsColors.textSecondary),
                ),
              ),
              AppChip(
                label: '${_total(dashboard)} open',
                tone: AppChipTone.gold,
                showDot: true,
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.lg),
          _row(Icons.build_rounded, 'Repairs', dashboard.pendingRepairs),
          const Divider(height: DsSpacing.xl + DsSpacing.sm),
          _row(Icons.design_services_rounded, 'Custom orders', dashboard.pendingCustomOrders),
          const Divider(height: DsSpacing.xl + DsSpacing.sm),
          _row(
            Icons.workspace_premium_rounded,
            dashboard.isViewingToday ? 'Old gold today' : 'Old gold that day',
            dashboard.oldGoldTransactionsToday,
          ),
        ],
      ),
    );
  }

  int _total(DashboardProvider d) =>
      d.pendingRepairs + d.pendingCustomOrders + d.oldGoldTransactionsToday;

  Widget _row(IconData icon, String label, int count) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: DsColors.gold50,
            borderRadius: DsRadius.smR,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 16, color: DsColors.gold700),
        ),
        const SizedBox(width: DsSpacing.md),
        Expanded(child: Text(label, style: DsType.body())),
        Text(
          '$count',
          style: DsType.mono(size: 16, weight: FontWeight.w600)
              .copyWith(color: count == 0 ? DsColors.textSecondary : DsColors.ink900),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
//  QUICK ACTIONS
// ════════════════════════════════════════════════════════════════════════
class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ActionGroup(
          label: 'Record transaction',
          children: [
            _ActionButton(
              module: 'Sales',
              icon: Icons.workspace_premium_rounded,
              label: 'Old gold',
              builder: (_) => const AddOldGoldPurchaseModal(),
            ),
            _ActionButton(
              module: 'Sales',
              icon: Icons.swap_horiz_rounded,
              label: 'Gold exchange',
              builder: (_) => const AddExchangeModal(),
            ),
            _ActionButton(
              module: 'Work',
              icon: Icons.build_rounded,
              label: 'Repair',
              builder: (_) => const AddRepairModal(),
            ),
            _ActionButton(
              module: 'Work',
              icon: Icons.design_services_rounded,
              label: 'Custom order',
              builder: (_) => const AddCustomOrderModal(),
            ),
          ],
        ),
        const SizedBox(height: DsSpacing.lg),
        _ActionGroup(
          label: 'Add to system',
          children: [
            _ActionButton(
              module: 'Customers',
              icon: Icons.person_add_rounded,
              label: 'Customer',
              builder: (_) => const AddCustomerModal(),
            ),
            _ActionButton(
              module: 'Inventory',
              icon: Icons.diamond_rounded,
              label: 'Inventory item',
              builder: (_) => const AddItemModal(),
            ),
            _ActionButton(
              module: 'Finance',
              icon: Icons.receipt_rounded,
              label: 'Expense',
              builder: (_) => const AddExpenseModal(),
            ),
          ],
        ),
      ],
    );
  }
}

class _ActionGroup extends StatelessWidget {
  const _ActionGroup({required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 156,
          child: Text(
            label.toUpperCase(),
            style: DsType.label(color: DsColors.textSecondary),
          ),
        ),
        const SizedBox(width: DsSpacing.md),
        Expanded(
          child: Wrap(
            spacing: DsSpacing.sm,
            runSpacing: DsSpacing.sm,
            children: children,
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.module,
    required this.icon,
    required this.label,
    required this.builder,
  });

  final String module;
  final IconData icon;
  final String label;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return PermissionGuard(
      module: module,
      action: PermissionAction.create,
      child: AppButton.secondary(
        label: label,
        icon: icon,
        onPressed: () async {
          final dashboard = context.read<DashboardProvider>();
          await showDialog(context: context, builder: builder);
          if (!context.mounted) return;
          // Refresh KPIs (incl. jewellery + old-gold asset cards) after any
          // quick-action dialog — cancel still reloads cheaply from local DB.
          await dashboard.loadDashboard(context);
        },
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
//  TABLE CARDS
// ════════════════════════════════════════════════════════════════════════
class _LowStockCard extends StatelessWidget {
  const _LowStockCard(this.dashboard, {required this.isLoading});
  final DashboardProvider dashboard;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final items = dashboard.lowStockProducts.take(6).toList();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.lg, DsSpacing.lg, DsSpacing.lg, DsSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            title: 'Low stock items',
            subtitle: items.isEmpty ? null : '${dashboard.lowStockProducts.length} need restocking',
            badge: items.isEmpty
                ? null
                : const AppChip(
                    label: 'Action needed',
                    tone: AppChipTone.warning,
                  ),
          ),
          const SizedBox(height: DsSpacing.md),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: DsSpacing.lg),
              child: SkeletonRows(rowCount: 4),
            )
          else if (items.isEmpty)
            const EmptyState.inline(
              icon: Icons.check_circle_outline_rounded,
              title: 'Inventory looks healthy',
              body: 'Nothing is running low right now.',
            )
          else
            Theme(
              data: Theme.of(context).copyWith(
                dataTableTheme: Theme.of(context).dataTableTheme.copyWith(
                  horizontalMargin: 0,
                ),
              ),
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('ITEM')),
                  DataColumn(label: Text('WEIGHT')),
                  DataColumn(label: Text('QTY')),
                ],
                rows: [
                  for (final item in items)
                    DataRow(cells: [
                      DataCell(Text(item.name ?? '—')),
                      DataCell(Text(
                        '${item.netWeight ?? 0} g',
                        style: DsType.mono(),
                      )),
                      DataCell(_QtyChip(qty: item.quantity ?? 0)),
                    ]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _QtyChip extends StatelessWidget {
  const _QtyChip({required this.qty});
  final int qty;
  @override
  Widget build(BuildContext context) {
    final AppChipTone tone = qty <= 1
        ? AppChipTone.danger
        : qty <= 3
            ? AppChipTone.warning
            : AppChipTone.neutral;
    return AppChip(label: '$qty', tone: tone, dense: true);
  }
}

class _LatestSalesCard extends StatelessWidget {
  const _LatestSalesCard(this.dashboard, {required this.fmt, required this.isLoading});
  final DashboardProvider dashboard;
  final DateFormat fmt;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final sales = dashboard.latestSales.take(6).toList();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.lg, DsSpacing.lg, DsSpacing.lg, DsSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            title: 'Latest sales',
            subtitle: sales.isEmpty ? null : 'Last ${sales.length} transactions',
          ),
          const SizedBox(height: DsSpacing.md),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: DsSpacing.lg),
              child: SkeletonRows(rowCount: 4),
            )
          else if (sales.isEmpty)
            const EmptyState.inline(
              icon: Icons.receipt_long_rounded,
              title: 'No sales yet',
              body: 'New sales will appear here in real time.',
            )
          else
            Theme(
              data: Theme.of(context).copyWith(
                dataTableTheme: Theme.of(context).dataTableTheme.copyWith(
                  horizontalMargin: 0,
                ),
              ),
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('CUSTOMER')),
                  DataColumn(label: Text('AMOUNT')),
                  DataColumn(label: Text('DATE')),
                ],
                rows: [
                  for (final sale in sales)
                    DataRow(cells: [
                      DataCell(Text(
                        dashboard.customerNames[sale.customerId] ?? 'Walk-in',
                      )),
                      DataCell(Text(
                        _DashboardScreenState._fmt(sale.totalAmount ?? 0),
                        style: DsType.mono(),
                      )),
                      DataCell(Text(
                        sale.createdOn != null
                            ? fmt.format(DateTime.parse(sale.createdOn!))
                            : '—',
                        style: DsType.small(color: DsColors.textSecondary),
                      )),
                    ]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
//  INFO CARDS
// ════════════════════════════════════════════════════════════════════════
/// What the stock on the shelves is worth right now. Took the slot the
/// gold-rate card used to occupy, which the hero rate desk now covers.
class _InventoryValueCard extends StatelessWidget {
  const _InventoryValueCard(this.dashboard);
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            title: 'Inventory',
            subtitle: dashboard.isViewingToday
                ? 'On hand right now'
                : 'Past date — stock totals are 0 (no history)',
          ),
          const SizedBox(height: DsSpacing.md),
          _line('Products', '${dashboard.totalInventoryItems}'),
          const Divider(height: DsSpacing.xl),
          _line(
            'Jewellery weight',
            '${GoldCalc.trimWeight(dashboard.jewelleryGoldWeight)} g',
          ),
          const Divider(height: DsSpacing.xl),
          _line(
            'Old gold weight',
            '${GoldCalc.trimWeight(dashboard.oldGoldWeightOnHand)} g',
          ),
          const Divider(height: DsSpacing.xl),
          _line(
            'Total metal',
            '${GoldCalc.trimWeight(dashboard.totalGoldWeight)} g',
            tone: DsColors.gold700,
          ),
          const Divider(height: DsSpacing.xl),
          _line(
            'Purchase value',
            _DashboardScreenState._fmt(dashboard.totalPurchaseValue),
            tone: DsColors.gold700,
          ),
          const Divider(height: DsSpacing.xl),
          _line(
            'Retail value',
            _DashboardScreenState._fmt(dashboard.totalStockValue),
          ),
          const Divider(height: DsSpacing.xl),
          _line(
            'Low stock',
            '${dashboard.lowStockItems}',
            tone: dashboard.lowStockItems > 0 ? DsColors.warning : null,
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value, {Color? tone}) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: DsType.body(color: DsColors.textSecondary)),
        ),
        Text(
          value,
          style: DsType.mono(size: 15, weight: FontWeight.w600)
              .copyWith(color: tone ?? DsColors.ink900),
        ),
      ],
    );
  }
}


class _CustomerInsightsCard extends StatelessWidget {
  const _CustomerInsightsCard(this.dashboard);
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(title: 'Customers'),
          const SizedBox(height: DsSpacing.md),
          _line('Total customers', '${dashboard.totalCustomers}'),
          const Divider(height: DsSpacing.xl),
          _line('With balance', '${dashboard.customersWithBalance}'),
          const Divider(height: DsSpacing.xl),
          _line(
            'Pending balance',
            _DashboardScreenState._fmt(dashboard.totalPendingBalance),
            tone: dashboard.totalPendingBalance > 0
                ? DsColors.warning
                : null,
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value, {Color? tone}) {
    return Row(
      children: [
        Expanded(child: Text(label, style: DsType.body(color: DsColors.textSecondary))),
        Text(
          value,
          style: DsType.mono(size: 15, weight: FontWeight.w600)
              .copyWith(color: tone ?? DsColors.ink900),
        ),
      ],
    );
  }
}

class _OldGoldTodayCard extends StatelessWidget {
  const _OldGoldTodayCard(this.dashboard);
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(title: 'Old gold today'),
          const SizedBox(height: DsSpacing.md),
          _line('Transactions', '${dashboard.oldGoldTransactionsToday}'),
          const Divider(height: DsSpacing.xl),
          _line('Weight collected', '${dashboard.oldGoldWeightToday} g'),
          const Divider(height: DsSpacing.xl),
          _line('Exchanges', '${dashboard.exchangesToday}'),
        ],
      ),
    );
  }

  Widget _line(String label, String value) {
    return Row(
      children: [
        Expanded(child: Text(label, style: DsType.body(color: DsColors.textSecondary))),
        Text(value, style: DsType.mono(size: 15, weight: FontWeight.w600)),
      ],
    );
  }
}

class _TopSellingCard extends StatelessWidget {
  const _TopSellingCard(this.dashboard, {required this.isLoading});
  final DashboardProvider dashboard;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final items = dashboard.topSellingItems.take(6).toList();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.lg, DsSpacing.lg, DsSpacing.lg, DsSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: DsSpacing.lg),
              child: SkeletonRows(rowCount: 4),
            )
          else if (items.isEmpty)
            const EmptyState.inline(
              icon: Icons.star_outline_rounded,
              title: 'No top-selling data yet',
              body: 'As you log sales, your best-performing customers will surface here.',
            )
          else
            Theme(
              data: Theme.of(context).copyWith(
                dataTableTheme: Theme.of(context).dataTableTheme.copyWith(
                  horizontalMargin: 0,
                ),
              ),
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('CUSTOMER')),
                  DataColumn(label: Text('AMOUNT')),
                ],
                rows: [
                  for (final sale in items)
                    DataRow(cells: [
                      DataCell(Text(
                        dashboard.customerNames[sale.customerId] ?? 'Walk-in',
                      )),
                      DataCell(Text(
                        _DashboardScreenState._fmt(sale.totalAmount ?? 0),
                        style: DsType.mono(),
                      )),
                    ]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.title, this.subtitle, this.badge});
  final String title;
  final String? subtitle;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: DsType.h3()),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: DsType.small(color: DsColors.textSecondary)),
              ],
            ],
          ),
        ),
        ?badge,
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
//  CATEGORY BREAKDOWN
// ════════════════════════════════════════════════════════════════════════

/// One card per category: how many products it holds, how much metal and
/// how much retail value is sitting in it, and whether any of it is
/// running low. This is the "what am I actually holding" view the
/// dashboard was missing — the numbers above it are all flow, not stock.
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.stats,
    required this.totalValue,
    required this.isLoading,
    required this.onOpenInventory,
  });

  final List<CategoryStat> stats;
  final double totalValue;
  final bool isLoading;
  final VoidCallback onOpenInventory;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const AppCard(
        padding: EdgeInsets.all(DsSpacing.lg),
        child: SkeletonRows(rowCount: 3),
      );
    }

    if (stats.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(DsSpacing.lg),
        child: EmptyState.inline(
          icon: Icons.category_outlined,
          title: 'No stock to summarise yet',
          body: 'Add categories and inventory items to see them broken '
              'down here.',
          action: AppButton.secondary(
            label: 'Open inventory',
            icon: Icons.diamond_outlined,
            size: AppButtonSize.sm,
            onPressed: onOpenInventory,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: DsSpacing.md),
          child: Row(
            children: [
              Text(
                '${stats.length} '
                '${stats.length == 1 ? "category" : "categories"} · '
                '${stats.fold<int>(0, (a, c) => a + c.totalQuantity)} pieces '
                'on hand',
                style: DsType.body(color: DsColors.textSecondary),
              ),
              const Spacer(),
              Text(
                'Total value ${_DashboardScreenState._fmt(totalValue)}',
                style: DsType.bodyStrong(color: DsColors.gold700),
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1180
                ? 4
                : constraints.maxWidth >= 860
                    ? 3
                    : constraints.maxWidth >= 560
                        ? 2
                        : 1;
            const gap = DsSpacing.lg;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final stat in stats)
                  SizedBox(
                    width: width,
                    child: _CategoryCard(
                      stat: stat,
                      onTap: onOpenInventory,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.stat, required this.onTap});

  final CategoryStat stat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: DsRadius.lgR,
        child: Padding(
          padding: const EdgeInsets.all(DsSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                  const SizedBox(width: DsSpacing.sm),
                  Expanded(
                    child: Text(
                      stat.name,
                      style: DsType.h3(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (stat.lowStockCount > 0)
                    AppChip(
                      label: '${stat.lowStockCount} low',
                      tone: AppChipTone.warning,
                      dense: true,
                    ),
                ],
              ),
              const SizedBox(height: DsSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _metric(
                      '${stat.productCount}',
                      stat.productCount == 1 ? 'product' : 'products',
                    ),
                  ),
                  Expanded(
                    child: _metric('${stat.totalQuantity}', 'pieces'),
                  ),
                ],
              ),
              const SizedBox(height: DsSpacing.sm),
              const Divider(height: DsSpacing.lg),
              _line(
                'Metal weight',
                '${GoldCalc.trimWeight(stat.totalWeight)} g',
              ),
              const SizedBox(height: 4),
              _line(
                'Stock value',
                _DashboardScreenState._fmt(stat.stockValue),
                tone: DsColors.gold700,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metric(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: DsType.mono(size: 20, weight: FontWeight.w700)),
        Text(label, style: DsType.small(color: DsColors.textSecondary)),
      ],
    );
  }

  Widget _line(String label, String value, {Color? tone}) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: DsType.small(color: DsColors.textSecondary)),
        ),
        Text(
          value,
          style: DsType.mono(size: 13, weight: FontWeight.w600)
              .copyWith(color: tone ?? DsColors.ink900),
        ),
      ],
    );
  }
}
