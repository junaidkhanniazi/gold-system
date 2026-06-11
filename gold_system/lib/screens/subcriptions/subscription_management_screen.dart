import 'package:flutter/material.dart';

import '../settings/shop_settings_screen.dart';

/// Legacy route entry-point. Subscription management now lives inside
/// [ShopSettingsScreen] as a tab. Anything that still links to
/// `AppRoutes.subscriptionManagementScreen` lands here and is redirected
/// to Shop Settings → Subscription so existing call sites keep working.
class SubscriptionManagementScreen extends StatelessWidget {
  const SubscriptionManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ShopSettingsScreen(
      initialTab: ShopSettingsTab.subscription,
    );
  }
}
