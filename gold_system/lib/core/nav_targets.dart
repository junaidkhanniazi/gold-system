import 'package:flutter/material.dart';

/// One navigable destination in the desktop shell. Both [AppSidebar] and
/// the [CommandPalette] read from this registry so adding a new screen
/// requires touching exactly one list.
///
/// `index` matches the integer used by `MainLayout`'s switch statement.
class NavTarget {
  const NavTarget({
    required this.index,
    required this.title,
    required this.icon,
    required this.module,
    this.group,
    this.keywords = const [],
    this.requiresOwner = false,
  });

  /// `selectedIndex` value in `MainLayout.getScreen()`.
  final int index;

  final String title;
  final IconData icon;

  /// Permission module name (e.g. "Sales", "Inventory", "Settings").
  /// Empty string = visible to everyone.
  final String module;

  /// Sidebar section name. `null` means top-level (e.g. Dashboard).
  final String? group;

  /// Extra search terms used by the command palette's fuzzy match.
  final List<String> keywords;

  /// Only the owner can see this destination.
  final bool requiresOwner;
}

/// Canonical list of in-shell navigation targets.
const List<NavTarget> kNavTargets = [
  NavTarget(
    index: 0,
    title: 'Dashboard',
    icon: Icons.dashboard_rounded,
    module: '',
    keywords: ['home', 'overview', 'kpi', 'today'],
  ),

  // ── Sales ──────────────────────────────────────────────────────────
  NavTarget(
    index: 2,
    title: 'Sales History',
    icon: Icons.receipt_long_rounded,
    module: 'Sales',
    group: 'Sales',
    keywords: ['invoices', 'orders', 'history'],
  ),
  NavTarget(
    index: 3,
    title: 'Payments',
    icon: Icons.payments_rounded,
    module: 'Sales',
    group: 'Sales',
    keywords: ['installments', 'paid', 'balance'],
  ),
  NavTarget(
    index: 4,
    title: 'Gold Exchange',
    icon: Icons.swap_horiz_rounded,
    module: 'Sales',
    group: 'Sales',
    keywords: ['swap', 'trade'],
  ),
  NavTarget(
    index: 5,
    title: 'Old Gold Purchase',
    icon: Icons.workspace_premium_rounded,
    module: 'Sales',
    group: 'Sales',
    keywords: ['scrap', 'buy back'],
  ),

  // ── Inventory ──────────────────────────────────────────────────────
  NavTarget(
    index: 6,
    title: 'Jewellery Items',
    icon: Icons.diamond_rounded,
    module: 'Inventory',
    group: 'Inventory',
    keywords: ['stock', 'products', 'items'],
  ),
  NavTarget(
    index: 7,
    title: 'Categories',
    icon: Icons.category_rounded,
    module: 'Inventory',
    group: 'Inventory',
    keywords: ['tags', 'groups'],
  ),
  NavTarget(
    index: 8,
    title: 'Tags / Barcode',
    icon: Icons.qr_code_2_rounded,
    module: 'Inventory',
    group: 'Inventory',
    keywords: ['print', 'label', 'qr'],
  ),
  NavTarget(
    index: 9,
    title: 'Inventory Logs',
    icon: Icons.history_rounded,
    module: 'Inventory',
    group: 'Inventory',
    keywords: ['audit', 'changes'],
  ),
  NavTarget(
    index: 16,
    title: 'Gold Lab',
    icon: Icons.biotech_rounded,
    module: 'Inventory',
    group: 'Inventory',
    keywords: [
      'purity', 'karat', 'density', 'test', 'specific gravity', 'assay',
      'check gold',
    ],
  ),
  NavTarget(
    index: 10,
    title: 'Gold Rates',
    icon: Icons.attach_money_rounded,
    module: 'Inventory',
    group: 'Inventory',
    keywords: ['price', 'rate', '24k', '22k', '21k'],
  ),

  // ── Customers ──────────────────────────────────────────────────────
  NavTarget(
    index: 11,
    title: 'Customer List',
    icon: Icons.person_rounded,
    module: 'Customers',
    group: 'Customers',
    keywords: ['clients', 'buyers'],
  ),
  NavTarget(
    index: 22,
    title: 'Customer Ledger',
    icon: Icons.account_balance_wallet_rounded,
    module: 'Customers',
    group: 'Customers',
    keywords: [
      'account', 'statement', 'balance', 'khata', 'debit', 'credit',
      'outstanding', 'due',
    ],
  ),

  // ── Work ───────────────────────────────────────────────────────────
  NavTarget(
    index: 13,
    title: 'Repairs',
    icon: Icons.build_rounded,
    module: 'Work',
    group: 'Work',
    keywords: ['fix', 'service'],
  ),
  NavTarget(
    index: 14,
    title: 'Custom Orders',
    icon: Icons.design_services_rounded,
    module: 'Work',
    group: 'Work',
    keywords: ['bespoke', 'made to order'],
  ),
  NavTarget(
    index: 15,
    title: 'Karigars',
    icon: Icons.precision_manufacturing_rounded,
    module: 'Work',
    group: 'Work',
    keywords: ['craftsmen', 'artisans', 'workers'],
  ),

  // ── Finance ────────────────────────────────────────────────────────
  NavTarget(
    index: 17,
    title: 'Expenses',
    icon: Icons.money_off_rounded,
    module: 'Finance',
    group: 'Finance',
    keywords: ['costs', 'spending'],
  ),
  NavTarget(
    index: 18,
    title: 'Reports',
    icon: Icons.bar_chart_rounded,
    module: 'Finance',
    group: 'Finance',
    keywords: ['analytics', 'monthly', 'p&l'],
  ),

  // ── Settings (owner only) ──────────────────────────────────────────
  NavTarget(
    index: 19,
    title: 'Users',
    icon: Icons.person_rounded,
    module: 'Settings',
    group: 'Settings',
    requiresOwner: true,
    keywords: ['staff', 'employees', 'permissions'],
  ),
  NavTarget(
    index: 20,
    title: 'Shop Settings',
    icon: Icons.storefront_rounded,
    module: 'Settings',
    group: 'Settings',
    requiresOwner: true,
    keywords: ['preferences', 'company', 'currency'],
  ),
  NavTarget(
    index: 21,
    title: 'Subscription',
    icon: Icons.subscriptions_rounded,
    module: 'Plan Management',
    group: 'Plan Management',
    requiresOwner: true,
    keywords: ['plan', 'billing', 'license'],
  ),

  // ── Sync (everyone on desktop) ─────────────────────────────────────
  NavTarget(
    index: kSyncScreenIndex,
    title: 'Sync',
    icon: Icons.cloud_sync_rounded,
    module: '',
    group: 'System',
    keywords: ['backup', 'server', 'upload', 'pending', 'offline', 'mobile'],
  ),
];

/// Shell index of the Sync status screen.
const int kSyncScreenIndex = 23;

/// Look up a target by its index. Returns `null` if not registered.
NavTarget? navTargetForIndex(int index) {
  for (final t in kNavTargets) {
    if (t.index == index) return t;
  }
  return null;
}
