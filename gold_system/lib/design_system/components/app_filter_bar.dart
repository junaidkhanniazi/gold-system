import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../tokens/tokens.dart';
import 'app_button.dart';
import 'app_chip.dart';

/// A single filter option presented to the user.
class FilterOption<T> {
  const FilterOption({required this.value, required this.label, this.icon});
  final T value;
  final String label;
  final IconData? icon;
}

/// Reusable filter dropdown for list screens.
///
/// Renders as a button-style chip that opens a small popup with the
/// available [options]. A `null` value means "All" (no filter).
class FilterChipDropdown<T> extends StatelessWidget {
  const FilterChipDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.icon,
  });

  /// e.g. "Category", "Status", "Purity".
  final String label;

  /// Currently-selected value. `null` = "All".
  final T? value;

  /// Possible values (excluding "All" — that's added automatically).
  final List<FilterOption<T>> options;

  final ValueChanged<T?> onChanged;

  /// Optional leading icon (e.g. Icons.category_outlined).
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final selected = value == null
        ? null
        : options.firstWhere(
            (o) => o.value == value,
            orElse: () => FilterOption(value: value as T, label: value.toString()),
          );
    final isActive = value != null;

    return _FilterButton(
      label: label,
      activeText: selected?.label,
      isActive: isActive,
      icon: icon ?? Icons.filter_list_rounded,
      onTap: (button) async {
        final RenderBox box = button.findRenderObject() as RenderBox;
        final Offset pos = box.localToGlobal(Offset.zero);
        final Size size = box.size;
        final RenderBox overlay =
            Overlay.of(context).context.findRenderObject() as RenderBox;

        final picked = await showMenu<_MenuPick<T>>(
          context: context,
          color: DsColors.surface0,
          elevation: 8,
          shadowColor: DsColors.ink900.withValues(alpha: .12),
          shape: const RoundedRectangleBorder(borderRadius: DsRadius.mdR),
          position: RelativeRect.fromRect(
            Rect.fromLTWH(pos.dx, pos.dy + size.height + 6, size.width, 0),
            Offset.zero & overlay.size,
          ),
          items: [
            PopupMenuItem<_MenuPick<T>>(
              value: const _MenuPick.all(),
              child: Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: Icon(Icons.layers_clear_outlined, size: 14),
                  ),
                  const SizedBox(width: DsSpacing.sm),
                  Text('All', style: DsType.body()),
                ],
              ),
            ),
            const PopupMenuDivider(height: 6),
            for (final opt in options)
              PopupMenuItem<_MenuPick<T>>(
                value: _MenuPick.value(opt.value),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: Icon(
                        opt.icon ?? Icons.label_outline_rounded,
                        size: 14,
                        color: DsColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: DsSpacing.sm),
                    Text(opt.label, style: DsType.body()),
                  ],
                ),
              ),
          ],
        );
        if (picked != null) {
          onChanged(picked.isAll ? null : picked.value);
        }
      },
    );
  }
}

class _MenuPick<T> {
  const _MenuPick.all()
      : isAll = true,
        value = null;
  const _MenuPick.value(this.value) : isAll = false;
  final bool isAll;
  final T? value;
}

