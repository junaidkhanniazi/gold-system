import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../design_system/components/components.dart';
import '../../design_system/tokens/tokens.dart';
import '../../sync/sync_service.dart';
import '../../sync/sync_status.dart';

/// SYNC — "is my work on the server?", answered on one screen.
///
/// Shopkeepers said things were not syncing and nothing told them so: no
/// error, no "done", no way to see WHICH sale was stuck or WHY. This screen
/// says all of that from LOCAL data, so it opens instantly and works offline,
/// which is exactly when it is opened. It re-reads when it opens and listens
/// to [SyncMonitor]; there is no timer of its own.
class SyncStatusScreen extends StatefulWidget {
  const SyncStatusScreen({super.key});

  /// "Sync now" with honest feedback — shared with the Settings › Account tab.
  static Future<void> syncNow(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final blocked = await SyncService.blockedReason();
    if (blocked != null) {
      messenger.showSnackBar(SnackBar(content: Text('Cannot sync: $blocked.')));
      return;
    }
    if (SyncService.isRunning) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('A sync is already running. Try again in a moment.'),
        ),
      );
      return;
    }
    messenger.showSnackBar(const SnackBar(content: Text('Syncing…')));
    await SyncService.syncAll(manual: true);
    if (!context.mounted) return;
    messenger.hideCurrentSnackBar();
    final issues = SyncMonitor.instance.issues;
    if (issues.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Sync complete. Everything is on the server.'),
        ),
      );
      return;
    }
    // Say exactly what did not go up and why, instead of "complete".
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${issues.length} thing(s) did not reach the server'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: SelectableText(
              '${issues.first.problem.advice}\n\n'
              '${issues.map((i) => '• ${_tableName(i.table)}: $i').join('\n')}',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  State<SyncStatusScreen> createState() => _SyncStatusScreenState();
}

/// Plain name of a synced table. Unknown names fall through as they are.
String _tableName(String table) => switch (table) {
  'categories' => 'Category',
  'customers' => 'Customer',
  'karigars' => 'Karigar',
  'gold_rates' => 'Gold rate',
  'jewellery_items' => 'Item',
  'expenses' => 'Expense',
  'sales' => 'Sale',
  'repairs' => 'Repair',
  'custom_orders' => 'Custom order',
  'old_gold_purchases' => 'Old gold',
  'exchanges' => 'Exchange',
  'settings' => 'Shop settings',
  'customer_ledger_entries' => 'Ledger entry',
  'sync' => 'Sync',
  _ => table,
};

class _SyncStatusScreenState extends State<SyncStatusScreen> {
  bool _errorsOnly = false;
  static final _money = NumberFormat.decimalPattern();
  static final _time = DateFormat('h:mm a');
  static final _dayTime = DateFormat('d MMM, h:mm a');

