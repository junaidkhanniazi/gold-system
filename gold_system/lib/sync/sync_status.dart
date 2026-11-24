import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// An HTTP refusal from the sync endpoints, with the server's own reason.
class SyncHttpException implements Exception {
  final int code;
  final String? serverMessage;
  const SyncHttpException(this.code, this.serverMessage);

  @override
  String toString() =>
      serverMessage == null ? 'HTTP $code' : 'HTTP $code: $serverMessage';
}

/// Why something did not reach the server, in words a shopkeeper can act on.
enum SyncProblem {
  offline,
  signedOut,
  planExpired,
  notAllowed,
  firewall,
  rejected,
  waitingForParent,
  serverError,
}

extension SyncProblemText on SyncProblem {
  String get title => switch (this) {
        SyncProblem.offline => 'Could not reach the server',
        SyncProblem.signedOut => 'Sign-in has expired',
        SyncProblem.planExpired => 'Subscription has expired',
        SyncProblem.notAllowed => 'This user is not allowed to send it',
        SyncProblem.firewall => 'Blocked before reaching our server',
        SyncProblem.rejected => 'The server refused the details',
        SyncProblem.waitingForParent => 'Waiting for a linked record',
        SyncProblem.serverError => 'Server error',
      };

  String get advice => switch (this) {
        SyncProblem.offline =>
          'Check the internet. It will try again by itself every 2 minutes.',
        SyncProblem.signedOut => 'Sign out, sign in again, then press Sync now.',
        SyncProblem.planExpired =>
          'Renew the subscription, then press Sync now.',
        SyncProblem.notAllowed =>
          'Ask the shop owner to sign in on this computer and press Sync now.',
        SyncProblem.firewall =>
          'Something in front of our server refused this computer. Call support with the code.',
        SyncProblem.rejected =>
          'Open the record, check its details, save it again. If it repeats, call support with this list.',
        SyncProblem.waitingForParent =>
          'It goes up by itself once the record it belongs to has synced.',
        SyncProblem.serverError =>
          'Our server had a problem. It will try again by itself; call support if it repeats.',
      };
}

/// One thing the last sync could not do: a row the server refused, or a
/// whole step (a table, the download) that failed.
class SyncIssue {
  final String table;

  /// The row's uuid, or null when a whole step failed.
  final String? uuid;

  /// What the shopkeeper recognises: an item name, an invoice number.
  final String label;

  /// HTTP status, or null when no answer came back (network, timeout).
  final int? code;

  /// The server's own reason, or the error text when there was no answer.
  final String? message;

  /// Pass this row/step first failed on, and how many passes in a row since.
  final DateTime firstAt;
  final int attempts;

  SyncIssue({
    required this.table,
    required this.label,
    this.uuid,
    this.code,
    this.message,
    DateTime? firstAt,
    this.attempts = 1,
  }) : firstAt = firstAt ?? DateTime.now();

  /// A row held back because its parent has not reached the server yet.
  factory SyncIssue.waiting(
          String table, String? uuid, String label, String parent) =>
      SyncIssue(
          table: table,
          uuid: uuid,
          label: label,
          message: 'waiting for its $parent to sync first');

  /// A failure caught around a whole step or row.
  factory SyncIssue.fromError(String table, String label, Object e,
      {String? uuid}) {
    if (e is SyncHttpException) {
      return SyncIssue(
          table: table,
          uuid: uuid,
          label: label,
          code: e.code,
          message: e.serverMessage);
    }
    return SyncIssue(table: table, uuid: uuid, label: label, message: '$e');
  }

  String get key => '$table|${uuid ?? label}';

  SyncProblem get problem {
    final c = code;
    if (c == null) {
      return (message ?? '').startsWith('waiting for')
          ? SyncProblem.waitingForParent
          : SyncProblem.offline;
    }
    if (c == 401) return SyncProblem.signedOut;
    if (c == 402) return SyncProblem.planExpired;
    // Our server always explains a refusal; a bare 403 came from a CDN or
    // firewall in front of it, which signing in again will not clear.
    if (c == 403) {
      return message == null ? SyncProblem.firewall : SyncProblem.notAllowed;
    }
    if (c >= 500) return SyncProblem.serverError;
    return SyncProblem.rejected;
  }

  SyncIssue repeatOf(SyncIssue earlier) => SyncIssue(
        table: table,
        uuid: uuid,
        label: label,
        code: code,
        message: message,
        firstAt: earlier.firstAt,
        attempts: earlier.attempts + 1,
      );

