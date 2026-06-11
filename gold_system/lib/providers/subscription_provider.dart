import 'package:flutter/material.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/plan_model.dart';
import 'package:assan_jewel/models/subscription_model.dart';
import 'package:assan_jewel/services/local_subscription_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_subscription_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SubscriptionState { active, grace, locked }

class SubscriptionProvider extends ChangeNotifier {
  bool _isLoading = false;
  String? _errorMessage;
  String? _serverMessage;
  String? get serverMessage => _serverMessage;

  SubscriptionState _state = SubscriptionState.active;
  int _remainingGraceDays = 0;

  /// Mobile-only: the active plan does NOT include the mobile app (BUG-05).
  /// When true the mobile guard renders a full-screen "upgrade required"
  /// block instead of the app. Never set on desktop (desktop is always
  /// entitled to the offline‑first app).
  bool _mobileAppBlocked = false;
  bool get isMobileAppBlocked => _mobileAppBlocked;

  List<SubscriptionModel> _subscriptionHistory = [];
  List<SubscriptionModel> get subscriptionHistory => _subscriptionHistory;

  SubscriptionModel? _currentSubscription;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  SubscriptionState get state => _state;
  int get remainingGraceDays => _remainingGraceDays;
  SubscriptionModel? get currentSubscription => _currentSubscription;

  bool get isActive => _state == SubscriptionState.active;
  bool get isGrace => _state == SubscriptionState.grace;
  bool get isLocked => _state == SubscriptionState.locked;

  /// `true` when the app should run in **read-only mode**: existing data is
  /// still browsable, but Create/Update/Delete actions are blocked.
  /// Mirrors the locked state but is named to convey UX intent — UI code
  /// should read [isReadOnly] rather than [isLocked] when deciding whether
  /// to disable write affordances.
  bool get isReadOnly => _state == SubscriptionState.locked;

  /// Inverse of [isReadOnly] — write actions are allowed.
  bool get canWrite => !isReadOnly;

  /// User-facing reason the app is in read-only mode. Returns `null` when
  /// the subscription is active. Used by the read-only banner and by the
  /// snackbar that fires when someone taps a blocked button.
  String? get readOnlyReason {
    if (!isReadOnly) return null;
    final msg = (_serverMessage ?? '').toLowerCase();
    if (msg.contains('pending')) {
      return 'Your subscription request is pending approval. '
          'You can still browse data, but new entries are paused until it is approved.';
    }
    if (msg.contains('expired')) {
      return 'Your subscription has expired. '
          'You can still browse data, but new entries are paused until you renew.';
    }
    return 'Your subscription is inactive. '
        'You can still browse data, but new entries are paused until it is renewed.';
  }

  /// Short label suitable for chips / status pills (~12 chars).
  String get readOnlyLabel {
    final msg = (_serverMessage ?? '').toLowerCase();
    if (!isReadOnly) return 'Active';
    if (msg.contains('pending')) return 'Pending';
    if (msg.contains('expired')) return 'Expired';
    return 'Inactive';
  }

  /// Days until the current subscription expires. Negative when already
  /// past `endDate`. Returns `null` when there's no current subscription.
  int? get daysUntilExpiry {
    final end = _currentSubscription?.endDate;
    if (end == null) return null;
    return end.difference(DateTime.now()).inDays;
  }

  List<PlanModel> _plans = [];
  List<PlanModel> get plans => _plans;

  // ================= BOOTSTRAP =================

  Future<void> bootstrap() async {
    _isLoading = true;
    notifyListeners();

    final token = await getToken();

    if (PlatformHelper.isDesktop) {
      /// DESKTOP — local first, then server refresh
      await _loadFromLocal();

      if (token == null) {
        _state = SubscriptionState.locked;
        _isLoading = false;
        notifyListeners();
        return;
      }

      final bool onlineSuccess = await _refreshFromServerSilently(token);
      if (!onlineSuccess) {
        debugPrint("📴 Offline mode — using local subscription data");
        await _validateLocalSubscription();
      }

      await _loadPlans(token);
    } else {
      /// MOBILE — direct from server
      if (token == null) {
        _state = SubscriptionState.locked;
        _isLoading = false;
        notifyListeners();
        return;
      }

      await _refreshFromServerMobile(token);
      await _loadPlansMobile(token);
    }

    _isLoading = false;
    notifyListeners();
  }

