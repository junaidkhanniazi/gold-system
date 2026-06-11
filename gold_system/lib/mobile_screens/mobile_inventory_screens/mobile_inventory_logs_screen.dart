import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../providers/inventory_provider.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';

/// Modern Atelier mobile inventory logs feed. Refreshable list with
/// action badge, item id, weight + quantity meta.
class MobileInventoryLogsScreen extends StatefulWidget {
  const MobileInventoryLogsScreen({super.key});

  @override
  State<MobileInventoryLogsScreen> createState() =>
      _MobileInventoryLogsScreenState();
}

class _MobileInventoryLogsScreenState extends State<MobileInventoryLogsScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<InventoryProvider>();
      if (provider.logs.isEmpty) provider.loadLogs();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final logs = provider.logs;

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Inventory Logs'),
      title: 'Inventory logs',
      subtitle: '${logs.length} entries',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              color: DsColors.gold500,
              onRefresh: () => provider.loadLogs(),
              child: logs.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 120),
                        EmptyState(
                          icon: Icons.history_rounded,
                          title: 'No logs yet',
                          body: 'Stock movements will appear here.',
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        DsSpacing.md,
                        DsSpacing.md,
                        DsSpacing.md,
                        DsSpacing.xxl,
                      ),
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: logs.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: DsSpacing.sm),
                      itemBuilder: (_, index) {
                        final log = logs[index];
                        return _LogCard(log: log);
                      },
                    ),
            ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.log});
  final dynamic log;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      padding: const EdgeInsets.all(DsSpacing.sm + 4),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _ActionBadge(action: '${log.action}'),
                  const SizedBox(width: 8),
                  Text(
                    'Item #${log.itemId}',
                    style: DsType.bodyStrong(),
                  ),
                ],
              ),
              Text(
                '${log.createdOn ?? ''}'.split('T').first,
                style: DsType.small(color: DsColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: DsSpacing.sm + 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Meta(
                icon: Icons.numbers_rounded,
                label: 'Qty',
                value: '${log.quantity}',
              ),
              _Meta(
                icon: Icons.scale_outlined,
                label: 'Weight',
                value: '${log.weight} g',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionBadge extends StatelessWidget {
  const _ActionBadge({required this.action});
  final String action;

  @override
  Widget build(BuildContext context) {
    Color tone;
    IconData icon;
    switch (action.toLowerCase()) {
      case 'create':
        tone = DsColors.success;
        icon = Icons.add_circle_outline_rounded;
        break;
      case 'update':
        tone = DsColors.warning;
        icon = Icons.edit_note_rounded;
        break;
      case 'delete':
        tone = DsColors.danger;
        icon = Icons.delete_outline_rounded;
        break;
      default:
        tone = DsColors.gold600;
        icon = Icons.info_outline_rounded;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: tone),
          const SizedBox(width: 4),
          Text(
            action.toUpperCase(),
            style: DsType.label(color: tone),
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: DsColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          '$label: ',
          style: DsType.small(color: DsColors.textSecondary),
        ),
        Text(value, style: DsType.smallStrong()),
      ],
    );
  }
}
