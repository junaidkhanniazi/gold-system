import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:assan_jewel/core/gold_calc.dart';
import 'package:assan_jewel/core/network_helper.dart';
import 'package:assan_jewel/core/platform_helper.dart';
import 'package:assan_jewel/providers/subscription_provider.dart';
import 'package:assan_jewel/services/local_gold_rate_service.dart';
import 'package:assan_jewel/services/server_side_services/remote_gold_rate_service.dart';
import '../models/gold_rate_model.dart';

class GoldRateProvider extends ChangeNotifier {
  late final SubscriptionProvider subscriptionProvider;
  GoldRateProvider(this.subscriptionProvider);

  final LocalGoldRateService _localService = LocalGoldRateService();
  final RemoteGoldRateService _remoteService = RemoteGoldRateService();

  bool _isLoading = false;
  String? _errorMessage;
  List<GoldRateModel> _rates = [];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<GoldRateModel> get rates => _rates;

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
  Future<void> loadRates() async {
    _isLoading = true;
    notifyListeners();

    try {
      if (PlatformHelper.isDesktop) {
        await init();
        _rates = await _localService.getRates();
      } else {
        final result = await _remoteService.getRates();
        _rates = result.map((e) => GoldRateModel.fromJson(e)).toList();
      }

      // Newest first. Rows pulled from the server can arrive with ids that
      // do not follow chronological order, and every "today's rate" lookup
      // below depends on this ordering.
      _rates.sort((a, b) {
        final da = _parseDate(a.createdOn);
        final db = _parseDate(b.createdOn);
        if (da == null && db == null) return (b.id ?? 0).compareTo(a.id ?? 0);
        if (da == null) return 1;
        if (db == null) return -1;
        final byDate = db.compareTo(da);
        return byDate != 0 ? byDate : (b.id ?? 0).compareTo(a.id ?? 0);
      });
    } catch (e) {
      _errorMessage = "Failed to load rates: $e";
    }

    _isLoading = false;
    notifyListeners();
  }

