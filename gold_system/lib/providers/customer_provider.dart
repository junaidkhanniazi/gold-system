import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/customer_local_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_customer_service.dart';
import '../models/customer_model.dart';

class CustomerProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  CustomerProvider(this.subscriptionProvider);

  final LocalCustomerService _localService = LocalCustomerService();
  final RemoteCustomerService _remoteService = RemoteCustomerService();

  bool _isLoading = false;
  String? _errorMessage;
  List<CustomerModel> _customers = [];
  List<CustomerModel> _filteredCustomers = [];
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<CustomerModel> get customers => _customers;
  List<CustomerModel> get filteredCustomers => _filteredCustomers;
  String get searchQuery => _searchQuery;

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  /// INIT
  Future<void> init() async {
    if (PlatformHelper.isDesktop) {
      await _localService.init();
    }
  }

  /// LOAD
  Future<void> loadCustomers() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        _customers = await _localService.getCustomers();
      } else {
        // final result = await _remoteService.getCustomers();
        // _customers = result.map((e) => CustomerModel.fromJson(e)).toList();

        final List response = await _remoteService.getCustomers();
        _customers = response
            .map((e) {
              try {
                return CustomerModel.fromJson(e);
              } catch (err) {
                return null;
              }
            })
            .whereType<CustomerModel>()
            .toList();
      }
      _filteredCustomers = _customers;
    } catch (e) {
      _errorMessage = "Failed to load customers: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// ADD
  /// The existing customer with this phone number, if any. Compares the last
  /// 10 digits so 0300…, +92 300… and 92300… count as the same number.
  CustomerModel? findByPhone(String phone) {
    String key(String p) {
      final d = p.replaceAll(RegExp(r'\D'), '');
      return d.length > 10 ? d.substring(d.length - 10) : d;
    }

    final k = key(phone);
    if (k.isEmpty) return null;
    for (final c in _customers) {
      if (key(c.phone) == k) return c;
    }
    return null;
  }

  Future<bool> addCustomer(CustomerModel customer) async {
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();
      final customerWithUserId = customer.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        final insertedId = await _localService.createCustomer(
          customerWithUserId,
        );

        if (await _canSync()) {
          try {
            final response = await _remoteService.createCustomer(
              customerWithUserId.toJson(),
            );
            final serverCustomer = response['customer'];

            if (serverCustomer != null) {
              await _localService.updateServerId(
                insertedId,
                serverCustomer['id'],
              );
              await _localService.updateSyncStatus(insertedId, 1);
            }
          } catch (e) {
            debugPrint("⚠️ Customer sync failed: $e");
          }
        }
      } else {
        await _remoteService.createCustomer(customerWithUserId.toJson());
      }

      await loadCustomers();
      return true;
    } catch (e) {
      _errorMessage = "Failed to add customer: $e";
      notifyListeners();
      return false;
    }
  }

  /// UPDATE
  Future<bool> updateCustomer(CustomerModel customer) async {
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final existingCustomer = await _localService.getCustomerById(
          customer.id!,
        );
        final updatedCustomer = customer.copyWith(
          createdOn: existingCustomer?.createdOn,
          userId: userId,
        );
        await _localService.updateCustomer(updatedCustomer);

        if (await _canSync()) {
          final freshCustomer = await _localService.getCustomerById(
            customer.id!,
          );
          if (freshCustomer?.serverId != null) {
            await _remoteService.updateCustomer(
              freshCustomer!.serverId!,
              freshCustomer.toJson(),
            );
            await _localService.updateSyncStatus(customer.id!, 1);
          }
        }
      } else {
        await _remoteService.updateCustomer(
          (customer.serverId ?? customer.id)!,
          customer.toJson(),
        );
      }

      await loadCustomers();
      return true;
    } catch (e) {
      _errorMessage = "Failed to update customer: $e";
      notifyListeners();
      return false;
    }
  }

  /// DELETE
  Future<bool> deleteCustomer(int id) async {
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final customer = await _localService.getCustomerById(id);
        if (await _canSync() && customer?.serverId != null) {
          try {
            await _remoteService.deleteCustomer(customer!.serverId!);
          } catch (e) {
            debugPrint("⚠️ Remote delete failed: $e");
          }
        }
        await _localService.deleteCustomer(id);
      } else {
        await _remoteService.deleteCustomer(id);
      }

      await loadCustomers();
      return true;
    } catch (e) {
      _errorMessage = "Failed to delete customer: $e";
      notifyListeners();
      return false;
    }
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedCustomers() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final userId = await _getUserId();
    final unsynced = await _localService.getUnsyncedCustomers();

    for (final localCustomer in unsynced) {
      final customer = await _localService.getCustomerById(localCustomer.id!);
      if (customer == null) continue;

      try {
        if (customer.serverId == null) {
          final response = await _remoteService.createCustomer(
            customer.toJson(),
          );
          final serverCustomer = response['customer'];

          if (serverCustomer != null) {
            await _localService.updateServerId(
              customer.id!,
              serverCustomer['id'],
            );
          }
        } else {
          await _remoteService.updateCustomer(
            (customer.serverId ?? customer.id)!,
            customer.toJson(),
          );
        }

        await _localService.updateSyncStatus(customer.id!, 1);
      } catch (e) {
        debugPrint("❌ Sync failed for ${customer.name}: $e");
      }
    }
  }

  /// CLEAR ERROR
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final token = await getToken();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && token != null && hasBackup;
  }

  void setSearchQuery(String query) {
    _searchQuery = query;

    if (query.isEmpty) {
      _filteredCustomers = _customers;
    } else {
      _filteredCustomers = _customers.where((customer) {
        return customer.name.toLowerCase().contains(query.toLowerCase()) ||
            customer.phone.contains(query);
      }).toList();
    }

    notifyListeners();
  }
}