  final _monitor = SyncMonitor.instance;
  String? _blocked;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    await _monitor.load();
    await SyncService.refreshPending();
    final blocked = await SyncService.blockedReason();
    if (!mounted) return;
    setState(() {
      _blocked = blocked;
      _checked = true;
    });
  }

  Future<void> _syncNow() async {
    await SyncStatusScreen.syncNow(context);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _monitor,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Sync',
            subtitle:
                'What is still only on this computer, and what has reached the server',
            actions: [
              AppButton.primary(
                label: _monitor.running ? 'Syncing…' : 'Sync now',
                icon: Icons.cloud_sync_outlined,
                size: AppButtonSize.sm,
                isLoading: _monitor.running,
                onPressed: _monitor.running ? null : _syncNow,
              ),
            ],
          ),
          Expanded(
            child: !_checked
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.only(top: DsSpacing.lg),
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final left = [
                          _banner(),
                          const SizedBox(height: DsSpacing.lg),
                          if (_monitor.issues.isNotEmpty) ...[
                            _issuesCard(),
                            const SizedBox(height: DsSpacing.lg),
                          ],
                          _waitingCard(),
                        ];
                        final right = [_lastSyncCard()];
                        if (c.maxWidth < 900) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...left,
                              const SizedBox(height: DsSpacing.lg),
                              ...right,
                              const SizedBox(height: DsSpacing.lg),
                              _historyCard(),
                            ],
                          );
                        }
                        // The record gets the full width below, so it is
                        // never squeezed into the side column.
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: left,
                                  ),
                                ),
                                const SizedBox(width: DsSpacing.lg),
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: right,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: DsSpacing.lg),
                            _historyCard(),
                          ],
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ── Status banner ─────────────────────────────────────────────────────
  Widget _banner() {
    final pending = _monitor.pending;
    final issues = _monitor.issues;
    final Color tone;
    final Color soft;
    final IconData icon;
    final String title;
    final String body;

    if (_monitor.running) {
      tone = DsColors.info;
      soft = DsColors.infoSoft;
      icon = Icons.sync_rounded;
      title = 'Syncing now…';
      body = 'Sending this computer\'s changes and fetching the server\'s.';
    } else if (_blocked != null) {
      tone = DsColors.warning;
      soft = DsColors.warningSoft;
      icon = Icons.cloud_off_rounded;
      title = _blocked!;
      body = pending.total == 0
          ? 'Nothing is waiting. Your work is saved on this computer.'
          : 'Keep working — everything is saved on this computer. '
                '${pending.total} change(s) will go to the server once this is fixed.';
    } else if (issues.isNotEmpty) {
      final first = issues.first;
      tone = DsColors.danger;
      soft = DsColors.dangerSoft;
      icon = Icons.error_outline_rounded;
      title = first.code == null
          ? first.problem.title
          : '${first.problem.title} (${first.code})';
      body =
          '${issues.length} thing(s) did not reach the server. '
          'Your work is safe on this computer. ${first.problem.advice}';
    } else if (pending.total > 0) {
      tone = DsColors.info;
      soft = DsColors.infoSoft;
      icon = Icons.cloud_upload_outlined;
      title = '${pending.total} change(s) waiting to send';
      body =
          'They go to the server by themselves within 2 minutes. '
          'Press Sync now to send them at once.';
    } else {
      tone = DsColors.success;
      soft = DsColors.successSoft;
      icon = Icons.cloud_done_outlined;
      title = 'Everything is on the server';
      body =
          'Nothing is waiting. Changes made here are safe on the server '
          'and show on the mobile app.';
    }

    return Container(
      padding: const EdgeInsets.all(DsSpacing.xl),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: tone.withValues(alpha: .35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: tone, size: 26),
          const SizedBox(width: DsSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: DsType.h3(color: tone)),
                const SizedBox(height: DsSpacing.xs),
                Text(body, style: DsType.body(color: DsColors.textPrimary)),
                if (pending.salesCount > 0) ...[
                  const SizedBox(height: DsSpacing.sm),
                  Text(
                    '${pending.salesCount} sale(s) waiting · '
                    'Rs ${_money.format(pending.salesTotal.round())}',
                    style: DsType.bodyStrong(color: DsColors.textPrimary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Could not be sent ─────────────────────────────────────────────────
  Widget _issuesCard() {
    final issues = _monitor.issues;
    return _card(
      title: 'Could not be sent',
      subtitle:
          'The last sync could not send these. If it repeats, '
          'send this list to support.',
      children: [
        for (final i in issues)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: DsSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  i.problem == SyncProblem.waitingForParent
                      ? Icons.hourglass_empty_rounded
                      : Icons.warning_amber_rounded,
                  size: 16,
                  color: i.problem == SyncProblem.waitingForParent
                      ? DsColors.warning
                      : DsColors.danger,
                ),
                const SizedBox(width: DsSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        '${_tableName(i.table)}: $i',
                        style: DsType.body(color: DsColors.textPrimary),
                      ),
                      if (i.attempts > 1)
                        Text(
                          'Failing since ${_dayTime.format(i.firstAt)} · '
                          '${i.attempts} tries',
                          style: DsType.small(color: DsColors.textSecondary),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ── Waiting to send ───────────────────────────────────────────────────
  Widget _waitingCard() {
    final pending = _monitor.pending;
    final others = Map<String, int>.from(pending.byTable)..remove('sales');
    return _card(
      title: 'Waiting to send',
      subtitle: pending.total == 0
          ? 'Nothing is waiting on this computer'
          : '${pending.total} change(s) are only on this computer',
      children: [
        if (pending.sales.isNotEmpty) ...[
          _saleRow(const [
            'Time',
            'Invoice',
            'Customer',
            'Amount',
            'Status',
          ], header: true),
          for (final s in pending.sales) _waitingSaleRow(s),
          if (pending.salesCount > pending.sales.length)
            Padding(
              padding: const EdgeInsets.only(top: DsSpacing.sm),
              child: Text(
                '+ ${pending.salesCount - pending.sales.length} more sale(s)',
                style: DsType.small(color: DsColors.textSecondary),
              ),
            ),
        ],
        if (others.isNotEmpty || pending.deletes > 0)
          Padding(
            padding: const EdgeInsets.only(top: DsSpacing.md),
            child: Wrap(
              spacing: DsSpacing.sm,
              runSpacing: DsSpacing.sm,
              children: [
                for (final e in others.entries)
                  AppChip(
                    label: '${_tableName(e.key)} · ${e.value}',
                    tone: AppChipTone.info,
                  ),
                if (pending.deletes > 0)
                  AppChip(
                    label: 'Deletions · ${pending.deletes}',
                    tone: AppChipTone.info,
                  ),
              ],
            ),
          ),
        if (pending.total == 0)
          Text(
            'Every sale and change made here has reached the server.',
            style: DsType.body(color: DsColors.textSecondary),
          ),
      ],
    );
  }

  Widget _waitingSaleRow(WaitingSale s) {
    final issue = _monitor.issueFor('sales', s.uuid);
    return _saleRow(
      [
        s.createdOn == null ? '—' : _time.format(s.createdOn!),
        s.invoice,
        s.customer ?? 'Walk-in',
        'Rs ${_money.format(s.amount.round())}',
        issue == null ? 'Waiting' : issue.problem.title,
      ],
      warn: issue != null,
      tooltip: issue?.toString(),
    );
  }

  Widget _saleRow(
    List<String> cells, {
    bool header = false,
    bool warn = false,
    String? tooltip,
  }) {
    const flex = [2, 3, 3, 2, 3];
    final base = header
        ? DsType.smallStrong(color: DsColors.textSecondary)
        : DsType.body(color: DsColors.textPrimary);
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.sm),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: DsColors.border)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: flex[i],
              // Amount is right-aligned and Status left-aligned; without a
              // gap they ran together ("Rs 12,120Waiting").
              child: Padding(
                padding: EdgeInsets.only(left: i == 4 ? DsSpacing.lg : 0),
                child: Text(
                  cells[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: i == 3 ? TextAlign.end : TextAlign.start,
                  style: i == 4 && !header
                      ? DsType.smallStrong(
                          color: warn ? DsColors.danger : DsColors.warning,
                        )
                      : base,
                ),
              ),
            ),
        ],
      ),
    );
    return tooltip == null ? row : Tooltip(message: tooltip, child: row);
  }

  // ── Right column ──────────────────────────────────────────────────────
  Widget _lastSyncCard() {
    final last = _monitor.lastRunAt;
    return _card(
      title: 'Last sync',
      children: [
        _kv(
          'Everything sent',
          _monitor.lastCompleteAt == null
              ? 'Not yet on this computer'
              : _dayTime.format(_monitor.lastCompleteAt!),
        ),
        _kv('Last attempt', last == null ? '—' : _dayTime.format(last)),
        _kv('Waiting now', '${_monitor.pending.total}'),
        _kv(
          'Could not be sent',
          '${_monitor.issues.length}',
          color: _monitor.issues.isEmpty ? null : DsColors.danger,
        ),
        _kv('Automatic sync', 'Seconds after a change'),
      ],
    );
  }

  Widget _historyCard() {
    final runs = _monitor.history
        .where((r) => !_errorsOnly || !r.complete)
        .toList();
    return _card(
      title: 'Sync record',
      subtitle: 'Recent syncs on this computer',
      trailing: FilterChip(
        label: const Text('Errors only'),
        selected: _errorsOnly,
        onSelected: (v) => setState(() => _errorsOnly = v),
      ),
      children: [
        if (runs.isEmpty)
          Text(
            _errorsOnly
                ? 'No failed syncs in the record.'
                : 'No sync recorded yet.',
            style: DsType.body(color: DsColors.textSecondary),
          ),
        for (final r in runs) _runRow(r),
      ],
    );
  }

  Widget _runRow(SyncRun r) {
    final color = r.complete
        ? DsColors.success
        : r.problems > 0
        ? DsColors.danger
        : DsColors.warning;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 190,
            child: Text(
              '${_dayTime.format(r.at)}${r.manual ? ' · manual' : ''}',
              style: DsType.body(color: DsColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              r.complete
                  ? '${r.sent} sent · all done'
                  : '${r.sent} sent · ${r.left} left'
                        '${r.reason == null ? '' : ' · ${r.reason!.title}'}',
              style: DsType.bodyStrong(color: color),
            ),
          ),
        ],
      ),
    );
  }

  // ── Pieces ────────────────────────────────────────────────────────────
  Widget _card({
    required String title,
    String? subtitle,
    Widget? trailing,
    required List<Widget> children,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: DsType.h3())),
              ?trailing,
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle, style: DsType.small(color: DsColors.textSecondary)),
          ],
          const SizedBox(height: DsSpacing.md),
          ...children,
        ],
      ),
    );
  }

  Widget _kv(String k, String v, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.xs + 2),
      child: Row(
        children: [
          Expanded(
            child: Text(k, style: DsType.body(color: DsColors.textSecondary)),
          ),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.end,
              style: DsType.bodyStrong(color: color ?? DsColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
