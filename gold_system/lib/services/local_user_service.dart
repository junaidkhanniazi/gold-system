import 'package:assan_jewel/database/db_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:assan_jewel/models/permission_model.dart';
import 'package:assan_jewel/models/user_model.dart';
import 'package:sqflite/sqflite.dart';

class LocalUserService {
  static final LocalUserService _instance = LocalUserService._internal();
  factory LocalUserService() => _instance;
  LocalUserService._internal();

  Future<Database> get _db async => await DatabaseService().database;

  static const String DEFAULT_ADMIN_EMAIL = 'admin@dreamspos.com';
  static const String OWNER_LOCK_KEY = 'current_owner_key';

  Future<void> init() async {
    await _db;
  }

  // ─────────────────────────────────────────────────────
  // OWNER KEY HELPERS
  // ─────────────────────────────────────────────────────

  /// Computes the canonical owner key for any user.
  /// Owner  → "server:{serverId}" or "local:{id}"
  /// Child  → "server:{parentId}" (ties child to its owner)
  String computeOwnerKey(User u) {
    if (u.role == 'owner') {
      if (u.serverId != null) return 'server:${u.serverId}';
      return 'local:${u.id}';
    } else {
      // child / staff / admin — must belong to a known owner
      if (u.parentId != null) return 'server:${u.parentId}';
      if (u.serverId != null) return 'server:${u.serverId}';
      return 'local:${u.id}';
    }
  }

  /// Returns true if no owner is locked yet (first-ever login).
  Future<bool> isOwnerKeySet() async {
    final key = await getCurrentOwnerKey();
    return key != null && key.isNotEmpty;
  }

  /// Reset the device for reassignment: clear the owner lock and wipe ALL local
  /// tenant data. Safe because a device is single-tenant. Used by
  /// UserProvider.resetDevice() behind an explicit confirmation.
  Future<void> clearOwnerLockAndData() async {
    final db = await _db;
    await db.delete('subscription_sync_meta',
        where: 'key = ?', whereArgs: [OWNER_LOCK_KEY]);
    for (final t in DatabaseService.syncableTables) {
      try {
        await db.delete(t);
      } catch (_) {/* table may not exist in older schemas */}
    }
  }

  /// Core lock gate — call this BEFORE writing any user to SQLite
  /// on the server-fallback path.
  ///
  /// Returns true  → login is permitted for this ownerKey.
  /// Returns false → a DIFFERENT owner already owns this device.
  Future<bool> canOwnerKeyLogin(String candidateOwnerKey) async {
    final currentOwnerKey = await getCurrentOwnerKey();

    if (currentOwnerKey == null || currentOwnerKey.isEmpty) {
      // No owner locked yet — this login will set the lock.
      return true;
    }

    return currentOwnerKey == candidateOwnerKey;
  }

  // ─────────────────────────────────────────────────────
  // USERS CRUD
  // ─────────────────────────────────────────────────────