  // ─────────────────────────────────────────────────────
  // DESKTOP: SQLite se load
  // ─────────────────────────────────────────────────────
  Future<void> _loadFromLocal() async {
    try {
      final localSub = await LocalSubscriptionService.loadSubscription();
      if (localSub != null) {
        _currentSubscription = localSub;
        debugPrint("📦 Loaded subscription from SQLite: ${localSub.planName}");
        _applySubscriptionState(localSub);
      } else {
        debugPrint("⚠️ No local subscription found");
        _state = SubscriptionState.locked;
      }
    } catch (e) {
      debugPrint("❌ Failed to load local subscription: $e");
      _state = SubscriptionState.locked;
    }
  }

  // ─────────────────────────────────────────────────────
  // DESKTOP: Server se silently refresh
  // ─────────────────────────────────────────────────────
  Future<bool> _refreshFromServerSilently(String token) async {
    final shouldRefresh =
        await LocalSubscriptionService.shouldRefreshFromServer();

    if (!shouldRefresh) {
      debugPrint("⏩ Skipping server refresh (refreshed recently)");
      return true;
    }

    try {
      final response = await RemoteSubscriptionService.checkSubscriptionStatus(
        token,
      );
      _serverMessage = response['message'];
      final serverState = response['state'];

      final remoteSub = await RemoteSubscriptionService.getMySubscription(
        token,
      );

      if (remoteSub != null) {
        await LocalSubscriptionService.saveSubscription(remoteSub);
        await LocalSubscriptionService.saveLastSyncTime();
        _currentSubscription = remoteSub;

        _state = serverState == 'Active'
            ? SubscriptionState.active
            : SubscriptionState.locked;
        _remainingGraceDays = 0;

        debugPrint("🌐 Subscription refreshed from server: ${remoteSub.planName}");
      }

      return true;
    } catch (e) {
      debugPrint("📴 Server refresh failed (offline?): $e");
      return false;
    }
  }

  // ─────────────────────────────────────────────────────
  // MOBILE: Direct server refresh
  // ─────────────────────────────────────────────────────
  Future<void> _refreshFromServerMobile(String token) async {
    // Guard against firing authenticated calls with an empty token (BUG-07):
    // a transient empty/whitespace token would 401 and wrongly lock the app.
    if (token.trim().isEmpty) {
      debugPrint("⏸️ Mobile refresh skipped — no token yet");
      _state = SubscriptionState.locked;
      return;
    }
    try {
      final response = await RemoteSubscriptionService.checkSubscriptionStatus(
        token,
      );
      _serverMessage = response['message'];
      final serverState = response['state'];

      final remoteSub = await RemoteSubscriptionService.getMySubscription(
        token,
      );

      if (remoteSub != null) {
        _currentSubscription = remoteSub;
        // Mobile-app entitlement gate (BUG-05): an active plan without the
        // mobile app blocks the whole mobile app, regardless of sub state.
        _mobileAppBlocked = !remoteSub.hasMobileApp;
        if (_mobileAppBlocked) {
          _state = SubscriptionState.locked;
          debugPrint("🚫 Plan '${remoteSub.planName}' has no mobile app — blocking mobile");
        } else {
          _state = serverState == 'Active'
              ? SubscriptionState.active
              : SubscriptionState.locked;
        }
        _remainingGraceDays = 0;
        debugPrint("🌐 Mobile subscription loaded: ${remoteSub.planName}");
      } else {
        _state = SubscriptionState.locked;
      }
    } catch (e) {
      debugPrint("📴 Mobile server refresh failed: $e");
      _state = SubscriptionState.locked;
    }
  }

