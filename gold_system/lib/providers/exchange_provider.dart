import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/customer_model.dart';
import 'package:assan_jewel/models/exchange_model.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_exchange_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_exchange_service.dart';

class ExchangeProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  ExchangeProvider(this.subscriptionProvider);

  final LocalExchangeService _localService = LocalExchangeService();
  final RemoteExchangeService _remoteService = RemoteExchangeService();

  bool _isLoading = false;
  String? _errorMessage;
  List<ExchangeModel> _exchanges = [];
  List<ExchangeModel> _filteredExchanges = [];
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<ExchangeModel> get exchanges => _exchanges;
  List<ExchangeModel> get filteredExchanges => _filteredExchanges;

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
  Future<void> loadExchanges() async {
    _isLoading = true;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        _exchanges = await _localService.getExchanges();
      } else {
        final result = await _remoteService.getExchanges();
        _exchanges = result.map((e) => ExchangeModel.fromJson(e)).toList();
      }
      _filteredExchanges = _exchanges;
    } catch (e) {
      _errorMessage = "Failed to load exchanges: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// CREATE
  Future<bool> createExchange(ExchangeModel exchange) async {
    try {
      final userId = await _getUserId();
      final exchangeWithUserId = exchange.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        final localId = await _localService.createExchange(exchangeWithUserId);

        if (await _canSync()) {
          try {
            final response = await _remoteService.createExchange(
              exchangeWithUserId.toJson(),
            );
            final serverExchange = response['exchange'];

            if (serverExchange != null) {
              await _localService.updateServerId(localId, serverExchange['id']);
              await _localService.updateSyncStatus(localId, 1);
            }
          } catch (e) {
            debugPrint("Exchange sync failed: $e");
          }
        }
      } else {
        await _remoteService.createExchange(exchangeWithUserId.toJson());
      }

      await loadExchanges();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// UPDATE
  Future<bool> updateExchange(ExchangeModel exchange) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final updatedExchange = exchange.copyWith(userId: userId);
        await _localService.updateExchange(updatedExchange);

        if (await _canSync()) {
          final freshExchange = await _localService.getExchangeById(
            exchange.id!,
       
          );
          if (freshExchange?.serverId != null) {
            await _remoteService.updateExchange(
              freshExchange!.serverId!,
              freshExchange.toJson(),
            );
            await _localService.updateSyncStatus(exchange.id!, 1);
          }
        }
      } else {
        await _remoteService.updateExchange(
          (exchange.serverId ?? exchange.id)!,
          exchange.toJson(),
        );
      }

      await loadExchanges();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// DELETE
  Future<bool> deleteExchange(int id) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final exchange = await _localService.getExchangeById(id);
        if (await _canSync() && exchange?.serverId != null) {
          await _remoteService.deleteExchange(exchange!.serverId!);
        }
        await _localService.deleteExchange(id);
      } else {
        await _remoteService.deleteExchange(id);
      }

      await loadExchanges();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// SEARCH
  void setSearchQuery(String query, List<CustomerModel> customers) {
    _searchQuery = query.toLowerCase();

    if (_searchQuery.isEmpty) {
      _filteredExchanges = _exchanges;
    } else {
      _filteredExchanges = _exchanges.where((exchange) {
        String customerName = "";
        try {
          final customer = customers.firstWhere(
            (c) => c.id == exchange.customerId,
          );
          customerName = customer.name.toLowerCase();
        } catch (_) {}

        final customerMatch = customerName.contains(_searchQuery);
        final balanceMatch = (exchange.balanceAmount ?? 0).toString().contains(
          _searchQuery,
        );

        return customerMatch || balanceMatch;
      }).toList();
    }

    notifyListeners();
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedExchanges() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final userId = await _getUserId();
    final unsynced = await _localService.getUnsyncedExchanges();

    for (final exchange in unsynced) {
      try {
        if (exchange.serverId == null) {
          final response = await _remoteService.createExchange(
            exchange.toJson(),
          );
          final serverExchange = response['exchange'];

          if (serverExchange != null) {
            await _localService.updateServerId(
              exchange.id!,
              serverExchange['id'],
            );
          }
        }
        await _localService.updateSyncStatus(exchange.id!, 1);
      } catch (e) {
        debugPrint("Exchange sync failed: $e");
      }
    }

    await loadExchanges();
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }
}