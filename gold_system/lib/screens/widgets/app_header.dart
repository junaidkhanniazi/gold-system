import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design_system/tokens/tokens.dart';
import '../../providers/network_provider.dart';
import '../../providers/sync_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/branch_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/sale_provider.dart';
import '../../providers/settings_provider.dart';
import '../../models/branch_model.dart';
import '../../core/nav_targets.dart';
import '../../sync/sync_status.dart';
import '../sales/new_sale_screen.dart';
import 'main_layout.dart';

/// Top header for the desktop shell. Forms a continuous L-shape with the
/// sidebar: same [DsColors.ink900] surface, hair-line gold divider at the
/// bottom edge, calm typography, single accent.
///
/// Behavior preserved 1-to-1 from the previous implementation â€”
/// online/offline indicator, "New Sale" button, user name + role chip.
/// (The "New Sale" route still pushes a [MaterialPageRoute] outside the
///  shell. That workflow concern is tracked in the modernization roadmap
///  and intentionally left untouched in this pass.)
class AppHeader extends StatelessWidget {
  const AppHeader({super.key, this.onOpenCommandPalette});

  /// Called when the user clicks the search pill in the header.
  /// When null, the pill renders as a non-interactive hint.
  final VoidCallback? onOpenCommandPalette;

  static const double height = 64;

  @override
  Widget build(BuildContext context) {
    final network = context.watch<NetworkProvider>();
    final userProvider = context.watch<UserProvider>();
    final sync = context.watch<SyncProvider>();
    final branches = context.watch<BranchProvider>();
    final user = userProvider.currentUser;

    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: DsColors.ink900,
        border: Border(
          bottom: BorderSide(color: DsColors.onInkDivider, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: DsSpacing.xxl),
      child: Row(
        children: [
          _Wordmark(),
          const SizedBox(width: DsSpacing.xxl),
          _CommandHint(onTap: onOpenCommandPalette),
          const Spacer(),
          if (branches.showSwitcher) ...[
            _BranchSwitcher(branches: branches),
            const SizedBox(width: DsSpacing.md),
          ],
          ListenableBuilder(
            listenable: SyncMonitor.instance,
            builder: (context, _) {
              final m = SyncMonitor.instance;
              return _SyncPill(
                isOnline: network.isOnline,
                isSyncing: sync.isSyncing || m.running,
                waiting: m.pending.total,
                notSent: m.issues.length,
                onTap: () => MainLayout.goTo(context, kSyncScreenIndex),
              );
            },
          ),
          const SizedBox(width: DsSpacing.md),
          _NewSaleButton(),
          const SizedBox(width: DsSpacing.lg),
          _UserChip(name: user?.name, role: user?.role),
        ],
      ),
    );
  }
}

class _BranchSwitcher extends StatelessWidget {
  const _BranchSwitcher({required this.branches});
  final BranchProvider branches;

  @override
  Widget build(BuildContext context) {
    final active = branches.activeBranch;
    return PopupMenuButton<int>(
      tooltip: 'Switch branch',
      onSelected: (id) async {
        Branch? selected;
        for (final x in branches.branches) {
          if (x.serverId == id || x.id == id) {
            selected = x;
            break;
          }
        }
        if (selected == null) return;
        await branches.switchTo(selected);
        if (!context.mounted) return;
        await Future.wait([
          context.read<SettingsProvider>().loadSettings(),
          context.read<CustomerProvider>().loadCustomers(),
          context.read<InventoryProvider>().loadItems(),
          context.read<SaleProvider>().loadSales(),
        ]);
      },
      itemBuilder: (context) => branches.branches
          .map(
            (b) => PopupMenuItem<int>(
              value: b.serverId ?? b.id ?? 0,
              child: Text(b.name),
            ),
          )
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: DsColors.ink800,
          borderRadius: DsRadius.smR,
          border: Border.all(color: DsColors.onInkDivider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.storefront_outlined, size: 16, color: DsColors.gold300),
            const SizedBox(width: 8),
            Text(
              active?.name ?? 'Branch',
              style: const TextStyle(color: DsColors.ink50, fontSize: 13),
            ),
            const Icon(Icons.expand_more, size: 16, color: DsColors.ink50),
          ],
        ),
      ),
    );
  }
}