  // ─────────────────────────────────────────────────────
  // DESKTOP: Offline validation
  // ─────────────────────────────────────────────────────
  Future<void> _validateLocalSubscription() async {
    if (_currentSubscription == null) {
      debugPrint("❌ No local subscription — locking app");
      _applyBasicPlan();
      return;
    }

    // Anti clock-tamper gate (SUB-04): if the device clock was rolled back
    // before our last server sync, or we've been offline past the grace
    // window, the cached subscription can't be trusted — lock read-only.
    final trusted = await LocalSubscriptionService.offlineTrustValid();
    if (!trusted) {
      debugPrint("🔒 Offline trust failed (clock rollback or grace expired) — locking");
      _applyBasicPlan();
      return;
    }

    final expired = LocalSubscriptionService.isExpired(_currentSubscription!);

    if (expired) {
      debugPrint("⌛ Subscription expired locally — applying basic plan");
      _applyBasicPlan();
    } else {
      final daysLeft = LocalSubscriptionService.daysRemaining(
        _currentSubscription!,
      );
      debugPrint("✅ Subscription valid offline — $daysLeft days remaining");
      _state = SubscriptionState.active;
    }
  }

  void _applySubscriptionState(SubscriptionModel sub) {
    if (LocalSubscriptionService.isExpired(sub)) {
      _applyBasicPlan();
    } else if (sub.isActive) {
      _state = SubscriptionState.active;
    } else {
      _state = SubscriptionState.locked;
    }
  }

  // SUB-04: when there is no valid/active subscription, LOCK the app
  // (read-only) instead of fabricating a 30-day "Basic" active plan. The server
  // is the real authority (expired tenants get 402 on every write); this just
  // aligns the client so it doesn't present write UI it can't use.
  void _applyBasicPlan() {
    _currentSubscription = null;
    _state = SubscriptionState.locked;
  }

  // ─────────────────────────────────────────────────────
  // DESKTOP: Plans — local first, then server
  // ─────────────────────────────────────────────────────
  Future<void> _loadPlans(String token) async {
    final localPlans = await LocalSubscriptionService.loadPlans();
    if (localPlans.isNotEmpty) {
      _plans = localPlans;
      debugPrint("📦 Loaded ${localPlans.length} plans from SQLite");
    }

    try {
      final remotePlans = await RemoteSubscriptionService.getAllPlans();
      if (remotePlans.isNotEmpty) {
        _plans = remotePlans;
        await LocalSubscriptionService.savePlans(_plans);
        debugPrint("🌐 Plans refreshed from server: ${remotePlans.length}");
      }
    } catch (e) {
      debugPrint("📴 Could not refresh plans from server: $e");
    }
  }

  // ─────────────────────────────────────────────────────
  // MOBILE: Plans — direct server
  // ─────────────────────────────────────────────────────
  Future<void> _loadPlansMobile(String token) async {
    try {
      final remotePlans = await RemoteSubscriptionService.getAllPlans();
      if (remotePlans.isNotEmpty) {
        _plans = remotePlans;
        debugPrint("🌐 Mobile plans loaded: ${remotePlans.length}");
      }
    } catch (e) {
      debugPrint("📴 Could not load plans on mobile: $e");
    }
  }

  // ================= TOKEN =================

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  // ================= CHECK STATUS (manual refresh) =================

  Future<void> checkSubscription() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final token = await getToken();
      if (token == null) {
        _state = SubscriptionState.locked;
        _isLoading = false;
        notifyListeners();
        return;
      }

      final response = await RemoteSubscriptionService.checkSubscriptionStatus(
        token,
      );
      final serverState = response['state'];
      _serverMessage = response['message'];

