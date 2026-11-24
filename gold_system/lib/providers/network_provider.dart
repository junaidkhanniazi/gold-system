import 'dart:async';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:assan_jewel/sync/sync_service.dart';

class NetworkProvider extends ChangeNotifier {
  bool _isOnline = true;
  late StreamSubscription<List<ConnectivityResult>> _subscription;
  // Local changes go up within seconds of being saved (cheap pending check).
  final Timer _changeTimer = Timer.periodic(
    const Duration(seconds: 5),
    (_) => unawaited(SyncService.syncIfPending()),
  );
  // Backup full sync: pulls mobile changes down and retries anything stuck.
  // No-op on mobile.
  final Timer _syncTimer = Timer.periodic(
    const Duration(minutes: 2),
    (_) => unawaited(SyncService.syncAll().catchError((_) => null)),
  );

  bool get isOnline => _isOnline;

  NetworkProvider() {
    _init();
  }

  void _init() async {
    // Initial check
    final result = await Connectivity().checkConnectivity();
    _updateStatus(result);

    // Listen for changes
    _subscription = Connectivity().onConnectivityChanged.listen((results) {
      _updateStatus(results);
    });
  }

  void _updateStatus(List<ConnectivityResult> results) {
    final wasOnline = _isOnline;
    _isOnline = !results.contains(ConnectivityResult.none);
    notifyListeners();
    // Connectivity regained → kick an orchestrated sync (no-ops on mobile / no
    // backup / not signed in; coalesced by the engine's run lock).
    if (!wasOnline && _isOnline) {
      unawaited(SyncService.syncAll().catchError((_) => null));
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    _syncTimer.cancel();
    _changeTimer.cancel();
    super.dispose();
  }
}