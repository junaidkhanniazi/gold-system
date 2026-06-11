// import 'package:sqflite/sqflite.dart';
// import 'package:assan_jewel/database/db_helper.dart';
// import 'package:assan_jewel/models/customer_model.dart';

// class LocalCustomerService {
//   static final LocalCustomerService _instance =
//       LocalCustomerService._internal();

//   factory LocalCustomerService() => _instance;

//   LocalCustomerService._internal();

//   late Database _db;

//   Future<void> init() async {
//     _db = await DatabaseService().database;
//   }

//   /// CREATE CUSTOMER
//   Future<int> createCustomer(CustomerModel customer) async {
//     return await _db.insert(
//       'customers',
//       customer.toJson(),
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );
//   }

//   /// GET ALL CUSTOMERS
//   Future<List<CustomerModel>> getCustomers(int userId) async {
//     final result = await _db.query(
//       'customers',
//       where: 'userId = ?',
//       whereArgs: [userId],
//       orderBy: 'id DESC',
//     );

//     return result.map((e) => CustomerModel.fromJson(e)).toList();
//   }

//   /// GET CUSTOMER BY ID
//   Future<CustomerModel?> getCustomerById(int id, int userId) async {
//     final result = await _db.query(
//       'customers',
//       where: 'id = ? AND userId = ?',
//       whereArgs: [id, userId],
//     );

//     if (result.isEmpty) return null;

//     return CustomerModel.fromJson(result.first);
//   }

//   /// UPDATE CUSTOMER
//   Future<int> updateCustomer(CustomerModel customer) async {
//     final map = customer.toJson();

//     map.remove('id');

//     return await _db.update(
//       'customers',
//       map,
//       where: 'id = ?',
//       whereArgs: [customer.id],
//     );
//   }

//   /// DELETE CUSTOMER
//   Future<int> deleteCustomer(int id) async {
//     return await _db.delete('customers', where: 'id = ?', whereArgs: [id]);
//   }

//   /// SEARCH CUSTOMER
//   Future<List<CustomerModel>> searchCustomers(String keyword, int userId) async {
//     final result = await _db.query(
//       'customers',
//       where: '(name LIKE ? OR phone LIKE ?) AND userId = ?',
//       whereArgs: ['%$keyword%', '%$keyword%', userId],
//     );

//     return result.map((e) => CustomerModel.fromJson(e)).toList();
//   }

//   /// UNSYNCED CUSTOMERS
//   Future<List<CustomerModel>> getUnsyncedCustomers(int userId) async {
//     final result = await _db.query(
//       'customers',
//       where: 'isSynced = ? AND userId = ?',
//       whereArgs: [0, userId],
//     );

//     return result.map((e) => CustomerModel.fromJson(e)).toList();
//   }

//   /// UPDATE SERVER ID
//   Future<void> updateServerId(int id, int serverId) async {
//     await _db.update(
//       'customers',
//       {'serverId': serverId},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }

//   /// UPDATE SYNC STATUS
//   Future<void> updateSyncStatus(int id, int status) async {
//     await _db.update(
//       'customers',
//       {'isSynced': status},
//       where: 'id = ?',
//       whereArgs: [id],
//     );
//   }
// }


import 'package:sqflite/sqflite.dart';
import 'package:assan_jewel/database/db_helper.dart';
import 'package:assan_jewel/sync/sync_repository.dart';
import 'package:assan_jewel/models/customer_model.dart';

class LocalCustomerService {
  static final LocalCustomerService _instance =
      LocalCustomerService._internal();

  factory LocalCustomerService() => _instance;

  LocalCustomerService._internal();

  late Database _db;

  Future<void> init() async {
    _db = await DatabaseService().database;
  }

  /// CREATE CUSTOMER
  Future<int> createCustomer(CustomerModel customer) async {
    final data = customer.toJson();

    // Remove userId if exists
    data.remove('userId');

    return await _db.insert(
      'customers',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// GET ALL CUSTOMERS (GLOBAL)
  Future<List<CustomerModel>> getCustomers() async {
    final result = await _db.query(
      'customers',
      orderBy: 'id DESC',
    );

    return result.map((e) => CustomerModel.fromJson(e)).toList();
  }

  /// GET CUSTOMER BY ID
  Future<CustomerModel?> getCustomerById(int id) async {
    final result = await _db.query(
      'customers',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (result.isEmpty) return null;

    return CustomerModel.fromJson(result.first);
  }

  /// UPDATE CUSTOMER
  Future<int> updateCustomer(CustomerModel customer) async {
    final map = customer.toJson();

    map.remove('id');
    map.remove('userId'); // ensure no user separation

    return await _db.update(
      'customers',
      map,
      where: 'id = ?',
      whereArgs: [customer.id],
    );
  }

  /// DELETE CUSTOMER
  Future<int> deleteCustomer(int id) async {
    await SyncRepository.recordTombstoneById('customers', id);
    return await _db.delete(
      'customers',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// SEARCH CUSTOMER (GLOBAL)
  Future<List<CustomerModel>> searchCustomers(String keyword) async {
    final result = await _db.query(
      'customers',
      where: '(name LIKE ? OR phone LIKE ?)',
      whereArgs: ['%$keyword%', '%$keyword%'],
    );

    return result.map((e) => CustomerModel.fromJson(e)).toList();
  }

  /// UNSYNCED CUSTOMERS (GLOBAL)
  Future<List<CustomerModel>> getUnsyncedCustomers() async {
    final result = await _db.query(
      'customers',
      where: 'isSynced = ? OR isSynced IS NULL',
      whereArgs: [0],
    );

    return result.map((e) => CustomerModel.fromJson(e)).toList();
  }

  /// UPDATE SERVER ID
  Future<void> updateServerId(int id, int serverId) async {
    await _db.update(
      'customers',
      {'serverId': serverId},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// UPDATE SYNC STATUS
  Future<void> updateSyncStatus(int id, int status) async {
    await _db.update(
      'customers',
      {'isSynced': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
