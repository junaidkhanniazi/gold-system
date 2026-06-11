import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../providers/user_provider.dart';

enum PermissionAction { create, read, update, delete }

/// Hides (or replaces) a child widget when the current user lacks the
/// requested permission **or** the subscription is in read-only mode and
/// the action is a write action (create / update / delete).
///
/// Read actions are never blocked by the subscription state — users
/// always retain browse access.
class PermissionGuard extends StatelessWidget {
  const PermissionGuard({
    super.key,
    required this.module,
    required this.action,
    required this.child,
    this.fallback,
  });

  final String module;
  final PermissionAction action;
  final Widget child;

  /// Rendered when access is denied. `null` ⇒ collapses to `SizedBox.shrink()`.
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final settings = context.watch<SettingsProvider>();
    final subscription = context.watch<SubscriptionProvider>();

    if (!_userAllowed(user, settings)) {
      return fallback ?? const SizedBox.shrink();
    }
    if (_subscriptionBlocks(subscription)) {
      return fallback ?? const SizedBox.shrink();
    }
    return child;
  }

  bool _userAllowed(UserProvider user, SettingsProvider settings) {
    // Inventory create requires shop setup first.
    if (module == 'Inventory' &&
        action == PermissionAction.create &&
        !settings.isShopSetupComplete) {
      return false;
    }

    // Owner bypass.
    if (user.currentUser?.role == 'owner') return true;

    switch (action) {
      case PermissionAction.create:
        return user.canCreate(module);
      case PermissionAction.read:
        return user.canRead(module);
      case PermissionAction.update:
        return user.canUpdate(module);
      case PermissionAction.delete:
        return user.canDelete(module);
    }
  }

  /// Subscription read-only mode blocks write actions but never reads.
  /// The "Plan Management" / "Settings" modules are exempt so the user
  /// can still open Shop Settings → Subscription and renew.
  bool _subscriptionBlocks(SubscriptionProvider subscription) {
    if (!subscription.isReadOnly) return false;
    if (action == PermissionAction.read) return false;
    if (module == 'Settings' || module == 'Plan Management') return false;
    return true;
  }

  // ─────────────────────────────────────────────────────
  // STATIC CHECK — runs an action if allowed, otherwise shows a snackbar.
  // ─────────────────────────────────────────────────────
  static void check({
    required BuildContext context,
    required String module,
    required PermissionAction action,
    required VoidCallback onAllowed,
    String? customMessage,
  }) {
    final user = context.read<UserProvider>();
    final subscription = context.read<SubscriptionProvider>();

    // Subscription read-only mode wins over permissions for write actions —
    // it's the more informative error.
    if (subscription.isReadOnly &&
        action != PermissionAction.read &&
        module != 'Settings' &&
        module != 'Plan Management') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            subscription.readOnlyReason ??
                'Subscription inactive — please renew to continue.',
          ),
          backgroundColor: const Color(0xFFB97C1F),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    final allowed = _staticAllow(user, action, module);
    if (allowed) {
      onAllowed();
      return;
    }

    final actionName = action.name[0].toUpperCase() + action.name.substring(1);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          customMessage ??
              "You don't have the $actionName permission for $module.",
        ),
        backgroundColor: const Color(0xFFB23A2F),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  static bool _staticAllow(
    UserProvider user,
    PermissionAction action,
    String module,
  ) {
    if (user.currentUser?.role == 'owner') return true;
    switch (action) {
      case PermissionAction.create:
        return user.canCreate(module);
      case PermissionAction.read:
        return user.canRead(module);
      case PermissionAction.update:
        return user.canUpdate(module);
      case PermissionAction.delete:
        return user.canDelete(module);
    }
  }
}
