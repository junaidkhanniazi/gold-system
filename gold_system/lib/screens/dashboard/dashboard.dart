import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
            subtitle: _dateFmt.format(DateTime.now()),
            padding: const EdgeInsets.only(bottom: DsSpacing.xl),
            actions: const [ScreenGuides.dashboard],
          ),

          if (_shouldShowSetupBanner(settings)) ...[
            _SetupBanner(
              message: settings.setupMessage,
              onSetup: () => widget.onMenuTap(20),
            ),
            const SizedBox(height: DsSpacing.xl),
          ],

          // ── HERO ROW: New sale + Pending today ─────────────────────────
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 980;
              if (isWide) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 3, child: _NewSaleHero()),
                      const SizedBox(width: DsSpacing.lg),
                      Expanded(flex: 2, child: _PendingTodayCard(dashboard)),
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  _NewSaleHero(),
                  const SizedBox(height: DsSpacing.lg),
                  _PendingTodayCard(dashboard),
                ],
              );
            },
          ),
          const SizedBox(height: DsSpacing.xxl),

          // ── TODAY STATS ────────────────────────────────────────────────
          Section(
            title: "Today's performance",
            child: _TodayStatsGrid(
              dashboard: dashboard,
              isLoading: dashboard.isLoading,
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
                return Padding(
                  padding: const EdgeInsets.only(bottom: DsSpacing.xxl),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: lowStock),
                        const SizedBox(width: DsSpacing.lg),
                        Expanded(child: latest),
                      ],
                    ),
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
                _GoldRatesCard(dashboard),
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

          // ── MONTHLY FINANCIAL ──────────────────────────────────────────
          Section(
            title: 'Monthly summary',
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: StatCard(
                      label: 'Revenue',
                      value: _fmt(dashboard.monthlyRevenue),
                      mono: true,
                      icon: Icons.trending_up_rounded,
                    ),
                  ),
                  const SizedBox(width: DsSpacing.lg),
                  Expanded(
                    child: StatCard(
                      label: 'Expenses',
                      value: _fmt(dashboard.monthlyExpenses),
                      mono: true,
                      icon: Icons.money_off_rounded,
                    ),
                  ),
                  const SizedBox(width: DsSpacing.lg),
                  Expanded(
                    child: StatCard(
                      label: 'Profit',
                      value: _fmt(dashboard.monthlyProfit),
                      mono: true,
                      icon: Icons.savings_rounded,
                      tone: dashboard.monthlyProfit < 0 ? DsColors.danger : DsColors.gold500,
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
//  HERO: NEW SALE CTA
// ════════════════════════════════════════════════════════════════════════
class _NewSaleHero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppCard(
      variant: AppCardVariant.inverted,
      padding: const EdgeInsets.all(DsSpacing.xxl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'READY TO SELL',
                  style: DsType.label(color: DsColors.gold400),
                ),
                const SizedBox(height: DsSpacing.sm),
                Text(
                  'Start a new sale',
                  style: DsType.display(color: DsColors.onInkHigh),
                ),
                const SizedBox(height: DsSpacing.xs),
                Text(
                  'Scan barcode, pick items, choose customer.',
                  style: DsType.body(color: DsColors.onInkMedium),
                ),
                const SizedBox(height: DsSpacing.lg),
                Row(
                  children: [
                    AppButton.primary(
                      label: 'New Sale',
                      icon: Icons.point_of_sale_rounded,
                      size: AppButtonSize.lg,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NewSaleScreen()),
                      ),
                    ),
                    const SizedBox(width: DsSpacing.md),
                    _ShortcutHint(keys: const ['Ctrl', 'N']),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: DsSpacing.xl),
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [DsColors.gold400, DsColors.gold700],
              ),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.diamond_outlined,
              color: DsColors.ink900,
              size: 48,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutHint extends StatelessWidget {
  const _ShortcutHint({required this.keys});
  final List<String> keys;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text('+', style: DsType.small(color: DsColors.onInkLow)),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: DsColors.ink800,
              borderRadius: const BorderRadius.all(Radius.circular(4)),
              border: Border.all(color: DsColors.onInkDivider, width: 1),
            ),
            child: Text(
              keys[i],
              style: DsType.small(color: DsColors.onInkMedium).copyWith(fontSize: 11),
            ),
          ),
        ],
      ],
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
                  'Pending today',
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
          _row(Icons.workspace_premium_rounded, 'Old gold today', dashboard.oldGoldTransactionsToday),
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
//  TODAY STATS GRID
// ════════════════════════════════════════════════════════════════════════
class _TodayStatsGrid extends StatelessWidget {
  const _TodayStatsGrid({required this.dashboard, required this.isLoading});

  final DashboardProvider dashboard;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final stats = <Widget>[
      StatCard(
        label: 'Sales amount',
        value: _DashboardScreenState._fmt(dashboard.todaySalesAmount),
        mono: true,
        icon: Icons.shopping_bag_rounded,
        tone: DsColors.gold500,
      ),
      StatCard(
        label: 'Payments',
        value: _DashboardScreenState._fmt(dashboard.todayPayments),
        mono: true,
        icon: Icons.payments_rounded,
      ),
      StatCard(
        label: 'Expenses',
        value: _DashboardScreenState._fmt(dashboard.todayExpenses),
        mono: true,
        icon: Icons.money_off_rounded,
      ),
      StatCard(
        label: 'Profit',
        value: _DashboardScreenState._fmt(dashboard.todayProfit),
        mono: true,
        icon: dashboard.todayProfit < 0
            ? Icons.trending_down_rounded
            : Icons.trending_up_rounded,
      ),
      StatCard(
        label: 'Sales count',
        value: '${dashboard.todaySalesCount}',
        mono: true,
        icon: Icons.receipt_long_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount =
            constraints.maxWidth >= 1100 ? 5 : constraints.maxWidth >= 720 ? 3 : 2;
        return GridView.count(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: DsSpacing.lg,
          crossAxisSpacing: DsSpacing.lg,
          childAspectRatio: 2.1,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: stats,
        );
      },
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
        onPressed: () => showDialog(context: context, builder: builder),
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
class _GoldRatesCard extends StatelessWidget {
  const _GoldRatesCard(this.dashboard);
  final DashboardProvider dashboard;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(title: 'Gold rates', subtitle: 'Per gram, latest'),
          const SizedBox(height: DsSpacing.md),
          _line('24K', dashboard.goldRate24k),
          const Divider(height: DsSpacing.xl),
          _line('22K', dashboard.goldRate22k),
          const Divider(height: DsSpacing.xl),
          _line('21K', dashboard.goldRate21k),
          const Divider(height: DsSpacing.xl),
          _line('Silver', dashboard.silverRate),
        ],
      ),
    );
  }

  Widget _line(String label, double value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: DsSpacing.sm, vertical: 2,
          ),
          decoration: BoxDecoration(
            color: DsColors.gold50,
            borderRadius: DsRadius.smR,
            border: Border.all(color: DsColors.gold100),
          ),
          child: Text(
            label,
            style: DsType.smallStrong(color: DsColors.gold800),
          ),
        ),
        const Spacer(),
        Text(
          _DashboardScreenState._fmt(value),
          style: DsType.mono(size: 15, weight: FontWeight.w600),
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
