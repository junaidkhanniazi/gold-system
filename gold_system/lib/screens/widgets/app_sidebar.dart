import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_routes.dart';
import '../../core/nav_targets.dart';
import '../../design_system/tokens/tokens.dart';
import '../../providers/settings_provider.dart';
import '../../providers/user_provider.dart';

/// Modern Atelier sidebar.
///
/// Behavior preserved 1-to-1 from the previous implementation:
/// • Same selected-index → screen mapping in [MainLayout].
/// • Owner role bypasses every permission check.
/// • Non-owners see a section only when `canRead(module)` returns true.
/// • Inventory > Jewellery Items is gated by `SettingsProvider.isShopSetupComplete`.
/// • Logout clears prefs and navigates to login.
///
/// Visual changes only: ink900 surface (continuous with header), refined
/// typography (label-style group headers), gold-bar selection indicator,
/// hover state, persisted group expansion via [SharedPreferences].
class AppSidebar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onMenuTap;

  const AppSidebar({
    super.key,
    required this.selectedIndex,
    required this.onMenuTap,
  });

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar>
    with TickerProviderStateMixin {
  static const double _widthExpanded = 248;
  static const double _widthCollapsed = 72;

  static const String _prefsCollapsedKey = 'sidebar.collapsed';
  static const String _prefsExpandedKey = 'sidebar.expanded';

  bool _collapsed = false;

  /// Section title → expanded boolean. Persisted to prefs.
  final Map<String, bool> _expanded = {
    'Sales': false,
    'Inventory': false,
    'Customers': false,
    'Work': false,
    'Finance': false,
    'Settings': false,
    'Plan Management': false,
  };

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _collapsed = prefs.getBool(_prefsCollapsedKey) ?? false;
      final saved = prefs.getStringList(_prefsExpandedKey) ?? const <String>[];
      for (final k in _expanded.keys.toList()) {
        _expanded[k] = saved.contains(k);
      }
    });
  }

  Future<void> _persistCollapsed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsCollapsedKey, _collapsed);
  }

  Future<void> _persistExpanded() async {
    final prefs = await SharedPreferences.getInstance();
    final list = _expanded.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList(growable: false);
    await prefs.setStringList(_prefsExpandedKey, list);
  }

  /// Accordion: opening a section closes the others, so the sidebar stays
  /// short enough for a 1366x768 screen.
  void _toggleSection(String title) {
    setState(() {
      final open = !(_expanded[title] ?? false);
      if (open) _expanded.updateAll((_, _) => false);
      _expanded[title] = open;
    });
    _persistExpanded();
  }

  void _toggleCollapsed() {
    setState(() => _collapsed = !_collapsed);
    _persistCollapsed();
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = context.watch<UserProvider>();
    final user = userProvider.currentUser;
    final isOwner = user?.role == 'owner';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: _collapsed ? _widthCollapsed : _widthExpanded,
      decoration: const BoxDecoration(
        color: DsColors.ink900,
        border: Border(
          right: BorderSide(color: DsColors.onInkDivider, width: 1),
        ),
      ),
      child: Column(
        children: [
          _buildBrandRow(),
          const Divider(height: 1, color: DsColors.onInkDivider),
          _buildMenu(isOwner, userProvider),
          const Divider(height: 1, color: DsColors.onInkDivider),
          _buildFooter(user?.name, user?.role),
        ],
      ),
    );
  }

  // ── BRAND / COLLAPSE TOGGLE ─────────────────────────────────────────
  Widget _buildBrandRow() {
    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
        child: Row(
          children: [
            if (!_collapsed) ...[
              _miniLogo(),
              const SizedBox(width: DsSpacing.md),
              Expanded(
                child: Text(
                  'Workspace',
                  style: DsType.label(color: DsColors.onInkMedium),
                ),
              ),
            ] else
              Expanded(child: Center(child: _miniLogo())),
            IconButton(
              tooltip: _collapsed ? 'Expand sidebar' : 'Collapse sidebar',
              icon: Icon(
                _collapsed ? Icons.chevron_right : Icons.chevron_left,
                color: DsColors.onInkMedium,
                size: 18,
              ),
              onPressed: _toggleCollapsed,
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniLogo() {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [DsColors.gold300, DsColors.gold600],
        ),
        borderRadius: DsRadius.smR,
      ),
      alignment: Alignment.center,
      child: Text(
        'A',
        style: DsType.wordmark(size: 18, color: DsColors.ink900),
      ),
    );
  }

  // ── MENU TREE ───────────────────────────────────────────────────────
  Widget _buildMenu(bool isOwner, UserProvider userProvider) {
    return Expanded(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: DsSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _menuItem(
              icon: Icons.dashboard_outlined,
              activeIcon: Icons.dashboard_rounded,
              title: 'Dashboard',
              index: 0,
              module: 'Dashboard',
              alwaysShow: true,
            ),

            _section(
              title: 'Sales',
              icon: Icons.point_of_sale_outlined,
              module: 'Sales',
              isOwner: isOwner,
              userProvider: userProvider,
              items: [
                _SectionItem(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  title: 'Sales History',
                  index: 2,
                ),
                _SectionItem(
                  icon: Icons.payments_outlined,
                  activeIcon: Icons.payments_rounded,
                  title: 'Payments',
                  index: 3,
                ),
                _SectionItem(
                  icon: Icons.swap_horiz_outlined,
                  activeIcon: Icons.swap_horiz_rounded,
                  title: 'Gold Exchange',
                  index: 4,
                ),
                _SectionItem(
                  icon: Icons.workspace_premium_outlined,
                  activeIcon: Icons.workspace_premium_rounded,
                  title: 'Old Gold Purchase',
                  index: 5,
                ),
              ],
            ),

            _section(
              title: 'Inventory',
              icon: Icons.inventory_2_outlined,
              module: 'Inventory',
              isOwner: isOwner,
              userProvider: userProvider,
              items: [
                _SectionItem(
                  icon: Icons.diamond_outlined,
                  activeIcon: Icons.diamond_rounded,
                  title: 'Jewellery Items',
                  index: 6,
                ),
                _SectionItem(
                  icon: Icons.category_outlined,
                  activeIcon: Icons.category_rounded,
                  title: 'Categories',
                  index: 7,
                ),
                _SectionItem(
                  icon: Icons.qr_code_2_outlined,
                  activeIcon: Icons.qr_code_2_rounded,
                  title: 'Tags / Barcode',
                  index: 8,
                ),
                _SectionItem(
                  icon: Icons.history_outlined,
                  activeIcon: Icons.history_rounded,
                  title: 'Inventory Logs',
                  index: 9,
                ),
                _SectionItem(
                  icon: Icons.attach_money_outlined,
                  activeIcon: Icons.attach_money_rounded,
                  title: 'Gold Rates',
                  index: 10,
                ),
                // Gold Lab was only reachable from Ctrl+K; testers looked
                // for it under Inventory.
                _SectionItem(
                  icon: Icons.biotech_outlined,
                  activeIcon: Icons.biotech_rounded,
                  title: 'Gold Lab',
                  index: 16,
                ),
              ],
            ),

            _section(
              title: 'Customers',
              icon: Icons.groups_outlined,
              module: 'Customers',
              isOwner: isOwner,
              userProvider: userProvider,
              items: [
                _SectionItem(
                  icon: Icons.person_outline,
                  activeIcon: Icons.person_rounded,
                  title: 'Customer List',
                  index: 11,
                ),
              ],
            ),

            _section(
              title: 'Work',
              icon: Icons.handyman_outlined,
              module: 'Work',
              isOwner: isOwner,
              userProvider: userProvider,
              items: [
                _SectionItem(
                  icon: Icons.build_outlined,
                  activeIcon: Icons.build_rounded,
                  title: 'Repairs',
                  index: 13,
                ),
                _SectionItem(
                  icon: Icons.design_services_outlined,
                  activeIcon: Icons.design_services_rounded,
                  title: 'Custom Orders',
                  index: 14,
                ),
                _SectionItem(
                  icon: Icons.precision_manufacturing_outlined,
                  activeIcon: Icons.precision_manufacturing_rounded,
                  title: 'Karigars',
                  index: 15,
                ),
              ],
            ),

            _section(
              title: 'Finance',
              icon: Icons.account_balance_wallet_outlined,
              module: 'Finance',
              isOwner: isOwner,
              userProvider: userProvider,
              items: [
                _SectionItem(
                  icon: Icons.money_off_outlined,
                  activeIcon: Icons.money_off_rounded,
                  title: 'Expenses',
                  index: 17,
                ),
                _SectionItem(
                  icon: Icons.bar_chart_outlined,
                  activeIcon: Icons.bar_chart_rounded,
                  title: 'Reports',
                  index: 18,
                ),
              ],
            ),

            if (isOwner)
              _section(
                title: 'Settings',
                icon: Icons.settings_outlined,
                module: 'Settings',
                isOwner: isOwner,
                userProvider: userProvider,
                items: [
                  _SectionItem(
                    icon: Icons.person_outline,
                    activeIcon: Icons.person_rounded,
                    title: 'Users',
                    index: 19,
                  ),
                  _SectionItem(
                    icon: Icons.storefront_outlined,
                    activeIcon: Icons.storefront_rounded,
                    title: 'Shop Settings',
                    index: 20,
                  ),
                ],
              ),

            if (isOwner)
              _section(
                title: 'Plan Management',
                icon: Icons.card_membership_outlined,
                module: 'Plan Management',
                isOwner: isOwner,
                userProvider: userProvider,
                items: [
                  _SectionItem(
                    icon: Icons.subscriptions_outlined,
                    activeIcon: Icons.subscriptions_rounded,
                    title: 'Subscription',
                    index: 21,
                  ),
                ],
              ),

            _menuItem(
              icon: Icons.cloud_sync_outlined,
              activeIcon: Icons.cloud_sync_rounded,
              title: 'Sync',
              index: kSyncScreenIndex,
              alwaysShow: true,
            ),
          ],
        ),
      ),
    );
  }

  // ── SECTION (collapsible group) ─────────────────────────────────────
  Widget _section({
    required String title,
    required IconData icon,
    required String module,
    required bool isOwner,
    required UserProvider userProvider,
    required List<_SectionItem> items,
  }) {
    if (!isOwner && !userProvider.canRead(module)) {
      return const SizedBox.shrink();
    }

    final isExpanded = _expanded[title] ?? false;
    final hasSelectedChild = items.any((i) => widget.selectedIndex == i.index);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: title,
          icon: icon,
          isExpanded: isExpanded,
          isCollapsed: _collapsed,
          hasSelectedChild: hasSelectedChild,
          onTap: () => _toggleSection(title),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: (isExpanded && !_collapsed)
                  ? double.infinity
                  : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: items
                  .map((it) => _menuItem(
                        icon: it.icon,
                        activeIcon: it.activeIcon,
                        title: it.title,
                        index: it.index,
                        module: module,
                        indent: true,
                      ))
                  .toList(),
            ),
          ),
        ),
        const SizedBox(height: 2),
      ],
    );
  }

  // ── MENU ITEM ───────────────────────────────────────────────────────
  Widget _menuItem({
    required IconData icon,
    IconData? activeIcon,
    required String title,
    required int index,
    String module = '',
    bool alwaysShow = false,
    bool indent = false,
  }) {
    final selected = widget.selectedIndex == index;
    return _MenuRow(
      icon: icon,
      activeIcon: activeIcon ?? icon,
      title: title,
      selected: selected,
      collapsed: _collapsed,
      indent: indent,
      onTap: () => _handleMenuTap(index: index, title: title, module: module),
    );
  }

  void _handleMenuTap({
    required int index,
    required String title,
    required String module,
  }) {
    final userProvider = context.read<UserProvider>();
    final settingsProvider = context.read<SettingsProvider>();
    final user = userProvider.currentUser;

    // Shop-setup gate for Inventory > Jewellery Items (preserved).
    if (module == 'Inventory' &&
        title == 'Jewellery Items' &&
        !settingsProvider.isShopSetupComplete) {
      _showWarn('Complete shop settings first');
      return;
    }

    if (user?.role == 'owner') {
      widget.onMenuTap(index);
      return;
    }

    if (module.isNotEmpty && !userProvider.canRead(module)) {
      _showError('You don\'t have access to this section');
      return;
    }

    widget.onMenuTap(index);
  }

  void _showWarn(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(children: [
          const Icon(Icons.warning_amber_rounded,
              color: DsColors.warning, size: 18),
          const SizedBox(width: DsSpacing.sm),
          Expanded(child: Text(msg)),
        ]),
        behavior: SnackBarBehavior.floating,
        backgroundColor: DsColors.ink800,
      ),
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(children: [
          const Icon(Icons.lock_outline, color: DsColors.danger, size: 18),
          const SizedBox(width: DsSpacing.sm),
          Expanded(child: Text(msg)),
        ]),
        behavior: SnackBarBehavior.floating,
        backgroundColor: DsColors.ink800,
      ),
    );
  }

  // ── FOOTER ──────────────────────────────────────────────────────────
  Widget _buildFooter(String? name, String? role) {
    final initials = _initials(name);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DsSpacing.md,
        DsSpacing.md,
        DsSpacing.md,
        DsSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_collapsed)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DsSpacing.sm,
                vertical: DsSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: DsColors.ink800,
                borderRadius: DsRadius.mdR,
                border: Border.all(color: DsColors.onInkDivider, width: 1),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: DsColors.gold500,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initials,
                      style: DsType.smallStrong(color: DsColors.ink900),
                    ),
                  ),
                  const SizedBox(width: DsSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name ?? 'User',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              DsType.bodyStrong(color: DsColors.onInkHigh),
                        ),
                        Text(
                          _prettyRole(role),
                          style: DsType.small(color: DsColors.onInkMedium),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: DsColors.gold500,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: DsType.smallStrong(color: DsColors.ink900),
                ),
              ),
            ),
          const SizedBox(height: DsSpacing.sm),
          _LogoutTile(collapsed: _collapsed, onTap: _handleLogout),
        ],
      ),
    );
  }

  Future<void> _handleLogout() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You will need to sign in again to use this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: DsColors.danger,
              foregroundColor: DsColors.surface0,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    messenger.hideCurrentSnackBar();
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  static String _initials(String? name) {
    if (name == null || name.trim().isEmpty) return 'U';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }

  static String _prettyRole(String? role) {
    if (role == null || role.isEmpty) return 'Member';
    return role[0].toUpperCase() + role.substring(1).toLowerCase();
  }
}

