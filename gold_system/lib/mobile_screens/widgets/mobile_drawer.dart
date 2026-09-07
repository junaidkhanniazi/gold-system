import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/user_provider.dart';

/// Modern Atelier mobile drawer. Dark ink900 header with the brand mark
/// and the current user's name + role, then a gold-accented list of
/// modules. Permission gating is unchanged.
class MobileDrawer extends StatelessWidget {
  const MobileDrawer({super.key, this.activeMenu = 'Dashboard'});

  final String activeMenu;

  bool _hasViewPermission(BuildContext context, String module) {
    final userProvider = context.read<UserProvider>();
    final user = userProvider.currentUser;
    if (user?.role.toLowerCase() == 'owner') return true;
    return userProvider.canRead(module);
  }

  void _navigateWithPermission({
    required BuildContext context,
    required String module,
    required String routeName,
  }) {
    if (module.isEmpty || _hasViewPermission(context, module)) {
      Navigator.pop(context);
      Navigator.pushReplacementNamed(context, routeName);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('401 — Unauthorized access'),
          backgroundColor: DsColors.danger,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = context.watch<UserProvider>();
    final currentUser = userProvider.currentUser;
    final isOwner = currentUser?.role.toLowerCase() == 'owner';

    return Drawer(
      backgroundColor: DsColors.surface0,
      child: Column(
        children: [
          _Header(name: currentUser?.name, role: currentUser?.role),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(
                vertical: DsSpacing.sm,
                horizontal: DsSpacing.sm,
              ),
              children: [
                _MenuItem(
                  icon: Icons.dashboard_outlined,
                  title: 'Dashboard',
                  isActive: activeMenu == 'Dashboard',
                  onTap: () => _navigateWithPermission(
                    context: context,
                    module: 'Dashboard',
                    routeName: AppRoutes.dashboardScreen,
                  ),
                ),
                _ExpandableMenuItem(
                  icon: Icons.shopping_cart_outlined,
                  title: 'Sales',
                  module: 'Sales',
                  hasPermission: _hasViewPermission(context, 'Sales'),
                  isActive: const [
                    'New Sale',
                    'Sales History',
                    'Payments',
                    'Gold Exchange',
                    'Old Gold Purchase',
                  ].contains(activeMenu),
                  children: [
                    _SubMenuItem(
                      title: 'New Sale',
                      isActive: activeMenu == 'New Sale',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Sales',
                        routeName: AppRoutes.newSaleScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Sales History',
                      isActive: activeMenu == 'Sales History',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Sales',
                        routeName: AppRoutes.salesHistoryScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Payments',
                      isActive: activeMenu == 'Payments',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Sales',
                        routeName: AppRoutes.paymentsScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Gold Exchange',
                      isActive: activeMenu == 'Gold Exchange',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Sales',
                        routeName: AppRoutes.exchangeScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Old Gold Purchase',
                      isActive: activeMenu == 'Old Gold Purchase',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Sales',
                        routeName: AppRoutes.oldGoldScreen,
                      ),
                    ),
                  ],
                ),
                _ExpandableMenuItem(
                  icon: Icons.inventory_2_outlined,
                  title: 'Inventory',
                  module: 'Inventory',
                  hasPermission: _hasViewPermission(context, 'Inventory'),
                  isActive: const [
                    'Jewellery Items',
                    'Categories',
                    'Tags / Barcode',
                    'Inventory Logs',
                    'Gold Rates',
                  ].contains(activeMenu),
                  children: [
                    _SubMenuItem(
                      title: 'Jewellery Items',
                      isActive: activeMenu == 'Jewellery Items',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Inventory',
                        routeName: AppRoutes.inventoryScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Categories',
                      isActive: activeMenu == 'Categories',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Inventory',
                        routeName: AppRoutes.categoryScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Tags / Barcode',
                      isActive: activeMenu == 'Tags / Barcode',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Inventory',
                        routeName: AppRoutes.tagsBarcodeScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Inventory Logs',
                      isActive: activeMenu == 'Inventory Logs',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Inventory',
                        routeName: AppRoutes.inventoryLogsScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Gold Rates',
                      isActive: activeMenu == 'Gold Rates',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Inventory',
                        routeName: AppRoutes.goldRatesScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Gold Lab',
                      isActive: activeMenu == 'Gold Lab',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Inventory',
                        routeName: AppRoutes.goldLabScreen,
                      ),
                    ),
                  ],
                ),
                _ExpandableMenuItem(
                  icon: Icons.people_outline_rounded,
                  title: 'Customers',
                  module: 'Customers',
                  isActive: activeMenu == 'Customers' ||
                      activeMenu == 'Customer Ledger',
                  hasPermission: _hasViewPermission(context, 'Customers'),
                  children: [
                    _SubMenuItem(
                      title: 'Customer List',
                      isActive: activeMenu == 'Customers',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Customers',
                        routeName: AppRoutes.customersScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Customer Ledger',
                      isActive: activeMenu == 'Customer Ledger',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Customers',
                        routeName: AppRoutes.customerLedgerScreen,
                      ),
                    ),
                  ],
                ),
                _ExpandableMenuItem(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Finance',
                  module: 'Finance',
                  hasPermission: _hasViewPermission(context, 'Finance'),
                  isActive: const [
                    'Expenses',
                    'Reports',
                  ].contains(activeMenu),
                  children: [
                    _SubMenuItem(
                      title: 'Expenses',
                      isActive: activeMenu == 'Expenses',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Finance',
                        routeName: AppRoutes.expensesScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Reports',
                      isActive: activeMenu == 'Reports',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Finance',
                        routeName: AppRoutes.reportsScreen,
                      ),
                    ),
                  ],
                ),
                _ExpandableMenuItem(
                  icon: Icons.build_circle_outlined,
                  title: 'Work',
                  module: 'Work',
                  hasPermission: _hasViewPermission(context, 'Work'),
                  isActive: const [
                    'Repairs',
                    'Custom Orders',
                    'Karigars',
                  ].contains(activeMenu),
                  children: [
                    _SubMenuItem(
                      title: 'Repairs',
                      isActive: activeMenu == 'Repairs',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Work',
                        routeName: AppRoutes.repairsScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Custom Orders',
                      isActive: activeMenu == 'Custom Orders',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Work',
                        routeName: AppRoutes.customOrdersScreen,
                      ),
                    ),
                    _SubMenuItem(
                      title: 'Karigars',
                      isActive: activeMenu == 'Karigars',
                      onTap: () => _navigateWithPermission(
                        context: context,
                        module: 'Work',
                        routeName: AppRoutes.karigarsScreen,
                      ),
                    ),
                  ],
                ),
                if (isOwner)
                  _ExpandableMenuItem(
                    icon: Icons.settings_outlined,
                    title: 'Settings',
                    module: 'Settings',
                    hasPermission: true,
                    isActive: const ['Users', 'Shop Settings']
                        .contains(activeMenu),
                    children: [
                      _SubMenuItem(
                        title: 'Users',
                        isActive: activeMenu == 'Users',
                        onTap: () => _navigateWithPermission(
                          context: context,
                          module: 'Settings',
                          routeName: AppRoutes.userScreen,
                        ),
                      ),
                      _SubMenuItem(
                        title: 'Shop Settings',
                        isActive: activeMenu == 'Shop Settings',
                        onTap: () => _navigateWithPermission(
                          context: context,
                          module: 'Settings',
                          routeName: AppRoutes.shopSettingsScreen,
                        ),
                      ),
                    ],
                  ),
                _MenuItem(
                  icon: Icons.workspace_premium_outlined,
                  title: 'Plan Management',
                  isActive: activeMenu == 'Plan Management',
                  onTap: () => _navigateWithPermission(
                    context: context,
                    module: 'Plan Management',
                    routeName: AppRoutes.subscriptionManagementScreen,
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: DsColors.divider, height: 1),
          Padding(
            padding: const EdgeInsets.all(DsSpacing.sm),
            child: _MenuItem(
              icon: Icons.logout_rounded,
              title: 'Logout',
              isActive: false,
              isDanger: true,
              onTap: () async {
                final navigator = Navigator.of(context);
                final provider = context.read<UserProvider>();
                await provider.logout();
                navigator.pushNamedAndRemoveUntil(
                  AppRoutes.login,
                  (route) => false,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.role});
  final String? name;
  final String? role;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: DsColors.ink900,
      ),
      padding: EdgeInsets.fromLTRB(
        DsSpacing.lg,
        MediaQuery.of(context).padding.top + DsSpacing.lg,
        DsSpacing.lg,
        DsSpacing.lg,
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [DsColors.gold300, DsColors.gold700],
              ),
              borderRadius: DsRadius.mdR,
            ),
            alignment: Alignment.center,
            child: Text(
              'A',
              style: DsType.wordmark(size: 26, color: DsColors.ink900),
            ),
          ),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name ?? 'Admin user',
                  style: DsType.bodyStrong(color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  (role ?? 'Owner').toUpperCase(),
                  style: DsType.label(color: DsColors.gold400)
                      .copyWith(letterSpacing: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.title,
    required this.isActive,
    this.onTap,
    this.isDanger = false,
  });

  final IconData icon;
  final String title;
  final bool isActive;
  final VoidCallback? onTap;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final Color fg = isDanger
        ? DsColors.danger
        : (isActive ? DsColors.gold700 : DsColors.textPrimary);
    final Color iconColor = isDanger
        ? DsColors.danger
        : (isActive ? DsColors.gold700 : DsColors.textSecondary);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: isActive
            ? DsColors.gold500.withValues(alpha: .12)
            : Colors.transparent,
        borderRadius: DsRadius.mdR,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: DsRadius.mdR,
        child: InkWell(
          borderRadius: DsRadius.mdR,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DsSpacing.md,
              vertical: DsSpacing.sm + 2,
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: iconColor),
                const SizedBox(width: DsSpacing.md),
                Expanded(
                  child: Text(
                    title,
                    style: isActive
                        ? DsType.bodyStrong(color: fg)
                        : DsType.body(color: fg),
                  ),
                ),
                if (isActive)
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: DsColors.gold500,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpandableMenuItem extends StatelessWidget {
  const _ExpandableMenuItem({
    required this.icon,
    required this.title,
    required this.module,
    required this.children,
    required this.isActive,
    required this.hasPermission,
  });

  final IconData icon;
  final String title;
  final String module;
  final List<Widget> children;
  final bool isActive;
  final bool hasPermission;

  @override
  Widget build(BuildContext context) {
    if (!hasPermission) return const SizedBox.shrink();
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          color: isActive
              ? DsColors.gold500.withValues(alpha: .08)
              : Colors.transparent,
          borderRadius: DsRadius.mdR,
        ),
        child: ExpansionTile(
          initiallyExpanded: isActive,
          tilePadding: const EdgeInsets.symmetric(
            horizontal: DsSpacing.md,
            vertical: 0,
          ),
          iconColor: isActive ? DsColors.gold700 : DsColors.textSecondary,
          collapsedIconColor:
              isActive ? DsColors.gold700 : DsColors.textSecondary,
          leading: Icon(
            icon,
            size: 18,
            color: isActive ? DsColors.gold700 : DsColors.textSecondary,
          ),
          title: Text(
            title,
            style: isActive
                ? DsType.bodyStrong(color: DsColors.gold700)
                : DsType.body(),
          ),
          children: children,
        ),
      ),
    );
  }
}

class _SubMenuItem extends StatelessWidget {
  const _SubMenuItem({
    required this.title,
    required this.onTap,
    required this.isActive,
  });

  final String title;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: DsRadius.smR,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          DsSpacing.xxl + 12,
          DsSpacing.xs + 2,
          DsSpacing.md,
          DsSpacing.xs + 2,
        ),
        child: Row(
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: isActive ? DsColors.gold500 : DsColors.divider,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: DsSpacing.sm),
            Expanded(
              child: Text(
                title,
                style: isActive
                    ? DsType.bodyStrong(color: DsColors.gold700)
                    : DsType.small(color: DsColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