class _FilterButton extends StatefulWidget {
  const _FilterButton({
    required this.label,
    required this.activeText,
    required this.isActive,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String? activeText;
  final bool isActive;
  final IconData icon;
  final void Function(BuildContext button) onTap;

  @override
  State<_FilterButton> createState() => _FilterButtonState();
}

class _FilterButtonState extends State<_FilterButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final Color bg = widget.isActive
        ? DsColors.gold50
        : _hover
            ? DsColors.surface2
            : DsColors.surface0;
    final Color borderColor =
        widget.isActive ? DsColors.gold500 : DsColors.border;
    final Color fg =
        widget.isActive ? DsColors.gold800 : DsColors.textPrimary;

    return Builder(
      builder: (innerContext) => MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: () => widget.onTap(innerContext),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: 32,
            padding: const EdgeInsets.symmetric(
              horizontal: DsSpacing.md,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: DsRadius.mdR,
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 14, color: fg),
                const SizedBox(width: 6),
                Text(
                  '${widget.label}: ',
                  style: DsType.smallStrong(color: fg),
                ),
                Text(
                  widget.activeText ?? 'All',
                  style: DsType.small(color: fg),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.expand_more_rounded,
                  size: 14,
                  color: fg,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// DATE RANGE FILTER (button + dropdown with presets)
// ════════════════════════════════════════════════════════════════════════
enum DateRangePreset { all, today, yesterday, last7Days, last30Days, thisMonth, lastMonth, thisYear, custom }

class DateRangeValue {
  const DateRangeValue({required this.start, required this.end, required this.preset});

  final DateTime? start;
  final DateTime? end;
  final DateRangePreset preset;

  bool get isAll => preset == DateRangePreset.all;

  static DateRangeValue all() =>
      const DateRangeValue(start: null, end: null, preset: DateRangePreset.all);

  bool matches(DateTime? candidate) {
    if (isAll) return true;
    if (candidate == null) return false;
    if (start != null && candidate.isBefore(start!)) return false;
    if (end != null) {
      // inclusive end (compare with end + 1 day)
      final exclusiveEnd = end!.add(const Duration(days: 1));
      if (!candidate.isBefore(exclusiveEnd)) return false;
    }
    return true;
  }
}

class DateRangeFilter extends StatelessWidget {
  const DateRangeFilter({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Date',
  });

  final DateRangeValue value;
  final ValueChanged<DateRangeValue> onChanged;
  final String label;

  static final _fmt = DateFormat('d MMM');

  String _activeText() {
    switch (value.preset) {
      case DateRangePreset.all:
        return 'All';
      case DateRangePreset.today:
        return 'Today';
      case DateRangePreset.yesterday:
        return 'Yesterday';
      case DateRangePreset.last7Days:
        return 'Last 7 days';
      case DateRangePreset.last30Days:
        return 'Last 30 days';
      case DateRangePreset.thisMonth:
        return 'This month';
      case DateRangePreset.lastMonth:
        return 'Last month';
      case DateRangePreset.thisYear:
        return 'This year';
      case DateRangePreset.custom:
        if (value.start != null && value.end != null) {
          return '${_fmt.format(value.start!)} → ${_fmt.format(value.end!)}';
        }
        return 'Custom';
    }
  }

  DateRangeValue _resolve(DateRangePreset preset, [DateTimeRange? custom]) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (preset) {
      case DateRangePreset.all:
        return DateRangeValue.all();
      case DateRangePreset.today:
        return DateRangeValue(start: today, end: today, preset: preset);
      case DateRangePreset.yesterday:
        final y = today.subtract(const Duration(days: 1));
        return DateRangeValue(start: y, end: y, preset: preset);
      case DateRangePreset.last7Days:
        return DateRangeValue(
          start: today.subtract(const Duration(days: 6)),
          end: today,
          preset: preset,
        );
      case DateRangePreset.last30Days:
        return DateRangeValue(
          start: today.subtract(const Duration(days: 29)),
          end: today,
          preset: preset,
        );
      case DateRangePreset.thisMonth:
        return DateRangeValue(
          start: DateTime(now.year, now.month, 1),
          end: today,
          preset: preset,
        );
      case DateRangePreset.lastMonth:
        final firstOfThis = DateTime(now.year, now.month, 1);
        final lastOfPrev = firstOfThis.subtract(const Duration(days: 1));
        final firstOfPrev = DateTime(lastOfPrev.year, lastOfPrev.month, 1);
        return DateRangeValue(start: firstOfPrev, end: lastOfPrev, preset: preset);
      case DateRangePreset.thisYear:
        return DateRangeValue(
          start: DateTime(now.year, 1, 1),
          end: today,
          preset: preset,
        );
      case DateRangePreset.custom:
        if (custom == null) return value;
        return DateRangeValue(
          start: DateTime(custom.start.year, custom.start.month, custom.start.day),
          end: DateTime(custom.end.year, custom.end.month, custom.end.day),
          preset: preset,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FilterButton(
      label: label,
      activeText: _activeText(),
      isActive: !value.isAll,
      icon: Icons.calendar_today_rounded,
      onTap: (button) async {
        final RenderBox box = button.findRenderObject() as RenderBox;
        final Offset pos = box.localToGlobal(Offset.zero);
        final Size size = box.size;
        final RenderBox overlay =
            Overlay.of(context).context.findRenderObject() as RenderBox;

        final picked = await showMenu<DateRangePreset>(
          context: context,
          color: DsColors.surface0,
          elevation: 8,
          shadowColor: DsColors.ink900.withValues(alpha: .12),
          shape: const RoundedRectangleBorder(borderRadius: DsRadius.mdR),
          position: RelativeRect.fromRect(
            Rect.fromLTWH(pos.dx, pos.dy + size.height + 6, size.width, 0),
            Offset.zero & overlay.size,
          ),
          items: [
            for (final p in DateRangePreset.values)
              PopupMenuItem<DateRangePreset>(
                value: p,
                child: Text(
                  _labelFor(p),
                  style: DsType.body(),
                ),
              ),
          ],
        );
        if (picked == null) return;
        if (picked == DateRangePreset.custom) {
          if (!context.mounted) return;
          final r = await showDateRangePicker(
            context: context,
            initialDateRange: DateTimeRange(
              start: value.start ?? DateTime.now().subtract(const Duration(days: 30)),
              end: value.end ?? DateTime.now(),
            ),
            firstDate: DateTime(2020),
            lastDate: DateTime.now().add(const Duration(days: 30)),
          );
          if (r == null) return;
          onChanged(_resolve(DateRangePreset.custom, r));
        } else {
          onChanged(_resolve(picked));
        }
      },
    );
  }

  String _labelFor(DateRangePreset p) {
    switch (p) {
      case DateRangePreset.all:
        return 'All time';
      case DateRangePreset.today:
        return 'Today';
      case DateRangePreset.yesterday:
        return 'Yesterday';
      case DateRangePreset.last7Days:
        return 'Last 7 days';
      case DateRangePreset.last30Days:
        return 'Last 30 days';
      case DateRangePreset.thisMonth:
        return 'This month';
      case DateRangePreset.lastMonth:
        return 'Last month';
      case DateRangePreset.thisYear:
        return 'This year';
      case DateRangePreset.custom:
        return 'Custom range…';
    }
  }
}

// ════════════════════════════════════════════════════════════════════════
// FILTER BAR (the row that holds all the filter pills + a clear button)
// ════════════════════════════════════════════════════════════════════════
/// Horizontal row of filter widgets with an optional "active count" pill
/// and a "Clear all" ghost button.
class AppFilterBar extends StatelessWidget {
  const AppFilterBar({
    super.key,
    required this.filters,
    this.activeCount = 0,
    this.onClearAll,
  });

  final List<Widget> filters;

  /// Number of currently-applied filters (excluding "All"). When > 0 a
  /// "Clear all" button is shown.
  final int activeCount;
  final VoidCallback? onClearAll;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: DsSpacing.sm,
      runSpacing: DsSpacing.sm,
      children: [
        ...filters,
        if (activeCount > 0) ...[
          AppChip(
            label: '$activeCount active',
            tone: AppChipTone.gold,
            dense: true,
            showDot: false,
          ),
          AppButton.ghost(
            label: 'Clear filters',
            icon: Icons.close_rounded,
            size: AppButtonSize.sm,
            onPressed: onClearAll,
          ),
        ],
      ],
    );
  }
}
