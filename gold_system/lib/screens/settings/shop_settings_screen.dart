import 'package:flutter/material.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import 'tabs/account_tab.dart';
import 'tabs/receipt_tab.dart';
import 'tabs/shop_info_tab.dart';
import 'tabs/subscription_tab.dart';

/// Identifiers for the tabs in [ShopSettingsScreen]. Exported so deep
/// links (e.g. the sidebar "Subscription" item) can point straight at a
/// specific tab.
class ShopSettingsTab {
  ShopSettingsTab._();
  static const String shopInfo = 'shop-info';
  static const String receipt = 'receipt';
  static const String account = 'account';
  static const String subscription = 'subscription';
}

class ShopSettingsScreen extends StatefulWidget {
  const ShopSettingsScreen({super.key, this.initialTab});

  /// Optional initial tab id. Defaults to [ShopSettingsTab.shopInfo].
  final String? initialTab;

  @override
  State<ShopSettingsScreen> createState() => _ShopSettingsScreenState();
}

class _ShopSettingsScreenState extends State<ShopSettingsScreen> {
  late String _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab ?? ShopSettingsTab.shopInfo;
  }

  @override
  void didUpdateWidget(covariant ShopSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != null && widget.initialTab != oldWidget.initialTab) {
      setState(() => _selectedTab = widget.initialTab!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          title: 'Settings',
          subtitle: 'Shop information, subscription, and account preferences.',
          padding: EdgeInsets.only(bottom: DsSpacing.lg),
        ),
        AppTabs(
          tabs: const [
            AppTabItem(
              id: ShopSettingsTab.shopInfo,
              label: 'Shop info',
              icon: Icons.storefront_outlined,
            ),
            AppTabItem(
              id: ShopSettingsTab.receipt,
              label: 'Receipt',
              icon: Icons.receipt_long_outlined,
            ),
            AppTabItem(
              id: ShopSettingsTab.account,
              label: 'Account',
              icon: Icons.person_outline_rounded,
            ),
            AppTabItem(
              id: ShopSettingsTab.subscription,
              label: 'Subscription',
              icon: Icons.workspace_premium_outlined,
            ),
          ],
          selectedId: _selectedTab,
          onSelected: (id) => setState(() => _selectedTab = id),
        ),
        Expanded(child: _activeTab()),
      ],
    );
  }

  Widget _activeTab() {
    switch (_selectedTab) {
      case ShopSettingsTab.shopInfo:
        return const ShopInfoTab();
      case ShopSettingsTab.receipt:
        return const ReceiptTab();
      case ShopSettingsTab.account:
        return const AccountTab();
      case ShopSettingsTab.subscription:
        return const SubscriptionTab();
      default:
        return const Center(child: Text('Coming soon'));
    }
  }
}