      if (serverState == 'Active') {
        _state = SubscriptionState.active;
        _remainingGraceDays = 0;

        if (response['subscription'] != null) {
          final sub = SubscriptionModel.fromJson(response['subscription']);
          _currentSubscription = sub;

          if (PlatformHelper.isDesktop) {
            await LocalSubscriptionService.saveSubscription(sub);
            await LocalSubscriptionService.saveLastSyncTime();
          }
        }
      } else {
        _state = SubscriptionState.locked;
        _remainingGraceDays = 0;
      }
    } catch (e) {
      _errorMessage = "Subscription check failed: $e";
      if (PlatformHelper.isDesktop) {
        _validateLocalSubscription();
      } else {
        _state = SubscriptionState.locked;
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  // ================= FETCH FULL DETAILS =================

  Future<void> fetchCurrentSubscription() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final token = await getToken();
      if (token == null) return;

      final data = await RemoteSubscriptionService.getMySubscription(token);
      if (data != null) {
        _currentSubscription = data;
        if (PlatformHelper.isDesktop) {
          await LocalSubscriptionService.saveSubscription(data);
          await LocalSubscriptionService.saveLastSyncTime();
        }
      }
    } catch (e) {
      _errorMessage = "Failed to fetch subscription: $e";
      if (PlatformHelper.isDesktop) {
        final local = await LocalSubscriptionService.loadSubscription();
        if (local != null) _currentSubscription = local;
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  // ================= REQUEST PLAN UPGRADE =================

  Future<bool> requestUpgrade({
    required String planId,
    String? filePath,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final token = await getToken();
      if (token == null) return false;

      await RemoteSubscriptionService.requestPlanUpgrade(
        token: token,
        planId: planId,
        filePath: filePath,
      );

      await fetchPlans(forceRefresh: true);
      await fetchSubscriptionHistory(forceRefresh: true);
      await checkSubscription();
      await fetchCurrentSubscription();

      return true;
    } catch (e) {
      _errorMessage = "Upgrade request failed: $e";
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ================= RENEW SUBSCRIPTION =================

  Future<bool> renew({String? filePath}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final token = await getToken();
      if (token == null) return false;

      await RemoteSubscriptionService.renewSubscription(
        token: token,
        filePath: filePath,
      );

      await fetchPlans(forceRefresh: true);
      await fetchSubscriptionHistory(forceRefresh: true);
      await checkSubscription();
      await fetchCurrentSubscription();

      return true;
    } catch (e) {
      _errorMessage = "Renewal failed: $e";
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ================= FETCH PLANS (public) =================

  Future<void> fetchPlans({bool forceRefresh = false}) async {
    if (_plans.isNotEmpty && !forceRefresh) return;

    _isLoading = true;
    notifyListeners();

    try {
      if (PlatformHelper.isDesktop) {
        final local = await LocalSubscriptionService.loadPlans();
        if (local.isNotEmpty) {
          _plans = local;
          _isLoading = false;
          notifyListeners();
        }
      }

      final remote = await RemoteSubscriptionService.getAllPlans();
      if (remote.isNotEmpty) {
        _plans = remote;
        if (PlatformHelper.isDesktop) {
          await LocalSubscriptionService.savePlans(_plans);
        }
      }
    } catch (e) {
      _errorMessage = "Failed to fetch plans: $e";
      if (PlatformHelper.isDesktop) {
        final local = await LocalSubscriptionService.loadPlans();
        if (local.isNotEmpty) _plans = local;
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  // ================= FETCH HISTORY =================

  Future<void> fetchSubscriptionHistory({bool forceRefresh = false}) async {
    if (_subscriptionHistory.isNotEmpty && !forceRefresh) return;

    final token = await getToken();
    if (token == null) return;

    try {
      _subscriptionHistory =
          await RemoteSubscriptionService.getSubscriptionHistory(token);
      notifyListeners();
    } catch (e) {
      _errorMessage = "Failed to fetch history: $e";
    }
  }

  // ================= LOGOUT CLEANUP =================

  Future<void> onLogout() async {
    if (PlatformHelper.isDesktop) {
      await LocalSubscriptionService.clearSubscription();
    }
    _currentSubscription = null;
    _state = SubscriptionState.locked;
    _plans = [];
    _subscriptionHistory = [];
    notifyListeners();
  }

  // ================= CLEAR ERROR =================

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // ================= CHECK EVERY 30 MIN (Desktop Only) =================

  Future<void> checkSubscriptionIfNeeded() async {
    if (!PlatformHelper.isDesktop) return;

    final shouldRefresh =
        await LocalSubscriptionService.shouldRefreshFromServer();
    if (!shouldRefresh) return;

    final token = await getToken();
    if (token == null) return;

    await _refreshFromServerSilently(token);
    notifyListeners();
  }
}