  Future<void> registerUser(User user) async {
    final db = await _db;
    await db.insert(
      'users',
      user.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    debugPrint('✅ User saved to SQLite: ${user.email}, id: ${user.id}');
  }

  /// LOGIN with device-owner locking logic.
  /// This is the gate for the LOCAL login path.
  Future<User?> loginUser(String email, String password) async {
    final db = await _db;
    final result = await db.query(
      'users',
      where: 'email = ? AND password = ?',
      whereArgs: [email, password],
    );

    if (result.isEmpty) {
      debugPrint('❌ User not found in SQLite: $email');
      return null;
    }

    final user = User.fromMap(result.first);
    debugPrint('✅ User found in SQLite: ${user.email}, id: ${user.id}');

    final String userOwnerKey = computeOwnerKey(user);
    final currentOwnerKey = await getCurrentOwnerKey();

    if (currentOwnerKey != null && currentOwnerKey.isNotEmpty) {
      if (currentOwnerKey != userOwnerKey) {
        debugPrint(
          '❌ Login blocked: device locked to owner "$currentOwnerKey". '
          'Attempting user owner: "$userOwnerKey"',
        );
        return null;
      }
      debugPrint(
        '✅ Owner lock matches. Login permitted for ownerKey: $userOwnerKey',
      );
    } else {
      // First login ever on this device — set the lock now.
      await setCurrentOwnerKey(userOwnerKey);
      debugPrint('🔒 Device owner locked to: $userOwnerKey');
    }

    return user;
  }

  Future<void> updateUserById(User user) async {
    final db = await _db;
    final map = user.toMap();
    map.remove('id');
    await db.update('users', map, where: 'email = ?', whereArgs: [user.email]);
    debugPrint('✅ User updated in SQLite: ${user.email}');
  }

  Future<bool> emailExists(String email) async {
    final db = await _db;
    try {
      final result = await db.query(
        'users',
        where: 'email = ?',
        whereArgs: [email],
      );
      return result.isNotEmpty;
    } catch (e) {
      throw Exception('Email check failed: $e');
    }
  }

  Future<User?> getUserById(int id) async {
    final db = await _db;
    try {
      final result = await db.query('users', where: 'id = ?', whereArgs: [id]);
      return result.isNotEmpty ? User.fromMap(result.first) : null;
    } catch (e) {
      throw Exception('Get user failed: $e');
    }
  }

  Future<int> updateUser(User user) async {
    final db = await _db;
    try {
      if (user.id != null) {
        final existingUser = await getUserById(user.id!);
        if (existingUser?.email == DEFAULT_ADMIN_EMAIL) {
          if (user.email != DEFAULT_ADMIN_EMAIL) {
            throw Exception('Cannot change default admin email');
          }
          if (user.role != 'admin') {
            throw Exception('Cannot change default admin role');
          }
        }
      }
      return await db.update(
        'users',
        user.toMap(),
        where: 'id = ?',
        whereArgs: [user.id],
      );
    } catch (e) {
      throw Exception('Update user failed: $e');
    }
  }

  Future<int> deleteUser(int id) async {
    final db = await _db;
    try {
      final user = await getUserById(id);
      if (user != null && user.email == DEFAULT_ADMIN_EMAIL) {
        throw Exception('Cannot delete default admin account');
      }
      return await db.delete('users', where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      throw Exception('Delete user failed: $e');
    }
  }

  // ─────────────────────────────────────────────────────
  // OWNER CHECK
  // ─────────────────────────────────────────────────────

  Future<bool> ownerExists() async {
    final db = await _db;
    final result = await db.query(
      'users',
      where: 'role = ?',
      whereArgs: ['owner'],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  Future<List<User>> getAllUsers() async {
    final db = await _db;
    try {
      final result = await db.query('users');
      return result.map((map) => User.fromMap(map)).toList();
    } catch (e) {
      throw Exception('Get all users failed: $e');
    }
  }

  Future<List<User>> getUsersByRole(String role) async {
    final db = await _db;
    try {
      final result = await db.query(
        'users',
        where: 'role = ?',
        whereArgs: [role],
      );
      return result.map((map) => User.fromMap(map)).toList();
    } catch (e) {
      throw Exception('Get users by role failed: $e');
    }
  }

  Future<List<User>> getAdmins() async => getUsersByRole('admin');
  Future<List<User>> getStaff() async => getUsersByRole('staff');

  Future<int> updateUserRole(int userId, String newRole) async {
    final db = await _db;
    try {
      final user = await getUserById(userId);
      if (user != null &&
          user.email == DEFAULT_ADMIN_EMAIL &&
          newRole != 'admin') {
        throw Exception('Cannot change default admin role');
      }
      return await db.update(
        'users',
        {'role': newRole},
        where: 'id = ?',
        whereArgs: [userId],
      );
    } catch (e) {
      throw Exception('Update role failed: $e');
    }
  }

  Future<bool> isAdmin(int userId) async {
    final user = await getUserById(userId);
    return user?.isAdmin ?? false;
  }

  Future<bool> isStaff(int userId) async {
    final user = await getUserById(userId);
    return user?.isStaff ?? false;
  }

  Future<bool> isDefaultAdmin(int userId) async {
    final user = await getUserById(userId);
    return user?.email == DEFAULT_ADMIN_EMAIL;
  }

  Future<List<User>> getUnsyncedUsers() async {
    final db = await _db;
    final maps = await db.query('users', where: 'isSynced = ? OR isSynced IS NULL', whereArgs: [0]);
    return maps.map((map) => User.fromMap(map)).toList();
  }

  Future<User?> getUserByEmail(String email) async {
    final db = await _db;
    final result = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
    );
    if (result.isEmpty) return null;
    return User.fromMap(result.first);
  }

  Future<void> updateServerId(int userId, int serverId) async {
    final db = await _db;
    await db.update(
      'users',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<void> updateSyncStatus(int userId, int status) async {
    final db = await _db;
    await db.update(
      'users',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  // ─────────────────────────────────────────────────────
  // PERMISSIONS CRUD
  // ─────────────────────────────────────────────────────

  Future<void> savePermissions(int userId, List<Permission> permissions) async {
    final db = await _db;
    for (var p in permissions) {
      final map = p.toMap();
      map['userId'] = userId;
      await db.insert(
        'permissions',
        map,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    debugPrint("✅ Permissions saved for user $userId");
  }

  Future<void> updatePermissions(
    int userId,
    List<Permission> permissions,
  ) async {
    final db = await _db;
    await db.delete('permissions', where: 'userId = ?', whereArgs: [userId]);
    for (var p in permissions) {
      final map = p.toMap();
      map['userId'] = userId;
      await db.insert('permissions', map);
    }
    debugPrint("✅ Permissions updated for user $userId");
  }

  Future<List<Permission>> getPermissions(int userId) async {
    final db = await _db;
    final result = await db.query(
      'permissions',
      where: 'userId = ?',
      whereArgs: [userId],
    );
    return result.map((e) => Permission.fromMap(e)).toList();
  }

  // ─────────────────────────────────────────────────────
  // OWNER LOCK helpers (use subscription_sync_meta table)
  // ─────────────────────────────────────────────────────

  Future<String?> getCurrentOwnerKey() async {
    final db = await _db;
    final res = await db.query(
      'subscription_sync_meta',
      where: 'key = ?',
      whereArgs: [OWNER_LOCK_KEY],
      limit: 1,
    );
    if (res.isEmpty) return null;
    return res.first['value'] as String?;
  }

  Future<void> setCurrentOwnerKey(String key) async {
    final db = await _db;
    await db.insert('subscription_sync_meta', {
      'key': OWNER_LOCK_KEY,
      'value': key,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateOwnerKeyIfMatches(String oldKey, String newKey) async {
    final current = await getCurrentOwnerKey();
    if (current == oldKey) {
      await setCurrentOwnerKey(newKey);
      debugPrint('🔑 Owner lock updated from $oldKey to $newKey');
    }
  }

  Future<bool> usernameExists(String username) async {
    final db = await _db;
    final result = await db.query(
      'users',
      where: 'username = ?',
      whereArgs: [username],
    );
    return result.isNotEmpty;
  }
}