  Map<String, dynamic> toJson() => {
        'table': table,
        'uuid': uuid,
        'label': label,
        'code': code,
        'message': message,
        'firstAt': firstAt.toIso8601String(),
        'attempts': attempts,
      };

  static SyncIssue? fromJson(Object? j) {
    if (j is! Map) return null;
    return SyncIssue(
      table: '${j['table']}',
      uuid: j['uuid'] as String?,
      label: '${j['label']}',
      code: j['code'] as int?,
      message: j['message'] as String?,
      firstAt: DateTime.tryParse('${j['firstAt']}'),
      attempts: (j['attempts'] as int?) ?? 1,
    );
  }

  /// One readable line, with the code support will ask for.
  @override
  String toString() {
    final head = code == null ? problem.title : '${problem.title} ($code)';
    return '$label — $head${message == null ? '' : ': $message'}';
  }
}

/// The record of one finished sync pass.
class SyncRun {
  final DateTime at;
  final int sent;
  final int left;
  final int problems;
  final bool manual;
  final SyncProblem? reason;

  const SyncRun({
    required this.at,
    required this.sent,
    required this.left,
    required this.problems,
    required this.manual,
    this.reason,
  });

  bool get complete => left == 0 && problems == 0;

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'sent': sent,
        'left': left,
        'problems': problems,
        'manual': manual,
        'reason': reason?.name,
      };

  static SyncRun? fromJson(Object? j) {
    if (j is! Map) return null;
    final at = DateTime.tryParse('${j['at']}');
    if (at == null) return null;
    SyncProblem? reason;
    for (final p in SyncProblem.values) {
      if (p.name == j['reason']) reason = p;
    }
    return SyncRun(
      at: at,
      sent: (j['sent'] as int?) ?? 0,
      left: (j['left'] as int?) ?? 0,
      problems: (j['problems'] as int?) ?? 0,
      manual: j['manual'] == true,
      reason: reason,
    );
  }
}

/// A sale still only on this computer.
class WaitingSale {
  final String uuid;
  final String invoice;
  final String? customer;
  final double amount;
  final DateTime? createdOn;
  const WaitingSale(
      this.uuid, this.invoice, this.customer, this.amount, this.createdOn);
}

/// What is still only on this computer, read from LOCAL data only so it
/// answers instantly and offline.
class SyncPending {
  final Map<String, int> byTable;
  final int deletes;
  final List<WaitingSale> sales;
  final int salesCount;
  final double salesTotal;

  const SyncPending({
    this.byTable = const {},
    this.deletes = 0,
    this.sales = const [],
    this.salesCount = 0,
    this.salesTotal = 0,
  });

  int get total => byTable.values.fold(0, (a, b) => a + b) + deletes;

  static const int salesListLimit = 50;

  /// [tables] are the tables the push actually sends — anything else never
  /// leaves `isSynced = 0` and would read as "waiting" for ever.
  static Future<SyncPending> read(
      DatabaseExecutor db, Iterable<String> tables) async {
    const pending =
        '(isSynced = 0 OR isSynced IS NULL) AND (isDeleted = 0 OR isDeleted IS NULL)';
    final byTable = <String, int>{};
    for (final t in tables) {
      try {
        final n = Sqflite.firstIntValue(
                await db.rawQuery('SELECT COUNT(*) FROM $t WHERE $pending')) ??
            0;
        if (n > 0) byTable[t] = n;
      } catch (_) {
        // Table missing on an old schema — nothing of it can be waiting.
      }
    }
    final deletes = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM sync_tombstones')) ??
        0;

    var sales = const <WaitingSale>[];
    var salesTotal = 0.0;
    if ((byTable['sales'] ?? 0) > 0) {
      final rows = await db.rawQuery(
          'SELECT s.uuid, s.invoiceNumber, s.finalAmount, s.createdOn, '
          'c.name AS customer FROM sales s '
          'LEFT JOIN customers c ON c.id = s.customerId '
          'WHERE (s.isSynced = 0 OR s.isSynced IS NULL) '
          'AND (s.isDeleted = 0 OR s.isDeleted IS NULL) '
          'ORDER BY s.id DESC LIMIT $salesListLimit');
      sales = rows
          .map((r) => WaitingSale(
                '${r['uuid'] ?? ''}',
                '${r['invoiceNumber'] ?? '—'}',
                r['customer'] as String?,
                (r['finalAmount'] as num?)?.toDouble() ?? 0,
                DateTime.tryParse('${r['createdOn'] ?? ''}'),
              ))
          .toList();
      final t = await db.rawQuery(
          'SELECT COALESCE(SUM(finalAmount), 0) AS t FROM sales WHERE $pending');
      salesTotal = (t.first['t'] as num?)?.toDouble() ?? 0;
    }
    return SyncPending(
      byTable: byTable,
      deletes: deletes,
      sales: sales,
      salesCount: byTable['sales'] ?? 0,
      salesTotal: salesTotal,
    );
  }
}

