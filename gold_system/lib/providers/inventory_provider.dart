import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/models/inventory_log_model.dart';
import 'package:assan_jewel/models/jewellery_image_model.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_inventory_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_inventory_service.dart';
import '../models/jewellery_item_model.dart';

class InventoryProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  InventoryProvider(this.subscriptionProvider);

  final LocalInventoryService _localService = LocalInventoryService();
  final RemoteInventoryService _remoteService = RemoteInventoryService();

  bool _isLoading = false;
  String? _errorMessage;
  List<JewelleryItemModel> _items = [];
  List<JewelleryItemModel> _filteredItems = [];
  Map<int, List<JewelleryImageModel>> _itemImages = {};
  String _searchQuery = "";
  List<InventoryLogModel> _logs = [];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<JewelleryItemModel> get items => _items;
  List<JewelleryItemModel> get filteredItems => _filteredItems;
  Map<int, List<JewelleryImageModel>> get itemImages => _itemImages;
  String get searchQuery => _searchQuery;
  List<InventoryLogModel> get logs => _logs;

  /// Net metal grams currently on the shelves (qty × netWeight).
  /// Jewellery inventory only — old-gold purchases and exchanges excluded.
  double get totalNetWeightOnHand => _items.fold<double>(
        0,
        (sum, i) => sum + i.netWeight * i.quantity,
      );

  /// Cost basis of on-hand stock (qty × purchasePrice).
  double get totalPurchaseValueOnHand => _items.fold<double>(
        0,
        (sum, i) => sum + i.purchasePrice * i.quantity,
      );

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

  /// LOAD LOGS (Desktop Only)
  Future<void> loadLogs() async {
    _isLoading = true;
    notifyListeners();

    try {
      if (PlatformHelper.isDesktop) {
        _logs = await _localService.getLogs();
      } else {
        final result = await _remoteService.getLogs();
        _logs = result.map((e) => InventoryLogModel.fromJson(e)).toList();
      }
    } catch (e) {
      debugPrint("Load logs error: $e");
    }

    _isLoading = false;
    notifyListeners();
  }

  /// LOAD ITEMS
  Future<void> loadItems() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        await init();
        _items = await _localService.getItems();
      } else {
        debugPrint("object324");
        final result = await _remoteService.getItems();

        debugPrint('${result.length}');
        _items = result.map((e) => JewelleryItemModel.fromJson(e)).toList();

        debugPrint('${_items.length}');
      }
      _filteredItems = _items;
    } catch (e) {
      _errorMessage = "Failed to load items: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// LOAD ITEM IMAGES
  Future<void> loadItemImages(int itemId) async {
    try {
      if (PlatformHelper.isDesktop) {
        final images = await _localService.getItemImages(itemId);
        _itemImages[itemId] = images;
      } else {
        final images = await _remoteService.getItemImages(itemId);
        _itemImages[itemId] = images
            .map((e) => JewelleryImageModel.fromJson(e))
            .toList();
      }
      notifyListeners();
    } catch (e) {
      debugPrint("Load images error: $e");
    }
  }

  /// ADD ITEM
  Future<bool> addItem(JewelleryItemModel item) async {
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();
      final itemWithUserId = item.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        final insertedId = await _localService.createItem(itemWithUserId);

        await _localService.createLog(
          InventoryLogModel(
            itemId: insertedId,
            action: "create",
            quantity: item.quantity,
            weight: item.netWeight,
            userId: userId,
            createdOn: DateTime.now().toIso8601String(),
            isSynced: 0,
          ),
        );

        if (await _canSync()) {
          try {
            final response = await _remoteService.createItem(itemWithUserId.toJson());
            final serverItem = response["item"];

            if (serverItem != null) {
              await _localService.updateServerId(insertedId, serverItem["id"]);
              await _localService.updateSyncStatus(insertedId, 1);
            }
          } catch (e) {
            debugPrint("Item sync failed: $e");
          }
        }
      } else {
        await _remoteService.createItem(itemWithUserId.toJson());
      }

      await loadItems();
      return true;
    } catch (e) {
      _errorMessage = "Failed to add item: $e";
      notifyListeners();
      return false;
    }
  }

  /// ADD IMAGE
  Future<void> addImage(int itemId, File imageFile, String localPath) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final image = JewelleryImageModel(
          itemId: itemId,
          imagePath: localPath,
          userId: userId,
          createdOn: DateTime.now().toIso8601String(),
          isSynced: 0,
        );

        final imageId = await _localService.addImage(image);

        if (await _canSync()) {
          try {
            final response = await _remoteService.uploadItemImage(
              itemId,
              imageFile,
            );
            if (response["success"] == true) {
              await _localService.updateImageSyncStatus(imageId, 1);
            }
          } catch (e) {
            debugPrint("Image upload failed: $e");
          }
        }
      } else {
        await _remoteService.uploadItemImage(itemId, imageFile);
      }

      await loadItemImages(itemId);
    } catch (e) {
      debugPrint("Add image error: $e");
    }
  }

  /// DELETE IMAGE
  Future<void> deleteImage(int imageId) async {
    try {
      // Locate the cached image so we know (a) which item to refresh in the UI
      // and (b) its SERVER id — desktop rows are keyed by a local id, but the
      // remote endpoint deletes by the server's image id. Sending the local id
      // there could 404 or, worse, delete a different tenant row.
      int? ownerItemId;
      JewelleryImageModel? target;
      _itemImages.forEach((itemId, list) {
        for (final img in list) {
          if (img.id == imageId) {
            ownerItemId = itemId;
            target = img;
          }
        }
      });

      if (PlatformHelper.isDesktop) {
        final serverId = target?.serverId;
        if (serverId != null && await _canSync()) {
          await _remoteService.deleteItemImage(serverId);
        }
        await _localService.deleteImage(imageId);
      } else {
        // Mobile: the cached id IS the server id.
        await _remoteService.deleteItemImage(imageId);
      }

      // Drop it from the in-memory cache so the photo disappears immediately
      // without waiting for a reload.
      if (ownerItemId != null) {
        _itemImages[ownerItemId!] = (_itemImages[ownerItemId!] ?? [])
            .where((e) => e.id != imageId)
            .toList();
      }

      notifyListeners();
    } catch (e) {
      debugPrint("Delete image error: $e");
    }
  }

  /// UPDATE ITEM
  Future<bool> updateItem(JewelleryItemModel item) async {
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final existingItem = await _localService.getItemById(item.id!,);
        final updatedItem = item.copyWith(createdOn: existingItem?.createdOn, userId: userId);
        await _localService.updateItem(updatedItem);

        await _localService.createLog(
          InventoryLogModel(
            itemId: item.id!,
            action: "update",
            quantity: item.quantity,
            weight: item.netWeight,
            userId: userId,
            createdOn: DateTime.now().toIso8601String(),
            isSynced: 0,
          ),
        );

        if (await _canSync()) {
          final freshItem = await _localService.getItemById(item.id!);
          if (freshItem?.serverId != null) {
            await _remoteService.updateItem(
              freshItem!.serverId!,
              freshItem.toJson(),
            );
            await _localService.updateSyncStatus(item.id!, 1);
          }
        }
      } else {
        await _remoteService.updateItem((item.serverId ?? item.id)!, item.toJson());
      }

      await loadItems();
      return true;
    } catch (e) {
      _errorMessage = "Failed to update item: $e";
      notifyListeners();
      return false;
    }
  }

  /// DELETE ITEM
  Future<bool> deleteItem(int id) async {
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final item = await _localService.getItemById(id,);

        if (await _canSync() && item?.serverId != null) {
          try {
            await _remoteService.deleteItem(item!.serverId!);
          } catch (e) {
            debugPrint("Remote delete failed: $e");
          }
        }

        await _localService.deleteItem(id);

        await _localService.createLog(
          InventoryLogModel(
            itemId: id,
            action: "delete",
            quantity: 0,
            weight: 0,
            userId: userId,
            createdOn: DateTime.now().toIso8601String(),
            isSynced: 0,
          ),
        );
      } else {
        await _remoteService.deleteItem(id);
      }

      await loadItems();
      return true;
    } catch (e) {
      _errorMessage = "Failed to delete item: $e";
      notifyListeners();
      return false;
    }
  }

  /// SEARCH
  void setSearchQuery(String query) {
    _searchQuery = query;

    if (query.isEmpty) {
      _filteredItems = _items;
    } else {
      _filteredItems = _items.where((item) {
        return (item.name ?? "").toLowerCase().contains(query.toLowerCase()) ||
            (item.barcode ?? "").toLowerCase().contains(query.toLowerCase()) ||
            (item.tagNumber ?? "").toLowerCase().contains(query.toLowerCase());
      }).toList();
    }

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

  /// SYNC ALL (Desktop Only)
  Future<void> syncAll() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    await syncUnsyncedItems();
    await syncUnsyncedImages();
    await syncUnsyncedLogs();
  }

  /// SYNC ITEMS (Desktop Only)
  Future<void> syncUnsyncedItems() async {
    if (!PlatformHelper.isDesktop) return;

    final userId = await _getUserId();
    final unsynced = await _localService.getUnsyncedItems();

    for (final localItem in unsynced) {
      final item = await _localService.getItemById(localItem.id!);
      if (item == null) continue;

      try {
        if (item.serverId == null) {
          final response = await _remoteService.createItem(item.toJson());
          final serverItem = response["item"];

          if (serverItem != null) {
            await _localService.updateServerId(item.id!, serverItem["id"]);
          }
        } else {
          await _remoteService.updateItem((item.serverId ?? item.id)!, item.toJson());
        }

        await _localService.updateSyncStatus(item.id!, 1);
      } catch (e) {
        debugPrint("Item sync failed: ${item.name}");
      }
    }
  }

  /// SYNC IMAGES (Desktop Only)
  Future<void> syncUnsyncedImages() async {
    if (!PlatformHelper.isDesktop) return;

    final userId = await _getUserId();
    final images = await _localService.getUnsyncedImages();

    for (final image in images) {
      try {
        final file = File(image.imagePath!);
        if (!file.existsSync()) continue;

        final response = await _remoteService.uploadItemImage(
          image.itemId!,
          file,
        );
        if (response["success"] == true) {
          await _localService.updateImageSyncStatus(image.id!, 1);
        }
      } catch (e) {
        debugPrint("Image sync failed: ${image.imagePath}");
      }
    }
  }

  /// SYNC LOGS (Desktop Only)
  Future<void> syncUnsyncedLogs() async {
    if (!PlatformHelper.isDesktop) return;

    final userId = await _getUserId();
    final logs = await _localService.getUnsyncedLogs();

    for (final log in logs) {
      try {
        final response = await _remoteService.createLog(log.toJson());
        if (response["success"] == true) {
          await _localService.updateLogSyncStatus(log.id!, 1);
        }
      } catch (e) {
        debugPrint("Log sync failed: ${log.id}");
      }
    }
  }

  /// CREATE SALE LOG (Desktop Only)
  Future<void> createSaleLog({
    required int itemId,
    required int quantity,
    required double weight,
    required int referenceId,
  }) async {
    if (!PlatformHelper.isDesktop) return;

    final userId = await _getUserId();

    await _localService.createLog(
      InventoryLogModel(
        itemId: itemId,
        action: "sale",
        quantity: quantity,
        weight: weight,
        referenceId: referenceId,
        userId: userId,
        createdOn: DateTime.now().toIso8601String(),
        isSynced: 0,
      ),
    );
  }
}