  /// ADD
  Future<bool> addRate(GoldRateModel rate) async {
    try {
      final userId = await _getUserId();
      final rateWithUserId = rate.copyWith(userId: userId);

      if (PlatformHelper.isDesktop) {
        final insertedId = await _localService.createRate(rateWithUserId);

        if (await _canSync()) {
          final response = await _remoteService.createRate(
            rateWithUserId.toJson(),
          );
          final serverRate = response['rate'];

          if (serverRate != null) {
            await _localService.updateServerId(insertedId, serverRate['id']);
            await _localService.updateSyncStatus(insertedId, 1);
          }
        }
      } else {
        await _remoteService.createRate(rateWithUserId.toJson());
      }

      await loadRates();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// UPDATE
  Future<bool> updateRate(GoldRateModel rate) async {
    try {
      final userId = await _getUserId();

      if (PlatformHelper.isDesktop) {
        final updatedRate = rate.copyWith(userId: userId);
        await _localService.updateRate(updatedRate);

        if (await _canSync()) {
          if (rate.serverId != null) {
            await _remoteService.updateRate(
              (rate.serverId ?? rate.id)!,
              updatedRate.toJson(),
            );
            await _localService.updateSyncStatus(rate.id!, 1);
          }
        }
      } else {
        debugPrint("object3 ");
        // await _remoteService.updateRate((rate.serverId ?? rate.id)!, rate.toJson());
        await _remoteService.updateRate(rate.id!, rate.toJson());
      }

      await loadRates();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// SYNC UNSYNCED (Desktop Only)
  Future<void> syncUnsyncedRates() async {
    if (!PlatformHelper.isDesktop) return;
    if (!await _canSync()) return;

    debugPrint("🔄 Syncing unsynced gold rates...");

    final unsynced = await _localService.getUnsyncedRates();

    for (final localRate in unsynced) {
      final rate = await _localService.getRateById(localRate.id!);
      if (rate == null) continue;

      debugPrint("🔄 Syncing rate: ${rate.id}");

      try {
        if (rate.serverId == null) {
          final response = await _remoteService.createRate(rate.toJson());
          final serverRate = response['rate'];

          if (serverRate != null) {
            await _localService.updateServerId(rate.id!, serverRate['id']);
          }
        } else {
          await _remoteService.updateRate((rate.serverId ?? rate.id)!, rate.toJson());
        }

        await _localService.updateSyncStatus(rate.id!, 1);
      } catch (e) {
        debugPrint("❌ Gold Rate sync failed: $e");
      }
    }

    await loadRates();
  }

  // ══════════════════════════════════════════════════════════════════
  //  RATE RESOLUTION
  //  Every screen that prices gold reads through these instead of poking
  //  at `rates.first` / `rates.last` (which disagreed: the POS used the
  //  newest row, the dashboard the oldest).
  // ══════════════════════════════════════════════════════════════════

  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return DateTime.parse(raw);
    } catch (_) {
      return null;
    }
  }

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Most recently recorded rate, whatever day it belongs to.
  GoldRateModel? get latestRate => _rates.isEmpty ? null : _rates.first;

  /// Rate recorded on [day] (local calendar day), or `null` if none.
  GoldRateModel? rateOn(DateTime day) {
    final target = _dayOf(day.toLocal());
    for (final r in _rates) {
      final d = _parseDate(r.createdOn);
      if (d != null && _dayOf(d.toLocal()) == target) return r;
    }
    return null;
  }

  /// Most recent rate recorded strictly before [day].
  GoldRateModel? rateBefore(DateTime day) {
    final target = _dayOf(day.toLocal());
    for (final r in _rates) {
      final d = _parseDate(r.createdOn);
      if (d != null && _dayOf(d.toLocal()).isBefore(target)) return r;
    }
    return null;
  }

  /// Rate recorded today, or `null` when today's rate has not been entered.
  GoldRateModel? get todayRate => rateOn(DateTime.now());

  /// The last rate recorded *before* today — what the dashboard shows as
  /// "yesterday". It is the previous business day's rate rather than
  /// strictly `today − 1`, so a shop that was closed still gets a
  /// meaningful comparison.
  GoldRateModel? get yesterdayRate => rateBefore(DateTime.now());

  /// The date [yesterdayRate] was recorded on, for the dashboard label.
  DateTime? get yesterdayRateDate {
    final d = _parseDate(yesterdayRate?.createdOn);
    return d == null ? null : _dayOf(d.toLocal());
  }

  /// True once today's rate has been entered.
  bool get hasTodayRate => todayRate != null;

  /// The rate the app should price with: today's if entered, else the most
  /// recent one so the POS never falls back to zero.
  GoldRateModel? get effectiveRate => todayRate ?? latestRate;

  /// Per-gram rate for [purity] from [effectiveRate]. 18K and any other
  /// karat are derived from 24K — see [GoldCalc.rateForPurity].
  double rateFor(String? purity) =>
      GoldCalc.rateForPurity(effectiveRate, purity);

  /// Change in the 24K rate against [yesterdayRate]. `null` when either
  /// side is missing, so the UI can hide the delta rather than show "0".
  double? get change24k {
    final today = effectiveRate?.rate24k ?? 0;
    final prev = yesterdayRate?.rate24k ?? 0;
    if (today <= 0 || prev <= 0) return null;
    return today - prev;
  }

  /// Writes today's rate: updates today's row if one exists, otherwise
  /// inserts a new one. 22K/21K are derived from 24K when the caller does
  /// not supply them, which is what the dashboard's quick-update does.
  Future<bool> saveTodayRate({
    required double rate24k,
    double? rate22k,
    double? rate21k,
    double? silverRate,
  }) async {
    final derived = GoldCalc.derivedFrom24k(rate24k);
    final existing = todayRate;

    final model = GoldRateModel(
      id: existing?.id,
      serverId: existing?.serverId,
      rate24k: rate24k,
      rate22k: rate22k ?? derived.rate22k,
      rate21k: rate21k ?? derived.rate21k,
      silverRate: silverRate ?? existing?.silverRate ?? latestRate?.silverRate ?? 0,
      createdOn: existing?.createdOn ?? DateTime.now().toIso8601String(),
    );

    return existing == null ? addRate(model) : updateRate(model);
  }

  /// CAN SYNC
  Future<bool> _canSync() async {
    final isOnline = await NetworkHelper.isConnected();
    final hasBackup =
        subscriptionProvider.currentSubscription?.hasOnlineBackup ?? false;
    return isOnline && hasBackup;
  }
}