/// Live sync state for the header pill and the Sync screen. Device-local:
/// the issues and the run record are about THIS computer, so they live in
/// SharedPreferences rather than a table (no schema change).
class SyncMonitor extends ChangeNotifier {
  SyncMonitor._();
  static final SyncMonitor instance = SyncMonitor._();

  static const _issuesKey = 'sync_issues_v1';
  static const _historyKey = 'sync_history_v1';
  static const _completeKey = 'sync_last_complete_at';
  static const _lastRunKey = 'sync_last_run_at';
  static const int keepRuns = 30;

  bool running = false;
  List<SyncIssue> issues = const [];
  List<SyncRun> history = const [];
  DateTime? lastCompleteAt;
  SyncPending pending = const SyncPending();
  bool _loaded = false;

  // Quiet background passes are left out of [history], so the last attempt
  // is tracked on its own; otherwise it lagged behind "Everything sent".
  DateTime? _lastRunAt;
  DateTime? get lastRunAt =>
      _lastRunAt ?? (history.isEmpty ? null : history.first.at);

  /// Read the saved record once. Never throws — a broken record must not
  /// break the screen.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      issues = _decode(p.getString(_issuesKey), SyncIssue.fromJson);
      history = _decode(p.getString(_historyKey), SyncRun.fromJson);
      lastCompleteAt = DateTime.tryParse(p.getString(_completeKey) ?? '');
      _lastRunAt = DateTime.tryParse(p.getString(_lastRunKey) ?? '');
    } catch (_) {}
    notifyListeners();
  }

  void setPending(SyncPending value) {
    pending = value;
    notifyListeners();
  }

  void started() {
    running = true;
    notifyListeners();
  }

  /// Record a finished pass: the new issues (carrying how long each one has
  /// been failing), what was sent, and the run record.
  Future<void> finished({
    required List<SyncIssue> newIssues,
    required SyncPending before,
    required SyncPending after,
    required bool manual,
  }) async {
    final earlier = {for (final i in issues) i.key: i};
    issues = [
      for (final i in newIssues)
        earlier[i.key] == null ? i : i.repeatOf(earlier[i.key]!),
    ];
    pending = after;
    running = false;

    final run = SyncRun(
      at: DateTime.now(),
      sent: (before.total - after.total).clamp(0, before.total),
      left: after.total,
      problems: issues.length,
      manual: manual,
      reason: issues.isEmpty ? null : issues.first.problem,
    );
    _lastRunAt = run.at;
    if (run.complete) lastCompleteAt = run.at;
    // A background pass that found nothing and left nothing is not news; the
    // 2-minute timer would otherwise bury every real entry within an hour.
    final quiet = run.sent == 0 && run.complete && !manual;
    if (!quiet) history = [run, ...history].take(keepRuns).toList();
    notifyListeners();

    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
          _issuesKey, jsonEncode(issues.map((i) => i.toJson()).toList()));
      await p.setString(
          _historyKey, jsonEncode(history.map((r) => r.toJson()).toList()));
      await p.setString(_lastRunKey, run.at.toIso8601String());
      if (lastCompleteAt != null) {
        await p.setString(_completeKey, lastCompleteAt!.toIso8601String());
      }
    } catch (_) {
      // Never let the record break a sync.
    }
  }

  /// Issue for a given row, if the last pass could not send it.
  SyncIssue? issueFor(String table, String uuid) {
    for (final i in issues) {
      if (i.table == table && i.uuid == uuid) return i;
    }
    return null;
  }

  @visibleForTesting
  void resetForTest() {
    running = false;
    issues = const [];
    history = const [];
    lastCompleteAt = null;
    _lastRunAt = null;
    pending = const SyncPending();
    _loaded = false;
  }

  static List<T> _decode<T>(String? raw, T? Function(Object?) parse) {
    if (raw == null) return [];
    final list = jsonDecode(raw);
    if (list is! List) return [];
    return list.map(parse).whereType<T>().toList();
  }
}