// â”€â”€â”€ Wordmark â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _Wordmark extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [DsColors.gold300, DsColors.gold600],
            ),
            borderRadius: DsRadius.smR,
          ),
          alignment: Alignment.center,
          child: Text(
            'A',
            style: DsType.wordmark(size: 18, color: DsColors.ink900),
          ),
        ),
        const SizedBox(width: DsSpacing.md),
        Text(
          'Assan Jewel',
          style: DsType.wordmark(
            size: 20,
            color: DsColors.onInkHigh,
            weight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// â”€â”€â”€ Command palette trigger â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _CommandHint extends StatefulWidget {
  const _CommandHint({this.onTap});
  final VoidCallback? onTap;

  @override
  State<_CommandHint> createState() => _CommandHintState();
}

class _CommandHintState extends State<_CommandHint> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null;
    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      constraints: const BoxConstraints(maxWidth: 360, minWidth: 240),
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: DsSpacing.md),
      decoration: BoxDecoration(
        color: _hover ? DsColors.ink700 : DsColors.ink800,
        borderRadius: DsRadius.mdR,
        border: Border.all(
          color: _hover ? DsColors.gold600 : DsColors.onInkDivider,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: 16,
            color: _hover ? DsColors.gold400 : DsColors.onInkMedium,
          ),
          const SizedBox(width: DsSpacing.sm),
          Expanded(
            child: Text(
              'Search anything...',
              style: DsType.small(color: DsColors.onInkMedium),
            ),
          ),
          _KeyHint(text: 'Ctrl'),
          const SizedBox(width: 2),
          _KeyHint(text: 'K'),
        ],
      ),
    );

    final tooltipped = Tooltip(
      message: interactive ? 'Open command palette' : 'Quick search',
      child: pill,
    );

    if (!interactive) return tooltipped;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(onTap: widget.onTap, child: tooltipped),
    );
  }
}

class _KeyHint extends StatelessWidget {
  const _KeyHint({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: DsColors.ink900,
        borderRadius: const BorderRadius.all(Radius.circular(4)),
        border: Border.all(color: DsColors.onInkDivider, width: 1),
      ),
      child: Text(
        text,
        style: DsType.small(color: DsColors.onInkMedium).copyWith(fontSize: 10),
      ),
    );
  }
}

// â”€â”€â”€ Sync / network status pill â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _SyncPill extends StatelessWidget {
  const _SyncPill({
    required this.isOnline,
    required this.isSyncing,
    required this.waiting,
    required this.notSent,
    required this.onTap,
  });

  final bool isOnline;
  final bool isSyncing;
  final int waiting;
  final int notSent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color dot;
    final String label;
    if (isSyncing) {
      dot = DsColors.gold400;
      label = 'Syncing...';
    } else if (!isOnline) {
      dot = DsColors.warning;
      label = waiting > 0 ? 'Offline · $waiting waiting' : 'Offline';
    } else if (notSent > 0) {
      dot = DsColors.danger;
      label = '$notSent not sent';
    } else if (waiting > 0) {
      dot = DsColors.gold400;
      label = '$waiting waiting';
    } else {
      dot = DsColors.success;
      label = 'Synced';
    }

    return Tooltip(
      message: 'Open Sync',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(onTap: onTap, child: _pill(dot, label)),
      ),
    );
  }

  Widget _pill(Color dot, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.md,
        vertical: DsSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: DsColors.ink800,
        borderRadius: DsRadius.pillR,
        border: Border.all(color: DsColors.onInkDivider, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PulseDot(color: dot, pulse: isSyncing),
          const SizedBox(width: DsSpacing.sm),
          Text(
            label,
            style: DsType.smallStrong(color: DsColors.onInkHigh),
          ),
        ],
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color, required this.pulse});
  final Color color;
  final bool pulse;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.pulse) {
      return Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
        ),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: Color.lerp(widget.color.withValues(alpha: .35), widget.color, _c.value),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

// â”€â”€â”€ New Sale CTA â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _NewSaleButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ElevatedButton.icon(
        // Behavior preserved from the previous header â€” opens NewSaleScreen
        // outside the shell. Workflow improvement tracked separately.
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NewSaleScreen()),
          );
        },
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('New Sale'),
        style: ElevatedButton.styleFrom(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          padding: const EdgeInsets.symmetric(
            horizontal: DsSpacing.lg,
            vertical: 0,
          ),
          textStyle: DsType.bodyStrong(),
          shape: const RoundedRectangleBorder(borderRadius: DsRadius.mdR),
          elevation: 0,
        ),
      ),
    );
  }
}

// â”€â”€â”€ User chip â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _UserChip extends StatelessWidget {
  const _UserChip({this.name, this.role});

  final String? name;
  final String? role;

  @override
  Widget build(BuildContext context) {
    final initials = _initialsFor(name);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: DsColors.gold500,
            shape: BoxShape.circle,
            border: Border.all(color: DsColors.gold300, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Text(
            initials,
            style: DsType.smallStrong(color: DsColors.ink900),
          ),
        ),
        const SizedBox(width: DsSpacing.md),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name ?? 'User',
              style: DsType.bodyStrong(color: DsColors.onInkHigh),
            ),
            Text(
              (role ?? '').isEmpty ? 'Member' : _prettyRole(role!),
              style: DsType.small(color: DsColors.onInkMedium),
            ),
          ],
        ),
      ],
    );
  }

  static String _initialsFor(String? name) {
    if (name == null || name.trim().isEmpty) return 'U';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }

  static String _prettyRole(String role) {
    if (role.isEmpty) return '';
    return role[0].toUpperCase() + role.substring(1).toLowerCase();
  }
}
