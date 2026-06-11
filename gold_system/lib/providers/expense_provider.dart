import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_expense_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_expense_service.dart';
import '../models/expense_model.dart';

class ExpenseProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  ExpenseProvider(this.subscriptionProvider);

  final LocalExpenseService _localService = LocalExpenseService();
  final RemoteExpenseService _remoteService = RemoteExpenseService();

  bool _isLoading = false;
  String? _errorMessage;
  List<ExpenseModel> _expenses = [];
  List<ExpenseModel> _filteredExpenses = [];
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<ExpenseModel> get expenses => _expenses;
  List<ExpenseModel> get filteredExpenses => _filteredExpenses;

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
  Future<void> loadExpenses() async {
    _isLoading = true;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        _expenses = await _localService.getExpenses();
      } else {
        final result = await _remoteService.getExpenses();
        _expenses = result.map((e) => ExpenseModel.fromJson(e)).toList();
      }
      _filteredExpenses = _expenses;
    } catch (e) {
      _errorMessage = "Failed to load expenses: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// ADD
  Future<bool> addExpense(ExpenseModel expense) async {
    try {
      final userId = await _getUserId();
      final expenseWithUserId = expense.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        final insertedId = await _localService.addExpense(expenseWithUserId);

        if (await _canSync()) {
          final response = await _remoteService.createExpense(expenseWithUserId.toJson());
          final serverExpense = response['expense'];

          if (serverExpense != null) {
            await _localService.updateServerId(insertedId, serverExpense['id']);
            await _localService.updateSyncStatus(insertedId, 1);
          }
        }
      } else {
        await _remoteService.createExpense(expenseWithUserId.toJson());
      }

      await loadExpenses();
      return true;
    } catch (e) {
      debugPrint('$e');
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// UPDATE
  Future<bool> updateExpense(ExpenseModel expense) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final existing = await _localService.getExpenseById(expense.id!);
        final updated = expense.copyWith(createdOn: existing?.createdOn, userId: userId);
        await _localService.updateExpense(updated);

        if (await _canSync()) {
          final fresh = await _localService.getExpenseById(expense.id!);
          if (fresh?.serverId != null) {
            await _remoteService.updateExpense(
              fresh!.serverId!,
              fresh.toJson(),
            );
            await _localService.updateSyncStatus(expense.id!, 1);
          }
        }
      } else {
        await _remoteService.updateExpense((expense.serverId ?? expense.id)!, expense.toJson());
      }

      await loadExpenses();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// DELETE
  Future<bool> deleteExpense(int id) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final expense = await _localService.getExpenseById(id);
        if (await _canSync() && expense?.serverId != null) {
          await _remoteService.deleteExpense(expense!.serverId!);
        }
        await _localService.deleteExpense(id);
      } else {
        await _remoteService.deleteExpense(id);
      }

      await loadExpenses();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// SEARCH
  void setSearchQuery(String query) {
    _searchQuery = query;

    if (query.isEmpty) {
      _filteredExpenses = _expenses;
    } else {
      _filteredExpenses = _expenses.where((expense) {
        return (expense.title ?? "").toLowerCase().contains(
          query.toLowerCase(),
        );
      }).toList();
    }

    notifyListeners();
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedExpenses() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final userId = await _getUserId();
    final unsynced = await _localService.getUnsyncedExpenses();

    for (final localExpense in unsynced) {
      final expense = await _localService.getExpenseById(localExpense.id!);
      if (expense == null) continue;

      try {
        if (expense.serverId == null) {
          final response = await _remoteService.createExpense(expense.toJson());
          final serverExpense = response['expense'];

          if (serverExpense != null) {
            await _localService.updateServerId(
              expense.id!,
              serverExpense['id'],
            );
          }
        } else {
          await _remoteService.updateExpense(
            (expense.serverId ?? expense.id)!,
            expense.toJson(),
          );
        }

        await _localService.updateSyncStatus(expense.id!, 1);
      } catch (e) {
        debugPrint("❌ Expense sync failed: $e");
      }
    }

    await loadExpenses();
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }

  ExpenseModel? findById(int? id) {
    try {
      return expenses.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  /// TOTAL
  double get totalExpenses {
    double total = 0;
    for (var e in _expenses) {
      total += e.amount ?? 0;
    }
    return total;
  }
}