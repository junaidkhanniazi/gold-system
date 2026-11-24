import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_category_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_categroy_service.dart';
import '../models/category_model.dart';

class CategoryProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  CategoryProvider(this.subscriptionProvider);

  final LocalCategoryService _localService = LocalCategoryService();
  final RemoteCategoryService _remoteService = RemoteCategoryService();

  bool _isLoading = false;
  String? _errorMessage;
  List<CategoryModel> _categories = [];
  List<CategoryModel> _filteredCategories = [];
  String _searchQuery = "";

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<CategoryModel> get categories => _categories;
  List<CategoryModel> get filteredCategories => _filteredCategories;

  /// ================= GET USER ID =================
  Future<int> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("user_id") ?? 0;
  }

  /// ================= INIT =================
  Future<void> init() async {
    if (PlatformHelper.isDesktop) {
      await _localService.init();
    }
  }

  /// ================= LOAD =================
  Future<void> loadCategories() async {
    _isLoading = true;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        _categories = await _localService.getCategories();
      } else {
        final result = await _remoteService.getCategories();
        _categories = result.map((e) => CategoryModel.fromJson(e)).toList();
      }
      _filteredCategories = _categories;
    } catch (e) {
      _errorMessage = "Failed to load categories: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// ================= ADD =================
  Future<bool> addCategory(CategoryModel category) async {
    final name = category.name.trim().toLowerCase();
    if (_categories.any((c) => c.name.trim().toLowerCase() == name)) {
      _errorMessage = 'A category named "${category.name.trim()}" already exists.';
      notifyListeners();
      return false;
    }
    try {
      final userId = await _getUserId();
      final categoryWithUserId = category.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        final insertedId = await _localService.createCategory(categoryWithUserId);

        if (await _canSync()) {
          final response = await _remoteService.createCategory(
            categoryWithUserId.toJson(),
          );
          final serverCategory = response['category'];

          if (serverCategory != null) {
            final serverId = serverCategory['id'];
            await _localService.updateServerId(insertedId, serverId);
            await _localService.updateSyncStatus(insertedId, 1);
          }
        }
      } else {
        await _remoteService.createCategory(categoryWithUserId.toJson());
      }

      await loadCategories();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// ================= UPDATE =================
  Future<bool> updateCategory(CategoryModel category) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final existing = await _localService.getCategoryById(category.id!, );
        final updated = category.copyWith(createdOn: existing?.createdOn, userId: userId);
        await _localService.updateCategory(updated);

        if (await _canSync()) {
          final fresh = await _localService.getCategoryById(category.id!, );
          if (fresh?.serverId != null) {
            await _remoteService.updateCategory(
              fresh!.serverId!,
              fresh.toJson(),
            );
            await _localService.updateSyncStatus(category.id!, 1);
          }
        }
      } else {
        await _remoteService.updateCategory(
          (category.serverId ?? category.id)!,
          category.toJson(),
        );
      }

      await loadCategories();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// ================= DELETE =================
  Future<bool> deleteCategory(int id) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final category = await _localService.getCategoryById(id,);
        final inUse = await _localService.countItemsInCategory(id);
        if (inUse > 0) {
          _errorMessage =
              'This category is used by $inUse item(s). Move them to another category first.';
          notifyListeners();
          return false;
        }
        if (await _canSync() && category?.serverId != null) {
          await _remoteService.deleteCategory(category!.serverId!);
        }
        await _localService.deleteCategory(id);
      } else {
        final res = await _remoteService.deleteCategory(id);
        if (res['success'] != true) {
          _errorMessage = res['message']?.toString() ?? 'Delete failed.';
          notifyListeners();
          return false;
        }
      }

      await loadCategories();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// ================= SEARCH =================
  void setSearchQuery(String query) {
    _searchQuery = query;

    if (query.isEmpty) {
      _filteredCategories = _categories;
    } else {
      _filteredCategories = _categories.where((category) {
        return category.name.toLowerCase().contains(query.toLowerCase());
      }).toList();
    }

    notifyListeners();
  }

  /// ================= SYNC UNSYNCED (Desktop Only) =================
  Future<void> syncUnsyncedCategories() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final userId = await _getUserId();
    final unsynced = await _localService.getUnsyncedCategories();

    for (final localCategory in unsynced) {
      final category = await _localService.getCategoryById(localCategory.id!,);
      if (category == null) continue;

      try {
        if (category.serverId == null) {
          final response = await _remoteService.createCategory(
            category.toJson(),
          );
          final serverCategory = response['category'];

          if (serverCategory != null) {
            await _localService.updateServerId(
              category.id!,
              serverCategory['id'],
            );
          }
        } else {
          await _remoteService.updateCategory(
            (category.serverId ?? category.id)!,
            category.toJson(),
          );
        }

        await _localService.updateSyncStatus(category.id!, 1);
      } catch (e) {
        debugPrint("❌ Category sync failed: $e");
      }
    }

    await loadCategories();
  }

  /// ================= SYNC FROM SERVER (Desktop Only) =================
  Future<void> syncFromServer() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    final userId = await _getUserId();

    try {
      final serverCategories = await _remoteService.fetchCategoriesFromServer();

      for (final serverCat in serverCategories) {
        final existing = _categories.firstWhere(
          (c) => c.serverId == serverCat['id'],
          orElse: () =>
              CategoryModel(id: null, name: '', description: '', isSynced: 0),
        );

        if (existing.id == null) {
          await _localService.createCategory(
            CategoryModel.fromJson({
              ...serverCat,
              'serverId': serverCat['id'],
              'userId': userId,
              'isSynced': 1,
            }),
          );
        } else {
          await _localService.updateCategory(
            CategoryModel.fromJson({
              ...serverCat,
              'id': existing.id,
              'serverId': serverCat['id'],
              'userId': userId,
              'isSynced': 1,
            }),
          );
        }
      }

      await loadCategories();
    } catch (e) {
      debugPrint("❌ Pull sync failed: $e");
    }
  }

  /// ================= CAN SYNC =================
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }

  CategoryModel? findById(int? id) {
    try {
      return categories.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }
}