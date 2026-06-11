import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/components.dart';
import '../../../design_system/tokens/tokens.dart';
import '../../models/gold_rate_model.dart';
import '../../providers/gold_rate_provider.dart';
import '../../screens/widgets/permission_guard.dart';
import '../widgets/mobile_drawer.dart';
import '../widgets/mobile_kit.dart';
import 'mobile_add_gold_rate_modal.dart';
import 'mobile_edit_gold_rate_modal.dart';

/// Modern Atelier mobile gold rates list with date filter.
class MobileGoldRatesScreen extends StatefulWidget {
  const MobileGoldRatesScreen({super.key});

  @override
  State<MobileGoldRatesScreen> createState() => _MobileGoldRatesScreenState();
}

class _MobileGoldRatesScreenState extends State<MobileGoldRatesScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<GoldRateProvider>();
      if (provider.rates.isEmpty) provider.loadRates();
    });
  }

  String _fmt(String? d) {
    if (d == null) return '—';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(d));
    } catch (_) {
      return d;
    }
  }

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GoldRateProvider>();
    final allRates = provider.rates;
    final filtered = _selectedDate == null
        ? allRates
        : allRates.where((r) {
            if (r.createdOn == null) return false;
            return _sameDate(DateTime.parse(r.createdOn!).toLocal(),
                _selectedDate!);
          }).toList();

    return MobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: const MobileDrawer(activeMenu: 'Gold Rates'),
      title: 'Gold rates',
      subtitle: '${filtered.length} entries',
      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
      fab: PermissionGuard(
        module: 'Inventory',
        action: PermissionAction.create,
        child: FloatingActionButton.extended(
          backgroundColor: DsColors.gold500,
          foregroundColor: DsColors.ink900,
          onPressed: () => MobileSheetShell.show(
            context,
            builder: (_) => const MobileAddGoldRateModal(),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text('New rate', style: DsType.bodyStrong()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DsSpacing.md,
              DsSpacing.md,
              DsSpacing.md,
              DsSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: AppButton.secondary(
                    label: _selectedDate == null
                        ? 'Filter by date'
                        : DateFormat('dd MMM yyyy').format(_selectedDate!),
                    icon: Icons.calendar_today_rounded,
                    fullWidth: true,
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = picked);
                      }
                    },
                  ),
                ),
                if (_selectedDate != null) ...[
                  const SizedBox(width: DsSpacing.sm),
                  IconButton(
                    onPressed: () => setState(() => _selectedDate = null),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: DsColors.danger,
                      size: 20,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: DsColors.gold500,
                    onRefresh: () => provider.loadRates(),
                    child: filtered.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              EmptyState(
                                icon: Icons.show_chart_rounded,
                                title: 'No rates yet',
                                body: 'Tap "New rate" to record today\'s gold '
                                    'prices.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              DsSpacing.md,
                              0,
                              DsSpacing.md,
                              DsSpacing.xxl + 56,
                            ),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: DsSpacing.sm),
                            itemBuilder: (_, index) {
                              return _RateCard(
                                rate: filtered[index],
                                dateText: _fmt(filtered[index].createdOn),
                                onEdit: () => MobileSheetShell.show(
                                  context,
                                  builder: (_) => MobileEditGoldRateModal(
                                    rate: filtered[index],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _RateCard extends StatelessWidget {
  const _RateCard({
    required this.rate,
    required this.dateText,
    required this.onEdit,
  });
  final GoldRateModel rate;
  final String dateText;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.mdR,
        border: Border.all(color: DsColors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DsSpacing.md,
              vertical: DsSpacing.sm + 2,
            ),
            decoration: const BoxDecoration(
              color: DsColors.surface1,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 14,
                  color: DsColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(dateText, style: DsType.bodyStrong()),
                ),
                PermissionGuard(
                  module: 'Inventory',
                  action: PermissionAction.update,
                  child: InkWell(
                    onTap: onEdit,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: DsColors.gold500.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.edit_outlined,
                        color: DsColors.gold700,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(DsSpacing.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _RateChip(label: '24K', value: rate.rate24k),
                _RateChip(label: '22K', value: rate.rate22k),
                _RateChip(label: '21K', value: rate.rate21k),
                _RateChip(label: 'Silver', value: rate.silverRate),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RateChip extends StatelessWidget {
  const _RateChip({required this.label, required this.value});
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: DsType.label(color: DsColors.textSecondary),
        ),
        const SizedBox(height: 4),
        Text(
          value.toStringAsFixed(0),
          style: DsType.bodyStrong(color: DsColors.gold700),
        ),
        const SizedBox(height: 2),
        Text(
          'PKR',
          style: DsType.label(color: DsColors.textSecondary)
              .copyWith(fontSize: 9),
        ),
      ],
    );
  }
}
