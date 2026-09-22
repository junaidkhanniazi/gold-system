import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/customer_ledger_entry_model.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_customer_ledger_entry_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_customer_ledger_entry_service.dart';

class CustomerLedgerEntryProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  CustomerLedgerEntryProvider(this.subscriptionProvider);

  final LocalCustomerLedgerEntryService _localService =
      LocalCustomerLedgerEntryService();
  final RemoteCustomerLedgerEntryService _remoteService =
      RemoteCustomerLedgerEntryService();

  bool _isLoading = false;
  String? _errorMessage;
  List<CustomerLedgerEntryModel> _entries = [];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<CustomerLedgerEntryModel> get entries => _entries;

  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('user_id') ?? 0;
  }

  Future<void> init() async {
    if (PlatformHelper.isDesktop) {
      await _localService.init();
    }
  }

  Future<void> loadEntries({int? customerId}) async {
    _isLoading = true;
    notifyListeners();

    try {
      if (PlatformHelper.isDesktop) {
        _entries = await _localService.getEntries(customerId: customerId);
      } else {
        final result =
            await _remoteService.getEntries(customerId: customerId);
        _entries =
            result.map((e) => CustomerLedgerEntryModel.fromJson(e)).toList();
      }
    } catch (e) {
      _errorMessage = 'Failed to load ledger entries: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> addEntry(CustomerLedgerEntryModel entry) async {
    try {
      final userId = await _getUserId();
      final withUser = entry.copyWith(
        userId: userId,
        createdOn: entry.createdOn ?? DateTime.now().toIso8601String(),
      );

      if (PlatformHelper.isDesktop) {
        final insertedId = await _localService.addEntry(withUser);

        if (await _canSync()) {
          final response =
              await _remoteService.createEntry(withUser.toJson());
          final serverEntry = response['entry'];
          if (serverEntry != null) {
            await _localService.updateServerId(insertedId, serverEntry['id']);
            await _localService.updateSyncStatus(insertedId, 1);
          }
        }
      } else {
        await _remoteService.createEntry(withUser.toJson());
      }

      await loadEntries(customerId: entry.customerId);
      return true;
    } catch (e) {
      debugPrint('$e');
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteEntry(int id, {int? customerId}) async {
    try {
      if (PlatformHelper.isDesktop) {
        final existing = await _localService.getById(id);
        if (await _canSync() && existing?.serverId != null) {
          await _remoteService.deleteEntry(existing!.serverId!);
        }
        await _localService.deleteEntry(id);
      } else {
        await _remoteService.deleteEntry(id);
      }

      await loadEntries(customerId: customerId);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> syncUnsynced() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final unsynced = await _localService.getUnsynced();
    for (final local in unsynced) {
      final entry = await _localService.getById(local.id!);
      if (entry == null) continue;
      try {
        if (entry.serverId == null) {
          final response = await _remoteService.createEntry(entry.toJson());
          final serverEntry = response['entry'];
          if (serverEntry != null) {
            await _localService.updateServerId(entry.id!, serverEntry['id']);
          }
        }
        await _localService.updateSyncStatus(entry.id!, 1);
      } catch (e) {
        debugPrint('❌ Ledger entry sync failed: $e');
      }
    }
  }

  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }
}
