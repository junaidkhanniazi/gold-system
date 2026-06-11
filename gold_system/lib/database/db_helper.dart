import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/app_constants.dart';
import 'package:assan_jewel/core/uuid_util.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;

  static const String databaseName = AppConstants.dbNameProd;
  static const String devDatabaseName = AppConstants.dbNameDev;

  Future<Database> get database async {
    _database ??= await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbName = kReleaseMode ? databaseName : devDatabaseName;

    String path;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      // Desktop: honour the database folder chosen during installation, if
      // present. The NSIS installer writes the chosen path to a sibling
      // file called `database_config.txt` next to gold_system.exe. If the
      // file is missing (dev / `flutter run`) or unreadable, we fall back
      // to the platform default at getApplicationSupportDirectory().
      final installerChoice = await _readInstallerDbDir();
      final baseDir = installerChoice ??
          (await getApplicationSupportDirectory()).path;
      // Make sure the directory actually exists — the installer creates it,
      // but a user who later picked their own path manually may not have.
      try {
        await Directory(baseDir).create(recursive: true);
      } catch (e) {
        debugPrint("⚠️ Could not create DB dir '$baseDir': $e — falling back to app support dir.");
      }
      path = join(baseDir, dbName);
    } else {
      path = join(await getDatabasesPath(), dbName);
    }

    debugPrint("🔥 DB PATH: $path");

    return openDatabase(
      path,
      version: 6,
      onCreate: (db, version) async {
        debugPrint("🔥 Creating tables...");
        await buildBaseSchema(db);
        await applySyncColumns(db); // uuid / isDeleted / deletedAt / updatedAt
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          debugPrint("🔄 Migrating DB: adding subscription tables...");
          await _createSubscriptionTables(db);
        }
        if (oldVersion < 3) {
          debugPrint("🔄 Migrating DB: adding receipt customization columns...");
          await _addReceiptColumns(db);
        }
        if (oldVersion < 4) {
          debugPrint("🔄 Migrating DB: adding settings.shopLogoPath...");
          await _addShopLogoColumn(db);
        }
        if (oldVersion < 5) {
          debugPrint("🔄 Migrating DB: adding sync columns (uuid/tombstones)...");
          await applySyncColumns(db);
        }
        if (oldVersion < 6) {
          debugPrint("🔄 Migrating DB: adding hasMobileApp to subscription/plan tables...");
          await _addMobileAppColumn(db);
        }
      },
    );
  }

  /// Reads the installer-chosen database directory from
  /// `<exe-dir>/database_config.txt`. The NSIS installer writes a single
  /// line containing an absolute folder path. Returns null when the file
  /// is missing or empty so the caller can fall back to the default
  /// platform location (typical in dev / `flutter run`).
  Future<String?> _readInstallerDbDir() async {
    try {
      final exePath = Platform.resolvedExecutable;
      final exeDir = Directory(exePath).parent.path;
      final cfg = File(join(exeDir, 'database_config.txt'));
      if (!await cfg.exists()) return null;
      final raw = (await cfg.readAsString()).trim();
      if (raw.isEmpty) return null;
      return raw;
    } catch (e) {
      debugPrint("⚠️ Could not read database_config.txt: $e");
      return null;
    }
  }

  /// v2 → v3 additive migration: receipt header/footer/terms + tax rate +
  /// tax label + showShopLogo. Safe to run multiple times because each
  /// ALTER is wrapped in a try/catch that ignores "duplicate column"
  /// errors — that way a fresh install (where _createTables already
  /// included the columns) doesn't fail when this path runs by mistake.
  Future<void> _addReceiptColumns(Database db) async {
    Future<void> tryAdd(String column, String def) async {
      try {
        await db.execute('ALTER TABLE settings ADD COLUMN $column $def');
      } catch (e) {
        // ignore: duplicate column or column already exists
        debugPrint("⏩ settings.$column already exists, skipping ($e)");
      }
    }

    await tryAdd('receiptHeader', 'TEXT');
    await tryAdd('receiptFooter', 'TEXT');
    await tryAdd('receiptTerms', 'TEXT');
    await tryAdd('taxRate', 'REAL');
    await tryAdd('taxLabel', 'TEXT');
    await tryAdd('showShopLogo', 'INTEGER DEFAULT 1');
  }

  /// v3 → v4 additive migration: stores the absolute path of a user-
  /// uploaded shop logo so we can render it on PDF + in-app receipts
  /// instead of the gold "A" wordmark fallback.
  Future<void> _addShopLogoColumn(Database db) async {
    try {
      await db.execute('ALTER TABLE settings ADD COLUMN shopLogoPath TEXT');
    } catch (e) {
      debugPrint("⏩ settings.shopLogoPath already exists, skipping ($e)");
    }
  }

  /// v5 → v6 additive migration: plan/subscription `hasMobileApp` flag (BUG-05).
  Future<void> _addMobileAppColumn(Database db) async {
    Future<void> tryAdd(String table) async {
      try {
        await db.execute('ALTER TABLE $table ADD COLUMN hasMobileApp INTEGER DEFAULT 0');
      } catch (e) {
        debugPrint("⏩ $table.hasMobileApp already exists, skipping ($e)");
      }
    }

    await tryAdd('local_subscription');
    await tryAdd('local_plans');
  }

  /// Syncable tables that carry uuid / tombstone / updatedAt sync metadata.
  static const List<String> syncableTables = [
    'users', 'customers', 'suppliers', 'categories', 'jewellery_items',
    'jewellery_images', 'gold_rates', 'sales', 'sale_items', 'payments',
    'old_gold_purchases', 'exchanges', 'repairs', 'custom_orders', 'karigars',
    'karigar_work', 'expenses', 'installment_plans', 'installment_payments',
    'inventory_logs', 'settings', 'permissions',
  ];

  /// v4 → v5 additive migration (also run on fresh installs). Adds the sync
  /// metadata columns to every syncable table and backfills existing rows with
  /// a uuid + updatedAt. Idempotent — duplicate-column ALTERs are ignored.
  static Future<void> applySyncColumns(Database db) async {
    Future<void> tryAdd(String table, String column, String def) async {
      try {
        await db.execute('ALTER TABLE $table ADD COLUMN $column $def');
      } catch (_) {/* column already exists */}
    }

    for (final t in syncableTables) {
      await tryAdd(t, 'uuid', 'TEXT');
      await tryAdd(t, 'isDeleted', 'INTEGER DEFAULT 0');
      await tryAdd(t, 'deletedAt', 'TEXT');
      await tryAdd(t, 'updatedAt', 'TEXT');
      try {
        await db.execute('UPDATE $t SET isDeleted = 0 WHERE isDeleted IS NULL');
      } catch (_) {}
      try {
        await db.execute('UPDATE $t SET updatedAt = createdOn WHERE updatedAt IS NULL');
      } catch (_) {}
      // Backfill uuids for pre-existing rows.
      try {
        final rows = await db.query(t, columns: ['id'], where: "uuid IS NULL OR uuid = ''");
        for (final r in rows) {
          await db.update(t, {'uuid': newUuid()}, where: 'id = ?', whereArgs: [r['id']]);
        }
      } catch (_) {}
    }

    // Durable per-operation failure queue (backoff state) for the sync engine.
    await db.execute('''
CREATE TABLE IF NOT EXISTS sync_failures(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tableName TEXT, rowUuid TEXT, attempts INTEGER DEFAULT 0,
  lastError TEXT, nextRetryAt TEXT
)''');

    // Tombstones for offline deletes. The client hard-deletes rows (so local
    // reads need no isDeleted filter) and records the delete here so the sync
    // engine can propagate it to the server (audit SYNC-02).
    await db.execute('''
CREATE TABLE IF NOT EXISTS sync_tombstones(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tableName TEXT NOT NULL, rowUuid TEXT NOT NULL,
  serverId INTEGER, deletedAt TEXT,
  UNIQUE(tableName, rowUuid)
)''');
  }

  static Future<void> buildBaseSchema(Database db) async {
    await db.execute('''
CREATE TABLE users(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, parentId INTEGER, userId INTEGER, name TEXT, username TEXT,
email TEXT, password TEXT, role TEXT, status INTEGER,
createdOn TEXT, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE customers(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, name TEXT, phone TEXT, address TEXT,
email TEXT, creditBalance REAL DEFAULT 0, createdOn TEXT,
userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE suppliers(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, name TEXT, phone TEXT, address TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE categories(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, name TEXT, description TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE jewellery_items(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, name TEXT, categoryId INTEGER,
metalType TEXT, purity TEXT, grossWeight REAL,
stoneWeight REAL, netWeight REAL, makingChargeType TEXT,
makingCharge REAL, stonePrice REAL, purchasePrice REAL,
salePrice REAL, barcode TEXT, tagNumber TEXT, quantity INTEGER,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE jewellery_images(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, itemId INTEGER, imagePath TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE gold_rates(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, rate24k REAL, rate22k REAL, rate21k REAL,
silverRate REAL, buyRate REAL, sellRate REAL,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE sales(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, invoiceNumber TEXT, customerId INTEGER,
totalAmount REAL DEFAULT 0, discount REAL DEFAULT 0,
finalAmount REAL DEFAULT 0, remainingAmount REAL DEFAULT 0,
paymentStatus TEXT, paymentMethod TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE sale_items(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, saleId INTEGER, itemId INTEGER,
weight REAL, makingCharge REAL, stonePrice REAL,
price REAL, quantity INTEGER DEFAULT 1,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE payments(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, saleId INTEGER, amount REAL,
method TEXT, paymentDate TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE old_gold_purchases(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, customerId INTEGER, grossWeight REAL,
stoneWeight REAL, netWeight REAL, deductionPercent REAL,
finalWeight REAL, rateUsed REAL, totalPaid REAL,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE exchanges(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, customerId INTEGER, oldGoldWeight REAL,
oldGoldPurity TEXT, oldGoldRate REAL, oldGoldValue REAL,
newItemPrice REAL, balanceAmount REAL, notes TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE repairs(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, customerId INTEGER, itemDescription TEXT,
weight REAL, problem TEXT, charges REAL,
deliveryDate TEXT, status TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE custom_orders(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, customerId INTEGER, designDetails TEXT,
estimatedWeight REAL, actualWeight REAL, advancePayment REAL,
deliveryDate TEXT, karigarId INTEGER, status TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE karigars(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, name TEXT, phone TEXT, address TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE karigar_work(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, karigarId INTEGER, goldIssued REAL,
goldReturned REAL, loss REAL, makingCharge REAL, workType TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE expenses(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, title TEXT, amount REAL,
category TEXT, expenseDate TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE installment_plans(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, customerId INTEGER, totalAmount REAL,
advancePayment REAL, remainingAmount REAL, months INTEGER,
startDate TEXT, status TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE installment_payments(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, planId INTEGER, amount REAL,
paymentDate TEXT, createdOn TEXT,
userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE inventory_logs(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, itemId INTEGER, action TEXT,
quantity INTEGER, weight REAL, referenceId INTEGER,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE settings(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, shopName TEXT, shopPhone TEXT,
shopAddress TEXT, currency TEXT,
receiptHeader TEXT, receiptFooter TEXT, receiptTerms TEXT,
taxRate REAL, taxLabel TEXT, showShopLogo INTEGER DEFAULT 1,
shopLogoPath TEXT,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE permissions(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, userId INTEGER, module TEXT,
canCreate INTEGER DEFAULT 0, canRead INTEGER DEFAULT 1,
canUpdate INTEGER DEFAULT 0, canDelete INTEGER DEFAULT 0,
createdOn TEXT, isSynced INTEGER DEFAULT 0
)''');

    await _createSubscriptionTables(db);
  }

  // ─────────────────────────────────────────────────────
  // SUBSCRIPTION TABLES
  // ─────────────────────────────────────────────────────
  static Future<void> _createSubscriptionTables(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS local_subscription(
  id INTEGER PRIMARY KEY,
  userId INTEGER,
  planId INTEGER,
  status TEXT,
  startDate TEXT,
  endDate TEXT,
  paymentProof TEXT,
  planName TEXT,
  price REAL,
  durationDays INTEGER,
  hasOnlineBackup INTEGER DEFAULT 0,
  hasMobileApp INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS local_plans(
  id INTEGER PRIMARY KEY,
  name TEXT,
  price REAL,
  type TEXT,
  durationDays INTEGER,
  hasOnlineBackup INTEGER DEFAULT 0,
  hasMobileApp INTEGER DEFAULT 0,
  status INTEGER DEFAULT 1,
  isDefault INTEGER DEFAULT 0
)''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS subscription_sync_meta(
  key TEXT PRIMARY KEY,
  value TEXT
)''');

    debugPrint("✅ Subscription tables created");
  }

  // ─────────────────────────────────────────────────────
  // RESET DEV DATABASE
  // ─────────────────────────────────────────────────────
  Future<void> resetDevDatabase() async {
    if (!kReleaseMode) {
      String path;
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final appSupportDir = await getApplicationSupportDirectory();
        path = join(appSupportDir.path, devDatabaseName);
      } else {
        path = join(await getDatabasesPath(), devDatabaseName);
      }
      await deleteDatabase(path);
      _database = null;
      debugPrint("🔥 Development database deleted successfully");
    } else {
      debugPrint("❌ Cannot delete production database in release mode");
    }
  }
}
