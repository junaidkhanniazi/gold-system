import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:assan_jewel/core/auth_headers.dart';
import 'package:assan_jewel/models/branch_model.dart';
import 'package:assan_jewel/services/server_side_services/remote_branch_service.dart';

/// Active branch selection for the session.
/// Owner may switch; staff is locked to home branch (server-enforced).
class BranchProvider extends ChangeNotifier {
  final _remote = RemoteBranchService();

  List<Branch> _branches = [];
  List<BranchPurchase> _purchases = [];
  Branch? _active;
  BranchLimits _limits = const BranchLimits();
  bool _loading = false;
  String? _error;

  List<Branch> get branches => List.unmodifiable(_branches);
  Branch? get activeBranch => _active;
  int? get activeBranchId => _active?.serverId ?? _active?.id;
  BranchLimits get limits => _limits;
  List<BranchPurchase> get purchases => List.unmodifiable(_purchases);
  bool get loading => _loading;
  String? get error => _error;
  bool get showSwitcher => _branches.length > 1;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final body = await _remote.list();
      final raw = (body['data'] as List? ?? [])
          .map((e) => Branch.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      _branches = raw;
      _limits = BranchLimits.fromJson(
        body['limits'] is Map
            ? Map<String, dynamic>.from(body['limits'] as Map)
            : null,
      );

      final preferred = await AuthHeaders.getActiveBranchId();
      final activeId = body['activeBranchId'];

      Branch? pickById(dynamic id) {
        if (id == null) return null;
        final n = id is int ? id : int.tryParse('$id');
        if (n == null) return null;
        for (final b in _branches) {
          if (b.serverId == n || b.id == n) return b;
        }
        return null;
      }

      Branch? next = pickById(preferred) ?? pickById(activeId);
      if (next == null) {
        for (final b in _branches) {
          if (b.isDefault) {
            next = b;
            break;
          }
        }
      }
      next ??= _branches.isNotEmpty ? _branches.first : null;
      _active = next;
      if (_active?.serverId != null || _active?.id != null) {
        await AuthHeaders.setActiveBranchId(_active!.serverId ?? _active!.id);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> switchTo(Branch branch) async {
    _active = branch;
    await AuthHeaders.setActiveBranchId(branch.serverId ?? branch.id);
    notifyListeners();
  }

  Future<bool> createBranch({
    required String name,
    String? phone,
    String? address,
  }) async {
    try {
      _error = null;
      final created = await _remote.create(
        Branch(name: name, phone: phone, address: address),
      );
      await load();
      await switchTo(created);
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateBranch(Branch branch) async {
    final id = branch.serverId ?? branch.id;
    if (id == null) {
      _error = 'Invalid branch';
      notifyListeners();
      return false;
    }
    try {
      _error = null;
      await _remote.update(id, branch);
      await load();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> setDefaultBranch(Branch branch) async {
    final id = branch.serverId ?? branch.id;
    if (id == null) return false;
    try {
      _error = null;
      await _remote.setDefault(id);
      await load();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteBranch(Branch branch) async {
    final id = branch.serverId ?? branch.id;
    if (id == null) return false;
    try {
      _error = null;
      await _remote.delete(id);
      await load();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Branch slots already requested, newest first.
  Future<void> loadPurchases() async {
    try {
      _error = null;
      final body = await _remote.listPurchases();
      _purchases = (body['data'] as List? ?? [])
          .map((e) => BranchPurchase.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (body['limits'] is Map) {
        _limits = BranchLimits.fromJson(
          Map<String, dynamic>.from(body['limits'] as Map),
        );
      }
    } catch (e) {
      _error = e.toString();
    }
    notifyListeners();
  }

  /// Pay the one-time setup fee for one more branch. The slot unlocks only once
  /// the admin confirms the payment, so this does not create a branch itself.
  Future<bool> purchaseBranchSlot({
    required File paymentProof,
    String? branchName,
  }) async {
    try {
      _error = null;
      await _remote.requestPurchase(
        paymentProof: paymentProof,
        branchName: branchName,
      );
      await loadPurchases();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }
}
