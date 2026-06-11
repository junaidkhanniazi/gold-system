import 'package:flutter/material.dart';
import 'package:assan_jewel/core/app_routes.dart';
import 'platform_helper.dart';

import '../mobile_screens/mobile_subscriptions_screens/mobile_subscription_guard.dart';
import '../screens/subcriptions/subscription_guard.dart';
import '../screens/widgets/main_layout.dart';

class AppPages {
  static Map<String, WidgetBuilder> get routes {
    final baseRoutes = AppRoutes.getRoutes();
    Map<String, WidgetBuilder> guardedRoutes = {};

    baseRoutes.forEach((route, builder) {
      guardedRoutes[route] = (context) {
        final widget = builder(context);

        // Splash and auth routes don't get guarded.
        if (route == AppRoutes.splash ||
            route == AppRoutes.login ||
            route == AppRoutes.remoteRegister ||
            route == AppRoutes.pricingPlansScreen) {
          return widget;
        }

        if (PlatformHelper.isDesktop) {
          return SubscriptionGuard(child: MainLayout(child: widget));
        }
        // Mobile: read-only banner shell, no MainLayout.
        return MobileSubscriptionGuard(child: widget);
      };
    });

    return guardedRoutes;
  }
}
