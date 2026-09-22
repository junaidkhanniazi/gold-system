import 'dart:convert';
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

  /// Absolute path of the SQLite file the app actually opened. Exposed so
  /// support/diagnostics can tell an operator where their data really lives
  /// when the installer-chosen folder had to be abandoned.
  static String? resolvedDbPath;

  /// True when the installer-chosen folder was unusable and we silently fell
  /// back to the platform default, so the UI can warn instead of pretending
  /// everything is fine.
  static bool usedFallbackDbDir = false;

  Future<Database> _initDB() async {
    final dbName = kReleaseMode ? databaseName : devDatabaseName;

    String path;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      // Desktop: honour the database folder chosen during installation, if
      // present. The NSIS installer writes the chosen path to a sibling
      // file called `database_config.txt` next to gold_system.exe. If the
      // file is missing (dev / `flutter run`), unreadable, or *not writable*
      // by the account actually running the app, we fall back to the
      // platform default at getApplicationSupportDirectory().
      //
      // The writability probe is the important part. The installer runs
      // elevated (`RequestExecutionLevel admin`), so the folder it recorded
      // can easily belong to a different profile — the admin who approved
      // the UAC prompt — or sit somewhere read-only like Program Files. The
      // app itself then runs unelevated, sqlite returns SQLITE_CANTOPEN
      // (code 14), and login fails before the user can do anything about it.
      // Merely creating the directory does not prove we can write into it.
      final installerChoice = await _readInstallerDbDir();
      final fallbackDir = (await getApplicationSupportDirectory()).path;

      String? baseDir;
      for (final candidate in <String?>[installerChoice, fallbackDir]) {
        if (candidate == null || candidate.trim().isEmpty) continue;
        if (await isUsableDbDir(candidate)) {
          baseDir = candidate;
          break;
        }
        debugPrint("⚠️ DB dir '$candidate' is not writable — trying next candidate.");
      }

      // Nothing was usable. Fall through to the platform default anyway so
      // the error sqlite throws names a path the user can act on.
      baseDir ??= fallbackDir;
      usedFallbackDbDir = installerChoice != null && baseDir != installerChoice;
      if (usedFallbackDbDir) {
        debugPrint(
          "❗ Installer DB folder '$installerChoice' was unusable — "
          "using '$baseDir' instead.",
        );
      }
      path = join(baseDir, dbName);
    } else {
      path = join(await getDatabasesPath(), dbName);
    }

    resolvedDbPath = path;
    debugPrint("🔥 DB PATH: $path");

    return openDatabase(
      path,
      version: 9,
      onCreate: (db, version) async {
        debugPrint("🔥 Creating tables...");
        await buildBaseSchema(db);
        await applyGoldCalcColumns(db); // wastage / purity / per-line rate
        await applyOldGoldPaymentColumns(db);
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
        if (oldVersion < 7) {
          debugPrint("🔄 Migrating DB: adding gold-rate / wastage / purity columns...");
          await applyGoldCalcColumns(db);
        }
        if (oldVersion < 8) {
          debugPrint("🔄 Migrating DB: adding customer_ledger_entries...");
          await _createCustomerLedgerEntriesTable(db);
          await applySyncColumns(db);
        }
        if (oldVersion < 9) {
          debugPrint("🔄 Migrating DB: old gold payment status columns...");
          await applyOldGoldPaymentColumns(db);
        }
      },
    );
  }

  /// Decodes `database_config.txt` defensively: strips a UTF-8 or UTF-16LE
  /// BOM, handles UTF-16LE written without one, and falls back to a lenient
  /// Latin-1 read if the bytes are not valid UTF-8.
  @visibleForTesting
  static String decodeConfigBytes(List<int> bytes) {
    var b = List<int>.from(bytes);

    // UTF-8 BOM
    if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) {
      b = b.sublist(3);
    } else if (b.length >= 2 && b[0] == 0xFF && b[1] == 0xFE) {
      // UTF-16LE BOM
      return String.fromCharCodes(_toUtf16(b.sublist(2)));
    }

    // UTF-16LE without a BOM shows up as ASCII bytes interleaved with NULs.
    if (b.length >= 4 && b[1] == 0x00 && b[3] == 0x00) {
      return String.fromCharCodes(_toUtf16(b));
    }

    try {
      return utf8.decode(b);
    } catch (_) {
      // Legacy ANSI codepage we cannot identify — keep the ASCII subset
      // rather than failing outright.
      return latin1.decode(b, allowInvalid: true);
    }
  }

  static List<int> _toUtf16(List<int> b) {
    final out = <int>[];
    for (var i = 0; i + 1 < b.length; i += 2) {
      out.add(b[i] | (b[i + 1] << 8));
    }
    return out;
  }

  /// True when [dir] exists (or can be created) *and* this process can
  /// actually write into it. On Windows, being able to create the folder is
  /// not enough: an elevated installer can leave behind a directory the
  /// unelevated app may only read, which surfaces later as the opaque
  /// SQLITE_CANTOPEN (code 14) at `openDatabase`. Probing with a real file
  /// turns that into a recoverable condition at startup.
  @visibleForTesting
  Future<bool> isUsableDbDir(String dir) async {
    try {
      await Directory(dir).create(recursive: true);
      final probe = File(
        join(dir, '.assanjewel_write_probe_${DateTime.now().microsecondsSinceEpoch}'),
      );
      await probe.writeAsString('ok', flush: true);
      await probe.delete();
      return true;
    } catch (e) {
      debugPrint("⚠️ DB dir probe failed for '$dir': $e");
      return false;
    }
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

      // Read bytes rather than readAsString(): the file is written by the
      // NSIS installer, whose encoding we do not fully control (ANSI in a
      // Unicode build, and UTF-16LE if anyone ever switches the write to
      // FileWriteUTF16LE). Strict UTF-8 decoding would either throw on a
      // non-ASCII Windows username or silently yield a NUL-riddled path —
      // both of which end as an unopenable database.
      final bytes = await cfg.readAsBytes();
      final raw = decodeConfigBytes(bytes).trim();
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

  /// v6 → v7 additive migration (also run on fresh installs).
  ///
  /// Three related gaps closed at once, all driven by pricing gold off the
  /// live rate instead of a hand-typed number:
  ///
  /// * `jewellery_items.wastageGrams` — polish/wastage per piece, in grams.
  /// * `sale_items.*` — the per-line breakdown a receipt has to print
  ///   (purity, rate applied, net/wastage/total weight, metal value). These
  ///   used to be recomputed at print time from the *current* rate, so an
  ///   old invoice re-printed at today's rate no longer matched what the
  ///   customer had paid. They are now frozen onto the row at sale time.
  /// * `old_gold_purchases.purity` / `.weightUnit` — karat-based valuation
  ///   and tola/masha/ratti entry.
  ///
  /// Idempotent: every ALTER swallows "duplicate column".
  static Future<void> applyGoldCalcColumns(Database db) async {
    Future<void> tryAdd(String table, String column, String def) async {
      try {
        await db.execute('ALTER TABLE $table ADD COLUMN $column $def');
      } catch (_) {/* column already exists */}
    }

    await tryAdd('jewellery_items', 'wastageGrams', 'REAL DEFAULT 0');

    await tryAdd('sale_items', 'purity', 'TEXT');
    await tryAdd('sale_items', 'ratePerGram', 'REAL DEFAULT 0');
    await tryAdd('sale_items', 'netWeight', 'REAL DEFAULT 0');
    await tryAdd('sale_items', 'wastageGrams', 'REAL DEFAULT 0');
    await tryAdd('sale_items', 'totalWeight', 'REAL DEFAULT 0');
    await tryAdd('sale_items', 'goldValue', 'REAL DEFAULT 0');

    await tryAdd('sales', 'goldRate24k', 'REAL DEFAULT 0');
    await tryAdd('sales', 'goldRateUsed', 'REAL DEFAULT 0');

    await tryAdd('old_gold_purchases', 'purity', 'TEXT');
    await tryAdd('old_gold_purchases', 'weightUnit', 'TEXT');

    // Historic sale lines predate the breakdown columns. Backfill the two
    // that can be recovered without guessing a rate, so old invoices still
    // render a sensible weight column instead of "0 g".
    try {
      await db.execute(
        'UPDATE sale_items SET netWeight = weight '
        'WHERE (netWeight IS NULL OR netWeight = 0) AND weight IS NOT NULL',
      );
      await db.execute(
        'UPDATE sale_items SET totalWeight = weight '
        'WHERE (totalWeight IS NULL OR totalWeight = 0) AND weight IS NOT NULL',
      );
    } catch (_) {}

    // Recover sale dates. Until now nothing set `sales.createdOn`, so every
    // historic sale carries NULL and is invisible to anything that groups by
    // date — today's dashboard figures, monthly totals and the customer
    // ledger all skip undated rows. The sale's own payments *are* dated, so
    // the earliest payment is a faithful stand-in; sales with no payment at
    // all stay NULL rather than being invented.
    try {
      await db.execute(
        'UPDATE sales SET createdOn = ('
        '  SELECT MIN(p.paymentDate) FROM payments p'
        '   WHERE p.saleId = sales.id AND p.paymentDate IS NOT NULL'
        ') '
        "WHERE (createdOn IS NULL OR createdOn = '') "
        'AND EXISTS ('
        '  SELECT 1 FROM payments p'
        '   WHERE p.saleId = sales.id AND p.paymentDate IS NOT NULL'
        ')',
      );
      // Undated payments and sale lines inherit their sale's date so a
      // ledger row and its receipt agree.
      await db.execute(
        'UPDATE payments SET paymentDate = ('
        '  SELECT s.createdOn FROM sales s WHERE s.id = payments.saleId'
        ') '
        "WHERE (paymentDate IS NULL OR paymentDate = '')",
      );
      await db.execute(
        'UPDATE sale_items SET createdOn = ('
        '  SELECT s.createdOn FROM sales s WHERE s.id = sale_items.saleId'
        ') '
        "WHERE (createdOn IS NULL OR createdOn = '')",
      );
    } catch (_) {}
  }

  /// v8 → v9: old-gold payout settlement (paid / partial / unpaid), same
  /// shape as sales.paymentStatus + remainingAmount.
  static Future<void> applyOldGoldPaymentColumns(Database db) async {
    Future<void> tryAdd(String column, String def) async {
      try {
        await db.execute(
          'ALTER TABLE old_gold_purchases ADD COLUMN $column $def',
        );
      } catch (_) {/* already exists */}
    }

    await tryAdd('amountPaid', 'REAL DEFAULT 0');
    await tryAdd('remainingAmount', 'REAL DEFAULT 0');
    await tryAdd('paymentStatus', "TEXT DEFAULT 'unpaid'");

    // Legacy rows only had totalPaid (= obligation). Leave amountPaid at 0
    // and set remaining = totalPaid so the ledger still shows a payable.
    try {
      await db.execute(
        "UPDATE old_gold_purchases SET "
        "remainingAmount = COALESCE(totalPaid, 0) - COALESCE(amountPaid, 0), "
        "paymentStatus = CASE "
        "  WHEN COALESCE(totalPaid, 0) <= 0 THEN 'paid' "
        "  WHEN COALESCE(amountPaid, 0) <= 0 THEN 'unpaid' "
        "  WHEN COALESCE(amountPaid, 0) >= COALESCE(totalPaid, 0) THEN 'paid' "
        "  ELSE 'partial' END "
        "WHERE paymentStatus IS NULL OR paymentStatus = '' "
        "OR remainingAmount IS NULL",
      );
    } catch (_) {}
  }

  /// Syncable tables that carry uuid / tombstone / updatedAt sync metadata.
  static const List<String> syncableTables = [
    'users', 'customers', 'suppliers', 'categories', 'jewellery_items',
    'jewellery_images', 'gold_rates', 'sales', 'sale_items', 'payments',
    'old_gold_purchases', 'exchanges', 'repairs', 'custom_orders', 'karigars',
    'karigar_work', 'expenses', 'installment_plans', 'installment_payments',
    'inventory_logs', 'settings', 'permissions', 'customer_ledger_entries',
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
salePrice REAL, wastageGrams REAL DEFAULT 0,
barcode TEXT, tagNumber TEXT, quantity INTEGER,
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
CREATE TABLE customer_ledger_entries(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, customerId INTEGER,
entryDate TEXT, description TEXT,
debit REAL DEFAULT 0, credit REAL DEFAULT 0,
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

  static Future<void> _createCustomerLedgerEntriesTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS customer_ledger_entries(
id INTEGER PRIMARY KEY AUTOINCREMENT,
serverId INTEGER, customerId INTEGER,
entryDate TEXT, description TEXT,
debit REAL DEFAULT 0, credit REAL DEFAULT 0,
createdOn TEXT, userId INTEGER, isSynced INTEGER DEFAULT 0
)''');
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
