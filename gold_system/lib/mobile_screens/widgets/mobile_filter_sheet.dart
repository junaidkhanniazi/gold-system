import 'package:flutter/material.dart';

import '../../design_system/tokens/tokens.dart';
import 'mobile_kit.dart';

/// Date-range filter mirroring desktop's `DateRangeFilter`. Holds either
/// `null` (no filter), or a [DateTimeRange].
class MobileDateRangeFilterValue {
  const MobileDateRangeFilterValue({this.start, this.end});
  final DateTime? start;
  final DateTime? end;
  bool get hasRange => start != null && end != null;
  MobileDateRangeFilterValue clear() => const MobileDateRangeFilterValue();
}

/// One choice in a single-select dropdown filter.
class MobileFilterChoice {
  const MobileFilterChoice({required this.label, required this.value});
  final String label;
  final String value;
}

/// One section in the [MobileFilterSheet].
class MobileFilterSection {
  const MobileFilterSection({
    required this.label,
    required this.icon,
    required this.selectedValue,
    required this.choices,
    required this.onChanged,
    this.allLabel = 'All',
  });

  final String label;
  final IconData icon;
  final String selectedValue;
  final List<MobileFilterChoice> choices;
  final String allLabel;
  final ValueChanged<String> onChanged;
}

/// Mobile-native filter bottom sheet. Supports an optional date-range
/// chooser and any number of single-select dropdowns. Mirrors the spirit
/// of desktop `AppFilterBar` / `FilterChipDropdown` / `DateRangeFilter`
/// but folded into a single sheet for thumb-reach.
class MobileFilterSheet extends StatefulWidget {
  const MobileFilterSheet({
    super.key,
    this.dateRange,
    this.onDateRangeChanged,
    required this.sections,
    required this.onApply,
    required this.onClear,
  });

  final MobileDateRangeFilterValue? dateRange;
  final ValueChanged<MobileDateRangeFilterValue>? onDateRangeChanged;
  final List<MobileFilterSection> sections;
  final VoidCallback onApply;
  final VoidCallback onClear;

  static Future<void> show({
    required BuildContext context,
    MobileDateRangeFilterValue? dateRange,
    ValueChanged<MobileDateRangeFilterValue>? onDateRangeChanged,
    required List<MobileFilterSection> sections,
    required VoidCallback onApply,
    required VoidCallback onClear,
  }) {
    return MobileSheetShell.show<void>(
      context,
      builder: (_) => MobileFilterSheet(
        dateRange: dateRange,
        onDateRangeChanged: onDateRangeChanged,
        sections: sections,
        onApply: onApply,
        onClear: onClear,
      ),
    );
  }

  @override
  State<MobileFilterSheet> createState() => _MobileFilterSheetState();
}

class _MobileFilterSheetState extends State<MobileFilterSheet> {
  late MobileDateRangeFilterValue _range =
      widget.dateRange ?? const MobileDateRangeFilterValue();
  late final Map<int, String> _selections = {
    for (var i = 0; i < widget.sections.length; i++)
      i: widget.sections[i].selectedValue,
  };

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _range.hasRange
          ? DateTimeRange(start: _range.start!, end: _range.end!)
          : null,
    );
    if (picked != null) {
      setState(() {
        _range =
            MobileDateRangeFilterValue(start: picked.start, end: picked.end);
      });
      widget.onDateRangeChanged?.call(_range);
    }
  }

  void _clearRange() {
    setState(() => _range = const MobileDateRangeFilterValue());
    widget.onDateRangeChanged?.call(_range);
  }

  String _formatRange() {
    if (!_range.hasRange) return 'Any time';
    final s = _range.start!;
    final e = _range.end!;
    return '${s.day}/${s.month}/${s.year} → ${e.day}/${e.month}/${e.year}';
  }

  @override
  Widget build(BuildContext context) {
    return MobileSheetShell(
      icon: Icons.filter_alt_outlined,
      title: 'Filters',
      subtitle: 'Narrow the list to what you need.',
      primaryLabel: 'Apply',
      primaryIcon: Icons.check_rounded,
      onPrimary: () {
        for (var i = 0; i < widget.sections.length; i++) {
          widget.sections[i].onChanged(_selections[i]!);
        }
        Navigator.pop(context);
        widget.onApply();
      },
      secondaryLabel: 'Clear',
      onSecondary: () {
        setState(() {
          _range = const MobileDateRangeFilterValue();
          for (var i = 0; i < widget.sections.length; i++) {
            _selections[i] = '';
          }
        });
        widget.onDateRangeChanged?.call(const MobileDateRangeFilterValue());
        widget.onClear();
        Navigator.pop(context);
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.onDateRangeChanged != null) ...[
            _SectionLabel('Date range', icon: Icons.event_outlined),
            const SizedBox(height: DsSpacing.sm),
            InkWell(
              borderRadius: DsRadius.mdR,
              onTap: _pickRange,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: DsSpacing.md,
                  vertical: DsSpacing.md,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: DsColors.border),
                  borderRadius: DsRadius.mdR,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined,
                        size: 18, color: DsColors.textSecondary),
                    const SizedBox(width: DsSpacing.sm),
                    Expanded(
                      child: Text(_formatRange(),
                          style: _range.hasRange
                              ? DsType.bodyStrong()
                              : DsType.body(color: DsColors.textSecondary)),
                    ),
                    if (_range.hasRange)
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: _clearRange,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: DsSpacing.lg),
          ],
          for (var i = 0; i < widget.sections.length; i++) ...[
            _SectionLabel(
              widget.sections[i].label,
              icon: widget.sections[i].icon,
            ),
            const SizedBox(height: DsSpacing.sm),
            Wrap(
              spacing: DsSpacing.sm,
              runSpacing: DsSpacing.sm,
              children: [
                _ChoiceChip(
                  label: widget.sections[i].allLabel,
                  selected: _selections[i]!.isEmpty,
                  onTap: () => setState(() => _selections[i] = ''),
                ),
                for (final c in widget.sections[i].choices)
                  _ChoiceChip(
                    label: c.label,
                    selected: _selections[i] == c.value,
                    onTap: () =>
                        setState(() => _selections[i] = c.value),
                  ),
              ],
            ),
            const SizedBox(height: DsSpacing.lg),
          ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label, {required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: DsColors.textSecondary),
        const SizedBox(width: DsSpacing.xs + 2),
        Text(
          label.toUpperCase(),
          style: DsType.label(color: DsColors.textSecondary)
              .copyWith(letterSpacing: 1.4),
        ),
      ],
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.md,
          vertical: DsSpacing.xs + 4,
        ),
        decoration: BoxDecoration(
          color: selected
              ? DsColors.gold500.withValues(alpha: .14)
              : DsColors.surface1,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? DsColors.gold500 : DsColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected)
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: DsColors.gold700,
                ),
              ),
            Text(
              label,
              style: selected
                  ? DsType.smallStrong(color: DsColors.gold700)
                  : DsType.small(color: DsColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
