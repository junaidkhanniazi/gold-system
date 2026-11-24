import 'dart:convert';

import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/sync/sync_service.dart';
import 'package:assan_jewel/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/models/permission_model.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/server_side_services/remote_user_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../services/local_user_service.dart';
import '../services/trial_service.dart';

class UserProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;

  UserProvider(this.subscriptionProvider);

  final LocalUserService _userService = LocalUserService();
  final RemoteUserService _authService = RemoteUserService();
  SharedPreferences? _prefs;

  List<Permission> _permissions = [];
  List<Permission> get permissions => _permissions;

  bool _isLoading = false;
  String? _errorMessage;
  bool _blockedByDeviceLock = false;
  User? _currentUser;
  List<User> _users = [];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  /// True when the last login failed because this device is bound to another shop.
  bool get blockedByDeviceLock => _blockedByDeviceLock;
  User? get currentUser => _currentUser;
  List<User> get users => _users;

  /// Set from the last login/register response. The auth screen reads
  /// [mustPurchase] to decide whether to land on the dashboard or route the
  /// user straight to the pricing screen after their trial has lapsed.
  DateTime? _trialEndsAt;
  bool _mustPurchase = false;
  DateTime? get trialEndsAt => _trialEndsAt;
  bool get mustPurchase => _mustPurchase;

  /// Pull `trialEndsAt` / `mustPurchase` out of an auth response, persist the
  /// deadline (via the subscription provider) and remember it for routing.
  /// When a paid subscription is already known, an expired historical
  /// `trialEndsAt` on the owner row is ignored so TrialGate cannot kick a
  /// paying shop out.
  Future<void> _applyTrialFromResult(Map<String, dynamic> result) async {
    final paid = subscriptionProvider.currentSubscription != null &&
        subscriptionProvider.isActive;
    if (paid) {
      _trialEndsAt = null;
      _mustPurchase = false;
      await subscriptionProvider.setTrial(null);
      return;
    }
    _trialEndsAt = TrialService.parse(result['trialEndsAt']);
    _mustPurchase = result['mustPurchase'] == true;
    await subscriptionProvider.setTrial(_trialEndsAt);
  }

  /// Apply the subscription embedded in a login response, refresh /status,
  /// then apply trial — paid Active always wins over leftover trialEndsAt.
  Future<void> _applySubscriptionAndTrialAfterLogin(
    Map<String, dynamic> result,
    BuildContext context,
  ) async {
    final subProv = context.read<SubscriptionProvider>();
    final loginSub = result['subscription'];
    if (loginSub is Map<String, dynamic>) {
      await subProv.applyLoginSubscription(loginSub);
    } else if (loginSub is Map) {
      await subProv.applyLoginSubscription(Map<String, dynamic>.from(loginSub));
    }
    await subProv.checkSubscription();
    await _applyTrialFromResult(result);
  }

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  /// ==============================
  /// INIT
  /// ==============================
  Future<void> init() async {
    if (PlatformHelper.isDesktop) {
      await _userService.init();
    }
  }

  /// ==============================
  /// CHANGE PASSWORD (logged-in user)
  /// ==============================
  ///
  /// Verifies [currentPassword] against the stored user record, then writes
  /// [newPassword] back and marks the row as unsynced so the next sync
  /// pushes it to the server.
  ///
  /// Returns `null` on success, otherwise a user-facing error message.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_currentUser == null) {
      return 'You need to sign in to change your password.';
    }
    if (newPassword.length < 8) {
      return 'New password must be at least 8 characters.';
    }
    if (newPassword == currentPassword) {
      return 'New password must be different from the current one.';
    }

    _isLoading = true;
    notifyListeners();
    try {
      // Password is the server auth credential — the server verifies the
      // current password and bumps tokenVersion (revoking other sessions).
      final result = await _authService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      if (result['success'] != true) {
        _isLoading = false;
        notifyListeners();
        return result['error']?.toString() ?? 'Failed to change password.';
      }

      // Keep the desktop local copy in step so offline login uses the new password.
      if (PlatformHelper.isDesktop) {
        final updated = _currentUser!.copyWith(password: newPassword, isSynced: 1);
        await _userService.init();
        await _userService.updateUserById(updated);
        _currentUser = updated;
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getString('saved_password') != null &&
            prefs.getString('saved_email') == updated.email) {
          await prefs.setString('saved_password', newPassword);
        }
      }

      _isLoading = false;
      notifyListeners();
      return null;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Failed to change password: $e';
      notifyListeners();
      return 'Failed to change password. Check your connection and try again.';
    }
  }

  /// Update the logged-in user's own DISPLAY NAME (server-authoritative).
  /// Email and username are immutable identifiers and cannot be changed.
  /// Returns `null` on success, otherwise a user-facing error message.
  Future<String?> updateProfile({
    required String name,
  }) async {
    if (_currentUser == null) return 'You need to sign in first.';
    if (name.trim().isEmpty) return 'Name is required.';

    _isLoading = true;
    notifyListeners();
    try {
      final result = await _authService.updateProfile(name: name.trim());
      if (result['success'] != true) {
        _isLoading = false;
        notifyListeners();
        return result['error']?.toString() ?? 'Failed to update profile.';
      }

      _currentUser = _currentUser!.copyWith(name: name.trim());
      if (PlatformHelper.isDesktop) {
        await _userService.init();
        await _userService.updateUserById(_currentUser!);
      }
      _isLoading = false;
      notifyListeners();
      return null;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Failed to update profile: $e';
      notifyListeners();
      return 'Failed to update profile. Check your connection and try again.';
    }
  }

  /// ==============================
  /// TOKEN
  /// ==============================
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  /// ==============================
  /// PERMISSIONS
  /// ==============================
  Future<void> loadUserPermissions(int userId) async {
    if (PlatformHelper.isDesktop) {
      await _userService.init();
      _permissions = await _userService.getPermissions(userId);
      if (_permissions.isEmpty) {
        debugPrint("⚠️ No permissions found for userId: $userId");
      }
    }
    notifyListeners();
  }

  bool canRead(String module) {
    try {
      return _permissions.firstWhere((p) => p.module == module).canRead == true;
    } catch (_) {
      return false;
    }
  }

  bool canCreate(String module) {
    try {
      return _permissions.firstWhere((p) => p.module == module).canCreate ==
          true;
    } catch (_) {
      return false;
    }
  }

  bool canUpdate(String module) {
    try {
      return _permissions.firstWhere((p) => p.module == module).canUpdate ==
          true;
    } catch (_) {
      return false;
    }
  }

  bool canDelete(String module) {
    try {
      return _permissions.firstWhere((p) => p.module == module).canDelete ==
          true;
    } catch (_) {
      return false;
    }
  }

  /// ==============================
  /// REGISTER (Server)
  /// ==============================
  /// Registers a new shop owner. The shop identity captured on the signup form
  /// ([shopName], [whatsapp], [shopAddress]) is sent along and stored by the
  /// server in the tenant's settings row, so the shop-info screen and every
  /// receipt are already filled in when the owner first signs in.
  Future<bool> goldShopOwnerRegister({
    required String name,
    required String email,
    required String username,
    required String password,
    required String shopName,
    required String whatsapp,
    required String shopAddress,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _prefs ??= await SharedPreferences.getInstance();

      final result = await _authService.registerToServer(
        name: name,
        email: email,
        password: password,
        username: username,
        role: 'owner',
        shopName: shopName,
        whatsapp: whatsapp,
        shopAddress: shopAddress,
      );

      if (result['success'] == true) {
        if (result['token'] != null) {
          await _prefs!.setString('auth_token', result['token']);
        }

        await _prefs!.setBool('is_registered', true);

        final serverUser = result['user'];
        final userId = await _getUserId();

        final user = User(
          id: serverUser['id'],
          name: serverUser['name'],
          email: serverUser['email'],
          username: username,
          password: password,
          role: serverUser['role'],
          createdOn: DateTime.now(),
          userId: userId,
        );

        // if (PlatformHelper.isDesktop) {
        //   await _userService.init();
        //   final exists = await _userService.emailExists(email);
        //   if (!exists) {
        //     await _userService.registerUser(user);
        //   } else {
        //     await _userService.updateUserById(user);
        //   }
        // }
        if (PlatformHelper.isDesktop) {
          await _userService.init();
          final exists = await _userService.emailExists(email);
          if (!exists) {
            await _userService.registerUser(user);
          } else {
            await _userService.updateUserById(user);
          }

          final savedUser = await _userService.getUserByEmail(email);
          if (savedUser != null) {
            _currentUser = savedUser;
            await _prefs!.setInt("user_id", savedUser.id!); // sahi id
          }
        }

        _currentUser = user;

        // Start the 3-day free-trial countdown right after signup.
        await _applyTrialFromResult(result);

        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = result['message'] ?? 'Registration failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'Registration failed: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// ==============================
  /// LOCAL REGISTER (Desktop Only)
  /// ==============================
  Future<bool> registerUser(User user) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (PlatformHelper.isDesktop) {
        final exists = await _userService.emailExists(user.email);
        if (exists) {
          _errorMessage = 'Email already registered';
          _isLoading = false;
          notifyListeners();
          return false;
        }
        await _userService.registerUser(user);
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Registration failed: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// ==============================
  /// SETTINGS LOAD AFTER LOGIN
  /// ==============================
  Future<void> loadSettingsAfterLogin(BuildContext context) async {
    try {
      final settingsProvider = context.read<SettingsProvider>();
      await settingsProvider.init();
      await settingsProvider.loadSettings();
      debugPrint("✅ Settings loaded after login");
    } catch (e) {
      debugPrint("❌ Settings load failed: $e");
    }
  }

  /// ==============================
  /// LOGIN
  /// ==============================
  Future<bool> loginUser(
    String email,
    String password,
    BuildContext context, {
    bool rememberMe = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _blockedByDeviceLock = false;
    notifyListeners();

    try {
      _prefs ??= await SharedPreferences.getInstance();

      if (PlatformHelper.isDesktop) {
        return await _loginDesktop(email, password, context);
      } else {
        return await _loginMobile(email, password, context);
      }
    } catch (e) {
      debugPrint("❌ LOGIN ERROR: $e");
      _errorMessage = 'Login failed: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// ==============================
  /// DESKTOP LOGIN
  /// ==============================
  Future<bool> _loginDesktop(
    String email,
    String password,
    BuildContext context,
  ) async {
    final userId = await _getUserId();
    await _userService.init();

    // ─────────────────────────────────────────────────────
    // PATH 1 — LOCAL LOGIN
    // Lock check is handled inside _userService.loginUser()
    // ─────────────────────────────────────────────────────
    final localUser = await _userService.loginUser(email, password);

    if (localUser != null) {
      _currentUser = localUser;
      await _prefs!.setInt("user_id", _currentUser!.id!);

      bool serverTrialApplied = false;
      try {
        final result = await _authService.loginFromServer(
          login: email,
          password: password,
        );

        if (result['success'] == true && result['token'] != null) {
          final token = result['token'];
          await _prefs!.setString('auth_token', token);
          //await _prefs!.setInt('user_id', userId);

          final serverUser = result['user'];
          final updatedUser = localUser.copyWith(
            serverId: serverUser['id'],
            parentId: serverUser['parentId'],
            role: serverUser['role'],
            isSynced: 1,
            userId: localUser.userId,
          );

          await _userService.updateUserById(updatedUser);
          _currentUser = updatedUser;
          //  Update device owner lock if serverId just got assigned
          if (localUser.serverId == null && updatedUser.serverId != null) {
            final oldKey = _userService.computeOwnerKey(
              localUser,
            ); // e.g., "local:1"
            final newKey = _userService.computeOwnerKey(
              updatedUser,
            ); // e.g., "server:18"
            await _userService.updateOwnerKeyIfMatches(oldKey, newKey);
          }

          // Trial + subscription: paid Active must win over leftover
          // users.trialEndsAt so TrialGate never false-positive logouts.
          await _applySubscriptionAndTrialAfterLogin(result, context);
          serverTrialApplied = true;

          try {
            // Rebuilt offline sync engine (orchestrated, idempotent, tombstone +
            // FK-remap aware). `since=null` on an empty DB pulls a full snapshot.
            await SyncService.syncAll();
          } catch (e) {
            debugPrint(" Sync skipped: $e");
          }
        }
      } catch (e) {
        debugPrint(" Server login skipped: $e");
      }

      // Offline desktop login (server unreachable): the server couldn't tell us
      // the trial state, so derive it from the locally-persisted deadline and
      // the cached subscription. Trial over + no usable subscription => buy.
      if (!serverTrialApplied) {
        _trialEndsAt = await TrialService.load();
        await subscriptionProvider.setTrial(_trialEndsAt);
        _mustPurchase = !TrialService.isActive(_trialEndsAt) &&
            subscriptionProvider.currentSubscription == null;
      }

      await loadUserPermissions(_currentUser!.id!);
      await loadSettingsAfterLogin(context);

      _isLoading = false;
      notifyListeners();
      return true;
    }

    // ─────────────────────────────────────────────────────
    // PATH 2 — SERVER FALLBACK LOGIN
    // Local had no record — try server. But we MUST check
    // the device lock BEFORE writing the user to SQLite.
    // ─────────────────────────────────────────────────────
    debugPrint("🌍 Local login failed. Trying server login...");

    final result = await _authService.loginFromServer(
      login: email,
      password: password,
    );

    if (result['success'] != true) {
      _errorMessage = result['message'] ?? 'Invalid email or password';
      _isLoading = false;
      notifyListeners();
      return false;
    }

    final token = result['token'];
    final serverUser = result['user'];

    if (token == null || token.toString().isEmpty) {
      _errorMessage = "Invalid server token";
      _isLoading = false;
      notifyListeners();
      return false;
    }

    // ⚠️ LOCK CHECK — build the candidate owner key from server
    // response BEFORE touching SQLite.
    final String serverRole = serverUser['role'] ?? '';
    final int? serverServerId = serverUser['id'];
    final int? serverParentId = serverUser['parentId'];

    // Mirror the same key logic as LocalUserService.computeOwnerKey()
    final String candidateOwnerKey = () {
      if (serverRole == 'owner') {
        if (serverServerId != null) return 'server:$serverServerId';
        // No serverId yet — will be a local key after save; allow through
        // and the lock will be set when loginUser() runs below.
        return '';
      } else {
        if (serverParentId != null) return 'server:$serverParentId';
        if (serverServerId != null) return 'server:$serverServerId';
        return '';
      }
    }();

    if (candidateOwnerKey.isNotEmpty) {
      final allowed = await _userService.canOwnerKeyLogin(candidateOwnerKey);
      if (!allowed) {
        debugPrint(
          '❌ Server-path login blocked: device is locked to a different owner. '
          'Candidate key: $candidateOwnerKey',
        );
        _blockedByDeviceLock = true;
        _errorMessage =
            'This device is registered to a different account. '
            'Please use the correct account to log in.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    }

    // Lock check passed — safe to write to SQLite now.
    await _prefs!.setString('auth_token', token);
    await _prefs!.setInt('user_id', userId);

    final newUser = User(
      serverId: serverUser['id'],
      parentId: serverUser['parentId'],
      name: serverUser['name'],
      email: serverUser['email'],
      password: password,
      role: serverUser['role'],
      createdOn: DateTime.now(),
      isSynced: 1,
      username: '${serverUser['username']}',
      userId: userId,
    );

    final exists = await _userService.emailExists(email);
    if (!exists) {
      await _userService.registerUser(newUser);
    } else {
      await _userService.updateUserById(newUser);
    }

    // loginUser() will set the lock on first login, or verify it on
    // subsequent logins — this is the authoritative lock-set point.
    final refreshedUser = await _userService.loginUser(email, password);
    if (refreshedUser == null) {
      throw Exception("User reload failed after server login");
    }

    _currentUser = refreshedUser;
    await _prefs!.setInt("user_id", _currentUser!.id!);
    await loadUserPermissions(_currentUser!.id!);
    await _applySubscriptionAndTrialAfterLogin(result, context);

    try {
      await SyncService.syncAll();
    } catch (e) {
      debugPrint("⚠️ Sync failed but login continues: $e");
    }

    await loadSettingsAfterLogin(context);

    _isLoading = false;
    notifyListeners();
    return true;
  }

  /// ==============================
  /// MOBILE LOGIN — server only
  /// ==============================
  Future<bool> _loginMobile(
    String email,
    String password,
    BuildContext context,
  ) async {
    final userId = await _getUserId();

    final result = await _authService.loginFromServer(
      login: email,
      password: password,
    );

    if (result['success'] == true) {
      final token = result['token'];
      final serverUser = result['user'];

      if (token == null || token.toString().isEmpty) {
        _errorMessage = "Invalid server token";
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // One-tenant-per-device (online path): bind the device to the first shop
      // that logs in; reject a different shop. An owner and its sub-users share
      // the same owner key (parentId || own id).
      final ownerKey = serverUser['parentId'] != null
          ? 'server:${serverUser['parentId']}'
          : 'server:${serverUser['id']}';
      final boundKey = _prefs!.getString('device_owner_key');
      if (boundKey != null && boundKey.isNotEmpty && boundKey != ownerKey) {
        _blockedByDeviceLock = true;
        _errorMessage =
            'This device is registered to a different account. '
            'Please use the correct account to log in.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
      if (boundKey == null || boundKey.isEmpty) {
        await _prefs!.setString('device_owner_key', ownerKey);
      }

      await _prefs!.setString('auth_token', token);
      await _prefs!.setInt('user_id', userId);

      _currentUser = User(
        id: serverUser['id'],
        serverId: serverUser['id'],
        parentId: serverUser['parentId'],
        name: serverUser['name'],
        email: serverUser['email'],
        password: password,
        role: serverUser['role'],
        createdOn: DateTime.now(),
        isSynced: 1,
        username: '${serverUser['username']}',
        userId: userId,
      );

      await _prefs!.setInt("user_id", _currentUser!.id!);

      if (result['permissions'] != null) {
        _permissions = (result['permissions'] as List)
            .map((e) => Permission.fromMap(e))
            .toList();
      }

      // Persist the session so an app restart can restore currentUser +
      // permissions WITHOUT a fresh login (mobile is online-only and has no
      // local user table). Without this the owner bypass / permission gates
      // break after relaunch and the user appears "logged out".
      await _cacheMobileSession();

      await _applySubscriptionAndTrialAfterLogin(result, context);
      await loadSettingsAfterLogin(context);

      _isLoading = false;
      notifyListeners();
      return true;
    }

    _errorMessage = result['message'] ?? 'Invalid email or password';
    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// ==============================
  /// MOBILE SESSION CACHE
  /// ==============================
  /// Snapshot the logged-in user + permissions to prefs so [loadCurrentUser]
  /// can rehydrate the session after an app restart (mobile only — desktop
  /// restores from SQLite). Cleared on logout / device reset.
  Future<void> _cacheMobileSession() async {
    if (PlatformHelper.isDesktop) return;
    _prefs ??= await SharedPreferences.getInstance();
    if (_currentUser == null) return;
    final blob = {
      'user': _currentUser!.toMap(),
      'permissions': _permissions.map((e) => e.toMap()).toList(),
    };
    await _prefs!.setString('cached_session', jsonEncode(blob));
  }

  /// ==============================
  /// LOGOUT
  /// ==============================
  Future<void> logout() async {
    _currentUser = null;
    _permissions = [];
    await _prefs!.remove('saved_email');
    await _prefs!.remove('saved_password');
    await _prefs!.remove('auth_token');
    await _prefs!.remove('user_id');
    await _prefs!.remove('cached_session');
    notifyListeners();
  }

  /// Reset this device so a DIFFERENT shop can take it over. Wipes ALL local
  /// data + clears the device lock (desktop) and the online binding. Destructive
  /// — call only behind an explicit confirmation dialog.
  Future<void> resetDevice() async {
    if (PlatformHelper.isDesktop) {
      await _userService.clearOwnerLockAndData();
    }
    await _prefs!.remove('device_owner_key');
    await _prefs!.remove('last_sync_time');
    await _prefs!.remove('sync_cursor');
    // A new owner is taking over this device — drop the old trial deadline and
    // clock guard so neither suppresses/grants a trial for the next account.
    await TrialService.clear();
    await TrialService.clearHighWater();
    _trialEndsAt = null;
    _blockedByDeviceLock = false;
    await subscriptionProvider.setTrial(null);
    await logout();
  }

  /// ==============================
  /// GET ALL USERS
  /// ==============================
  Future<void> getAllUsers() async {
    _isLoading = true;
    notifyListeners();

    try {
      if (PlatformHelper.isDesktop) {
        _users = await _userService.getAllUsers();
        debugPrint("✅ Desktop Users fetched: ${_users.length}");
      } else {
        final response = await _authService.getUsersFromServer();

        if (response['success']) {
          final List usersJson = response['users'];
          _users = usersJson.map((e) => User.fromJson(e)).toList();
          debugPrint("✅ Mobile Users fetched: ${_users.length}");
          for (var user in _users) {
            debugPrint(
              "👤 User -> ID: ${user.id}, Name: ${user.name}, Email: ${user.email}",
            );
          }
        } else {
          throw response['message'];
        }
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      debugPrint("❌ ERROR in getAllUsers: $e");
      _errorMessage = 'Failed to fetch users: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// ==============================
  /// OWNER EXISTS (Desktop Only)
  /// ==============================
  Future<bool> ownerExists() async {
    if (!PlatformHelper.isDesktop) return false;
    await _userService.init();
    return await _userService.ownerExists();
  }

  /// ==============================
  /// DELETE USER
  /// ==============================
  Future<bool> deleteUser(int id) async {
    try {
      if (PlatformHelper.isDesktop) {
        // Deactivate on the server first; otherwise the user can still log
        // in online and syncFromServer re-adds them to the local list.
        final user = await _userService.getUserById(id);
        if (user?.serverId != null) {
          final res = await _authService.deleteUser(user!.serverId!);
          if (res['success'] != true) {
            _errorMessage = res['message'] ?? "Delete failed";
            return false;
          }
        }
        await _userService.deleteUser(id);
      } else {
        final res = await _authService.deleteUser(id);
        if (res['success'] != true) {
          _errorMessage = res['message'] ?? "Delete failed";
          return false;
        }
      }
      return true;
    } catch (e) {
      _errorMessage = "Delete failed";
      return false;
    }
  }

  /// ==============================
  /// CREATE USER WITH PERMISSIONS
  /// ==============================
  Future<bool> createUserWithPermissions(
    User user,
    List<Permission> permissions,
  ) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();
      // Duplicate email check (local)
      if (PlatformHelper.isDesktop) {
        await _userService.init();
        final emailExists = await _userService.emailExists(user.email);
        if (emailExists) {
          _errorMessage = "A user with this email already exists.";
          _isLoading = false;
          notifyListeners();
          return false;
        }
      }

      //  Duplicate username check (ADD THIS)
      final usernameExists = await _userService.usernameExists(user.username);
      if (usernameExists) {
        _errorMessage = "A user with this username already exists.";
        _isLoading = false;
        notifyListeners();
        return false;
      }
      final userWithUserId = user.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        await _userService.init();

        await _userService.registerUser(userWithUserId);
        final savedUser = await _userService.getUserByEmail(user.email);

        if (savedUser == null) throw Exception("Local user save failed");

        final fixedPermissions = permissions
            .map(
              (p) => Permission(
                userId: savedUser.id!,
                module: p.module,
                canCreate: p.canCreate,
                canRead: p.canRead,
                canUpdate: p.canUpdate,
                canDelete: p.canDelete,
                createdOn: p.createdOn,
              ),
            )
            .toList();

        await _userService.savePermissions(savedUser.id!, fixedPermissions);

        try {
          if (_currentUser?.serverId != null) {
            final result = await _authService.createUserWithPermissions(
              name: user.name,
              email: user.email,
              password: user.password,
              username: user.username,
              role: user.role,
              parentId: _currentUser!.serverId!,
              permissions: permissions.map((e) => e.toMap()).toList(),
              homeBranchId: user.homeBranchId,
            );

            if (result['success'] == true && result['user'] != null) {
              final updatedUser = savedUser.copyWith(
                serverId: result['user']['id'],
                parentId: result['user']['parentId'],
                isSynced: 1,
                userId: userId,
              );
              await _userService.updateUser(updatedUser);
            }
          }
        } catch (e) {
          debugPrint("❌ Server sync error: $e");
        }
      } else {
        await _authService.createUserWithPermissions(
          name: user.name,
          email: user.email,
          password: user.password,
          username: user.username,
          role: user.role,
          parentId: _currentUser!.serverId!,
          permissions: permissions.map((e) => e.toMap()).toList(),
          homeBranchId: user.homeBranchId,
        );
      }

      await getAllUsers();
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = "User creation failed: $e";
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// ==============================
  /// UPDATE USER WITH PERMISSIONS
  /// ==============================
  Future<bool> updateUserWithPermissions(
    User user,
    List<Permission> permissions,
  ) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();
      final userWithUserId = user.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        await _userService.init();
        await _userService.updateUser(userWithUserId);
        await _userService.updatePermissions(user.id!, permissions);

        try {
          if (user.serverId != null) {
            await _authService.updateUserWithPermissions(
              userId: (user.serverId ?? user.id)!,
              name: user.name,
              username: user.username,
              role: user.role,
              permissions: permissions.map((e) => e.toMap()).toList(),
              password: user.password,
              homeBranchId: user.homeBranchId,
            );
          }
        } catch (e) {
          debugPrint("❌ Server update error: $e");
        }
      } else {
        await _authService.updateUserWithPermissions(
          userId: (user.serverId ?? user.id)!,
          name: user.name,
          username: user.username,
          role: user.role,
          permissions: permissions.map((e) => e.toMap()).toList(),
          password: user.password,
          homeBranchId: user.homeBranchId,
        );
      }

      await getAllUsers();
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = "User update failed: $e";
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// ==============================
  /// LOAD CURRENT USER
  /// ==============================
  // Future<void> loadCurrentUser() async {
  //   _prefs ??= await SharedPreferences.getInstance();
  //   final userId = _prefs!.getInt("user_id");
  //   if (userId == null) return;

  //   if (PlatformHelper.isDesktop) {
  //     await _userService.init();
  //     final user = await _userService.getUserById(userId);
  //     if (user != null) {
  //       _currentUser = user;
  //       await loadUserPermissions(user.id!);
  //     } else {
  //       print("❌ User not found in SQLite for id: $userId");
  //     }
  //   }

  //   notifyListeners();
  // }

  Future<void> loadCurrentUser() async {
    _prefs ??= await SharedPreferences.getInstance();
    final userId = _prefs!.getInt("user_id");
    if (userId == null) return;

    // ── MOBILE: rehydrate from the cached session snapshot ──
    // Mobile has no local user table, so without this the session (currentUser
    // + permissions) is lost on every relaunch and the user looks logged out.
    if (!PlatformHelper.isDesktop) {
      if (_currentUser != null) return;
      final raw = _prefs!.getString('cached_session');
      if (raw == null) return;
      try {
        final blob = jsonDecode(raw) as Map<String, dynamic>;
        _currentUser = User.fromMap(
          Map<String, dynamic>.from(blob['user'] as Map),
        );
        final perms = (blob['permissions'] as List?) ?? const [];
        _permissions = perms
            .map((e) => Permission.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
        debugPrint('🔁 Mobile session restored for ${_currentUser!.email}');
      } catch (e) {
        debugPrint('⚠️ Failed to restore cached mobile session: $e');
      }
      notifyListeners();
      return;
    }

    if (PlatformHelper.isDesktop) {
      await _userService.init();
      final user = await _userService.getUserById(userId);
      if (user != null) {
        // ✅ Owner lock check
        final String userOwnerKey = _userService.computeOwnerKey(user);
        final currentOwnerKey = await _userService.getCurrentOwnerKey();

        if (currentOwnerKey != null &&
            currentOwnerKey.isNotEmpty &&
            currentOwnerKey != userOwnerKey) {
          // Lock mismatch – session khatam karo
          debugPrint('❌ Owner lock mismatch in loadCurrentUser – logging out');
          await logout();
          _currentUser = null;
          notifyListeners();
          return;
        }

        _currentUser = user;
        await loadUserPermissions(user.id!);
      } else {
        // User row nahi mili – session clear
        await logout();
      }
    }
    notifyListeners();
  }

  /// ==============================
  /// GET USER PERMISSIONS
  /// ==============================
  Future<List<Permission>> getUserPermissions(int userId) async {
    if (PlatformHelper.isDesktop) {
      await _userService.init();
      return await _userService.getPermissions(userId);
    }
    return _permissions;
  }

  /// ==============================
  /// SYNC UNSYNCED USERS (Desktop Only)
  /// ==============================
  Future<void> syncUnsyncedUsers() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final unsyncedUsers = await _userService.getUnsyncedUsers();

    for (final user in unsyncedUsers) {
      try {
        if (user.serverId == null) {
          final perms = await _userService.getPermissions(user.id!);
          final result = await _authService.createUserWithPermissions(
            name: user.name,
            email: user.email,
            password: user.password,
            username: user.username,
            role: user.role,
            parentId: _currentUser!.serverId!,
            permissions: perms.map((e) => e.toMap()).toList(),
            homeBranchId: user.homeBranchId,
          );
          final serverId = result["user"]?["id"];
          if (serverId != null) {
            await _userService.updateServerId(user.id!, serverId);
          }
        } else {
          final perms = await _userService.getPermissions(user.id!);
          await _authService.updateUserWithPermissions(
            userId: (user.serverId ?? user.id)!,
            name: user.name,
            username: user.username,
            role: user.role,
            permissions: perms.map((e) => e.toMap()).toList(),
            homeBranchId: user.homeBranchId,
          );
        }
        await _userService.updateSyncStatus(user.id!, 1);
      } catch (e) {
        debugPrint("❌ User sync failed: $e");
      }
    }

    await getAllUsers();
  }

  /// ==============================
  /// CAN SYNC
  /// ==============================
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final token = await getToken();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && token != null && hasBackup;
  }
}