// ─── Helper types ───────────────────────────────────────────────────────
class _SectionItem {
  final IconData icon;
  final IconData activeIcon;
  final String title;
  final int index;
  _SectionItem({
    required this.icon,
    required this.activeIcon,
    required this.title,
    required this.index,
  });
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.icon,
    required this.isExpanded,
    required this.isCollapsed,
    required this.hasSelectedChild,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool isExpanded;
  final bool isCollapsed;
  final bool hasSelectedChild;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color iconColor = hasSelectedChild
        ? DsColors.gold400
        : DsColors.onInkMedium;
    final Color textColor = hasSelectedChild
        ? DsColors.onInkHigh
        : DsColors.onInkMedium;

    return _HoverFill(
      borderRadius: DsRadius.mdR,
      child: InkWell(
        onTap: onTap,
        borderRadius: DsRadius.mdR,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DsSpacing.md,
            vertical: DsSpacing.sm + 2,
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              if (!isCollapsed) ...[
                const SizedBox(width: DsSpacing.md),
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: DsType.label(color: textColor),
                  ),
                ),
                AnimatedRotation(
                  duration: const Duration(milliseconds: 180),
                  turns: isExpanded ? 0.25 : 0,
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: DsColors.onInkLow,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.activeIcon,
    required this.title,
    required this.selected,
    required this.collapsed,
    required this.indent,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String title;
  final bool selected;
  final bool collapsed;
  final bool indent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color iconColor =
        selected ? DsColors.gold400 : DsColors.onInkMedium;
    final Color textColor =
        selected ? DsColors.onInkHigh : DsColors.onInkMedium;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        collapsed ? DsSpacing.sm : (indent ? DsSpacing.xl : DsSpacing.sm),
        1,
        DsSpacing.sm,
        1,
      ),
      child: Stack(
        children: [
          if (selected)
            Positioned(
              left: 0,
              top: 6,
              bottom: 6,
              child: Container(
                width: 3,
                decoration: const BoxDecoration(
                  color: DsColors.gold500,
                  borderRadius: BorderRadius.all(Radius.circular(2)),
                ),
              ),
            ),
          _HoverFill(
            borderRadius: DsRadius.mdR,
            selected: selected,
            child: InkWell(
              onTap: onTap,
              borderRadius: DsRadius.mdR,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: DsSpacing.md,
                  vertical: DsSpacing.sm + 2,
                ),
                child: Row(
                  children: [
                    Icon(
                      selected ? activeIcon : icon,
                      size: 18,
                      color: iconColor,
                    ),
                    if (!collapsed) ...[
                      const SizedBox(width: DsSpacing.md),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: (selected
                                  ? DsType.bodyStrong(color: textColor)
                                  : DsType.body(color: textColor))
                              .copyWith(fontSize: 13.5),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Wraps a child with a hover/selected fill state — the Material `InkWell`
/// already handles tap feedback, this adds the subtle persistent tint on
/// dark surfaces (Material's default ink ripple is hard to see on ink900).
class _HoverFill extends StatefulWidget {
  const _HoverFill({
    required this.child,
    required this.borderRadius,
    this.selected = false,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final bool selected;

  @override
  State<_HoverFill> createState() => _HoverFillState();
}

class _HoverFillState extends State<_HoverFill> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final Color? fill;
    if (widget.selected) {
      fill = DsColors.gold500.withValues(alpha: .12);
    } else if (_hover) {
      fill = const Color(0x14FFFFFF); // 8% white tint
    } else {
      fill = null;
    }
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: fill ?? Colors.transparent,
        borderRadius: widget.borderRadius,
        child: widget.child,
      ),
    );
  }
}

class _LogoutTile extends StatelessWidget {
  const _LogoutTile({required this.collapsed, required this.onTap});
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _HoverFill(
      borderRadius: DsRadius.mdR,
      child: InkWell(
        onTap: onTap,
        borderRadius: DsRadius.mdR,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DsSpacing.md,
            vertical: DsSpacing.sm + 2,
          ),
          child: Row(
            mainAxisAlignment:
                collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(Icons.logout_rounded,
                  size: 18, color: DsColors.onInkMedium),
              if (!collapsed) ...[
                const SizedBox(width: DsSpacing.md),
                Text(
                  'Sign out',
                  style: DsType.smallStrong(color: DsColors.onInkMedium),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
