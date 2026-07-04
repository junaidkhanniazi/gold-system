import 'package:flutter/material.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/plan_model.dart';
import 'package:assan_jewel/models/subscription_model.dart';
import 'package:assan_jewel/services/local_subscription_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_subscription_service.dart';
import 'package:assan_jewel/services/trial_service.dart';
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

  /// Owner's 3-day free-trial deadline (server-issued, persisted locally via
  /// [TrialService]). While the trial is live the app is fully writable even
  /// though there is no subscription row yet.
  DateTime? _trialEndsAt;

  /// Anti clock-rollback guard. [_clockHighWater] is the latest device time we
  /// have ever observed; [_clockTampered] latches true once the clock is found
  /// running behind it (someone wound the clock back to extend the trial).
  DateTime? _clockHighWater;
  bool _clockTampered = false;
  DateTime? _lastHwPersist;

  bool get isClockTampered => _clockTampered;

  /// `true` once a [bootstrap] actually reached the subscription server and got
  /// an authoritative answer. The splash uses this to avoid the
  /// "valid paid session → wrongly forced to pricing" trap when the very first
  /// status call after relaunch fails (offline/transient): if the server was
  /// never reached we keep the user in the app instead of redirecting on a
  /// possibly-stale `mustPurchase`. Always `true` on desktop (it has a trusted
  /// local subscription cache to fall back on).
  bool _bootstrapReachedServer = false;
  bool get bootstrapReachedServer => _bootstrapReachedServer;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  SubscriptionState get state => _state;
  int get remainingGraceDays => _remainingGraceDays;
  SubscriptionModel? get currentSubscription => _currentSubscription;

  bool get isActive => _state == SubscriptionState.active;
  bool get isGrace => _state == SubscriptionState.grace;
  bool get isLocked => _state == SubscriptionState.locked;

  // ================= TRIAL =================

  DateTime? get trialEndsAt => _trialEndsAt;

  /// `true` while the free trial window is still open. A detected clock
  /// rollback immediately ends the trial (no extending it by winding the
  /// clock back).
  bool get isTrialActive =>
      !_clockTampered && TrialService.isActive(_trialEndsAt);

  /// Remaining trial time (never negative). [Duration.zero] when expired/unset.
  Duration get trialRemaining =>
      _clockTampered ? Duration.zero : TrialService.remaining(_trialEndsAt);

  /// `true` when there is a genuinely usable, paid subscription backing access.
  bool get _hasActivePaid =>
      _state == SubscriptionState.active && _currentSubscription != null;

  /// `true` when the user must buy a plan before they can use the app: no
  /// active paid subscription, no live trial, and nothing pending. Drives the
  /// post-login / splash redirect to the pricing screen and the trial
  /// auto-logout. Computed locally so it is offline-safe. Note it does NOT
  /// depend on [_state] being `locked` — that decoupling is what makes the
  /// auto-logout fire reliably the instant the trial lapses.
  bool get mustPurchase =>
      !_hasActivePaid && !isTrialActive && _currentSubscription == null;

  bool get _isPending => (_serverMessage ?? '').toLowerCase().contains('pending');

  /// Narrow trigger for the trial auto-logout. Fires ONLY for a session whose
  /// access basis is the free trial (a trial deadline is set and there is no
  /// subscription record), once that trial has lapsed or the clock was tampered
  /// with. Deliberately conservative so it never kicks out a paying customer or
  /// someone whose renewal payment is pending approval.
  bool get shouldForceLogoutForTrial =>
      _trialEndsAt != null &&
      !isTrialActive &&
      !_hasActivePaid &&
      _currentSubscription == null &&
      !_isPending;

  /// Set/refresh the trial deadline (called right after login/register with the
  /// server-issued value) and persist it for offline restarts. A successful
  /// server round-trip also re-anchors the clock guard to "now", clearing any
  /// stale tamper latch (the server is the real authority while online).
  Future<void> setTrial(DateTime? trialEndsAt, {bool serverVerified = true}) async {
    _trialEndsAt = trialEndsAt;
    await TrialService.save(trialEndsAt);
    if (serverVerified) {
      _clockTampered = false;
      _clockHighWater = DateTime.now();
      _lastHwPersist = _clockHighWater;
      await TrialService.saveHighWater(_clockHighWater!);
    }
    notifyListeners();
  }

  /// Sync the trial deadline out of a `/status` server response (which now
  /// carries `trialEndsAt`). Lets a long-open session detect trial expiry from
  /// the server without forcing a re-login, and re-anchors the clock guard.
  Future<void> _applyTrialFromStatus(Map<String, dynamic> response) async {
    if (!response.containsKey('trialEndsAt')) return;
    _trialEndsAt = TrialService.parse(response['trialEndsAt']);
    await TrialService.save(_trialEndsAt);
    _clockTampered = false;
    _clockHighWater = DateTime.now();
    _lastHwPersist = _clockHighWater;
    await TrialService.saveHighWater(_clockHighWater!);
  }

  /// Lightweight periodic poll used by [TrialGate]: refreshes trial state from
  /// the server WITHOUT toggling the global loading flag (so the subscription
  /// guard doesn't flash its full-screen spinner). Best-effort — offline errors
  /// are swallowed and the local deadline + clock guard take over.
  Future<void> refreshTrialSilently() async {
    final token = await getToken();
    if (token == null) return;
    try {
      final response =
          await RemoteSubscriptionService.checkSubscriptionStatus(token);
      await _applyTrialFromStatus(response);
      if (response['state'] == 'Active') {
        _state = SubscriptionState.active;
      }
      notifyListeners();
    } catch (_) {
      // Offline — keep using the locally-persisted deadline.
    }
  }

  /// Drive the anti clock-rollback guard. Called every tick by [TrialGate].
  /// Latches [_clockTampered] when the device clock is found running behind the
  /// highest time we have ever seen (beyond [TrialService.rollbackTolerance]);
  /// otherwise advances the high-water mark (persisted at most every ~15s).
  Future<void> guardClock() async {
    final now = DateTime.now();
    final hw = _clockHighWater;

    if (hw != null && now.isBefore(hw.subtract(TrialService.rollbackTolerance))) {
      if (!_clockTampered) {
        _clockTampered = true;
        notifyListeners();
      }
      return;
    }

    if (hw == null || now.isAfter(hw)) {
      _clockHighWater = now;
      // Throttle prefs writes — persisting every second is wasteful, and a
      // rollback while the app is closed is still caught within ~15s of truth.
      if (_lastHwPersist == null ||
          now.difference(_lastHwPersist!).inSeconds >= 15) {
        _lastHwPersist = now;
        await TrialService.saveHighWater(now);
      }
    }
  }

  /// `true` when the app should run in **read-only mode**: existing data is
  /// still browsable, but Create/Update/Delete actions are blocked.
  /// Mirrors the locked state but is named to convey UX intent — UI code
  /// should read [isReadOnly] rather than [isLocked] when deciding whether
  /// to disable write affordances. An active free trial grants full write
  /// access even without a subscription.
  bool get isReadOnly =>
      _state == SubscriptionState.locked && !isTrialActive;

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
    // Desktop has a trusted local cache, so its post-bootstrap state is always
    // authoritative. Mobile must actually reach the server (set below) before
    // we trust a `mustPurchase` redirect.
    _bootstrapReachedServer = PlatformHelper.isDesktop;
    notifyListeners();

    // Restore the trial deadline first so isReadOnly/mustPurchase are correct
    // even on an offline desktop restart (where login never hits the server).
    _trialEndsAt = await TrialService.load();

    // Anti clock-rollback: if the device clock now reads earlier than the
    // highest time we ever recorded, the clock was wound back while the app
    // was closed — don't trust the local trial deadline.
    _clockHighWater = await TrialService.loadHighWater();
    final now = DateTime.now();
    if (_clockHighWater != null &&
        now.isBefore(_clockHighWater!.subtract(TrialService.rollbackTolerance))) {
      _clockTampered = true;
    } else if (_clockHighWater == null || now.isAfter(_clockHighWater!)) {
      _clockHighWater = now;
      _lastHwPersist = now;
      await TrialService.saveHighWater(now);
    }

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
      await _applyTrialFromStatus(response);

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
      // We got an authoritative answer from the server — safe for the splash
      // to trust mustPurchase now.
      _bootstrapReachedServer = true;
      _serverMessage = response['message'];
      final serverState = response['state'];
      await _applyTrialFromStatus(response);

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
      await _applyTrialFromStatus(response);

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