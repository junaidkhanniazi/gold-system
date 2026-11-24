import 'package:flutter/material.dart';

import '../tokens/tokens.dart';
import 'empty_state.dart';
import 'loading_skeleton.dart';

/// A column definition for [AppTable].
///
/// `cell` receives the row data and must return the cell content widget.
/// `sortBy` (optional) makes the column sortable by returning a Comparable
/// value extracted from the row. `width` is a fixed pixel width — when
/// omitted, the column uses `flex` to share remaining space.
class AppTableColumn<T> {
  const AppTableColumn({
    required this.label,
    required this.cell,
    this.sortBy,
    this.width,
    this.flex = 1,
    this.align = TextAlign.left,
    this.numeric = false,
  });

  final String label;
  final Widget Function(T row) cell;
  final Comparable Function(T row)? sortBy;
  final double? width;
  final int flex;
  final TextAlign align;

  /// Right-aligns the header and renders the cell content in mono if you
  /// pass numbers. Currently only affects header alignment + cell row
  /// crossAxis — the cell builder itself controls its own text style.
  final bool numeric;
}

enum AppTableDensity { comfortable, compact }

/// The Modern Atelier list-screen table. Replaces raw `DataTable` usages.
///
/// Features built in:
///   • Sticky header (header stays put while body scrolls).
///   • Optional sortable columns (click header to toggle asc/desc).
///   • Row hover tint + optional `onRowTap`.
///   • Optional left-edge accent strip per row via [rowAccent].
///   • Empty + loading states baked in.
///   • Integrated pagination footer with page-size selector.
///
/// Does NOT manage filtering / search — pass already-filtered `rows`.
class AppTable<T> extends StatefulWidget {
  const AppTable({
    super.key,
    required this.rows,
    required this.columns,
    this.isLoading = false,
    this.emptyState,
    this.pageSize = 10,
    this.availablePageSizes = const [10, 25, 50, 100],
    this.onRowTap,
    this.rowAccent,
    this.initialSortColumn,
    this.initialSortAsc = true,
    this.density = AppTableDensity.comfortable,
    this.allowDensityToggle = true,
    this.skeletonRowCount = 8,
  });

  final List<T> rows;
  final List<AppTableColumn<T>> columns;
  final bool isLoading;
  final Widget? emptyState;
  final int pageSize;
  final List<int> availablePageSizes;
  final void Function(T row)? onRowTap;

  /// Returns a non-null Color to render a 3px left bar on a row. Used for
  /// surfacing per-row status (e.g. unsynced rows get a gold/warning bar).
  final Color? Function(T row)? rowAccent;

  /// Index of column to sort by initially. Must be a sortable column.
  final int? initialSortColumn;
  final bool initialSortAsc;

  final AppTableDensity density;
  final bool allowDensityToggle;
  final int skeletonRowCount;

  @override
  State<AppTable<T>> createState() => _AppTableState<T>();
}

class _AppTableState<T> extends State<AppTable<T>> {
  int _currentPage = 0;
  late int _pageSize;
  int? _sortColumn;
  late bool _sortAsc;
  late AppTableDensity _density;

  @override
  void initState() {
    super.initState();
    _pageSize = widget.pageSize;
    _sortColumn = widget.initialSortColumn;
    _sortAsc = widget.initialSortAsc;
    _density = widget.density;
  }

  @override
  void didUpdateWidget(covariant AppTable<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If row count shrank below current page, snap back.
    final total = widget.rows.length;
    final maxPage = (total == 0 ? 0 : ((total - 1) ~/ _pageSize));
    if (_currentPage > maxPage) _currentPage = maxPage;
  }

  List<T> get _sortedRows {
    final list = List<T>.from(widget.rows);
    final colIdx = _sortColumn;
    if (colIdx == null) return list;
    final col = widget.columns[colIdx];
    final sortBy = col.sortBy;
    if (sortBy == null) return list;
    list.sort((a, b) {
      final av = sortBy(a);
      final bv = sortBy(b);
      final cmp = Comparable.compare(av, bv);
      return _sortAsc ? cmp : -cmp;
    });
    return list;
  }

  double get _rowHeight =>
      _density == AppTableDensity.compact ? 44 : 56;

  EdgeInsets get _cellPadding => EdgeInsets.symmetric(
        horizontal: DsSpacing.lg,
        vertical: _density == AppTableDensity.compact
            ? DsSpacing.sm
            : DsSpacing.md,
      );

  @override
  Widget build(BuildContext context) {
    final sorted = _sortedRows;
    final totalRows = sorted.length;
    final totalPages =
        totalRows == 0 ? 1 : ((totalRows - 1) ~/ _pageSize) + 1;
    final startIndex = _currentPage * _pageSize;
    final endIndex = (startIndex + _pageSize > totalRows)
        ? totalRows
        : startIndex + _pageSize;
    final pageRows = (startIndex < totalRows)
        ? sorted.sublist(startIndex, endIndex)
        : <T>[];

    return Container(
      decoration: BoxDecoration(
        color: DsColors.surface0,
        borderRadius: DsRadius.lgR,
        border: Border.all(color: DsColors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // List screens wrap AppTable in Expanded (bounded). Shrink-wrap
          // + Flexible used to size the body to all rows and overflow the
          // Column by hundreds of pixels — Expanded + scroll instead.
          final bounded = constraints.hasBoundedHeight;

          Widget body;
          if (widget.isLoading) {
            body = _buildSkeletonBody();
          } else if (totalRows == 0) {
            body = _buildEmptyBody();
          } else {
            body = _buildBody(pageRows, shrinkWrap: !bounded);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              if (bounded) Expanded(child: body) else body,
              if (totalRows > 0 || !widget.isLoading)
                _buildFooter(
                  totalRows: totalRows,
                  startIndex: startIndex,
                  endIndex: endIndex,
                  totalPages: totalPages,
                ),
            ],
          );
        },
      ),
    );
  }

  // ── HEADER ────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      height: 44,
      decoration: const BoxDecoration(
        color: DsColors.surface2,
        border: Border(
          bottom: BorderSide(color: DsColors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Match the optional row accent strip width so cells stay aligned.
          if (widget.rowAccent != null)
            const SizedBox(width: 3),
          for (var i = 0; i < widget.columns.length; i++)
            _wrapColumn(
              column: widget.columns[i],
              child: _buildHeaderCell(i),
            ),
        ],
      ),
    );
  }

  Widget _buildHeaderCell(int index) {
    final col = widget.columns[index];
    final sortable = col.sortBy != null;
    final isSorted = _sortColumn == index;
    final align = col.align;

    final labelStyle = DsType.label(color: DsColors.textSecondary);

    final content = Row(
      mainAxisAlignment: align == TextAlign.right
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: [
        Flexible(
          // Scale a long label down instead of cutting it to "DISCO…".
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: align == TextAlign.right
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: Text(
              col.label.toUpperCase(),
              style: labelStyle,
              maxLines: 1,
              textAlign: align,
            ),
          ),
        ),
        if (sortable) ...[
          const SizedBox(width: 4),
          Icon(
            isSorted
                ? (_sortAsc
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded)
                : Icons.unfold_more_rounded,
            size: 12,
            color: isSorted ? DsColors.gold700 : DsColors.ink300,
          ),
        ],
      ],
    );

    final padded = Padding(padding: _cellPadding, child: content);
    if (!sortable) return padded;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => _onSort(index),
        child: padded,
      ),
    );
  }

  void _onSort(int index) {
    setState(() {
      if (_sortColumn == index) {
        _sortAsc = !_sortAsc;
      } else {
        _sortColumn = index;
        _sortAsc = true;
      }
      _currentPage = 0;
    });
  }

  // ── BODY ──────────────────────────────────────────────────────────
  Widget _buildBody(List<T> pageRows, {required bool shrinkWrap}) {
    return ListView.separated(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap
          ? const NeverScrollableScrollPhysics()
          : null,
      padding: EdgeInsets.zero,
      itemCount: pageRows.length,
      separatorBuilder: (_, _) => const Divider(
        height: 1,
        thickness: 1,
        color: DsColors.divider,
      ),
      itemBuilder: (context, i) => _buildRow(pageRows[i]),
    );
  }

  Widget _buildEmptyBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.x3l),
      child: widget.emptyState ??
          const EmptyState(
            icon: Icons.inbox_rounded,
            title: 'No data yet',
            body: 'Records you add will appear here.',
          ),
    );
  }

  Widget _buildSkeletonBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(DsSpacing.lg),
      child: SkeletonRows(
        rowCount: widget.skeletonRowCount,
        rowHeight: _density == AppTableDensity.compact ? 14 : 18,
      ),
    );
  }

  Widget _buildRow(T row) {
    return _AppTableRow<T>(
      row: row,
      columns: widget.columns,
      onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(row),
      accent: widget.rowAccent?.call(row),
      height: _rowHeight,
      cellPadding: _cellPadding,
    );
  }

  // ── FOOTER ────────────────────────────────────────────────────────
  Widget _buildFooter({
    required int totalRows,
    required int startIndex,
    required int endIndex,
    required int totalPages,
  }) {
    final pageText = totalRows == 0
        ? '0 results'
        : 'Showing ${startIndex + 1}–$endIndex of $totalRows';

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
      decoration: const BoxDecoration(
        color: DsColors.surface1,
        border: Border(
          top: BorderSide(color: DsColors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          Text(
            pageText,
            style: DsType.small(color: DsColors.textSecondary),
          ),
          const Spacer(),
          if (widget.allowDensityToggle) ...[
            _DensityToggle(
              value: _density,
              onChanged: (v) => setState(() => _density = v),
            ),
            const SizedBox(width: DsSpacing.lg),
            Container(width: 1, height: 18, color: DsColors.border),
            const SizedBox(width: DsSpacing.lg),
          ],
          _PageSizeSelector(
            value: _pageSize,
            options: widget.availablePageSizes,
            onChanged: (v) {
              setState(() {
                _pageSize = v;
                _currentPage = 0;
              });
            },
          ),
          const SizedBox(width: DsSpacing.lg),
          _PageNav(
            currentPage: _currentPage,
            totalPages: totalPages,
            onChange: (p) => setState(() => _currentPage = p),
          ),
        ],
      ),
    );
  }

  // ── LAYOUT HELPERS ────────────────────────────────────────────────
  Widget _wrapColumn({
    required AppTableColumn<T> column,
    required Widget child,
  }) {
    if (column.width != null) {
      return SizedBox(width: column.width, child: child);
    }
    return Expanded(flex: column.flex, child: child);
  }
}

// ════════════════════════════════════════════════════════════════════════
// ROW
// ════════════════════════════════════════════════════════════════════════
class _AppTableRow<T> extends StatefulWidget {
  const _AppTableRow({
    required this.row,
    required this.columns,
    required this.onTap,
    required this.accent,
    required this.height,
    required this.cellPadding,
  });

  final T row;
  final List<AppTableColumn<T>> columns;
  final VoidCallback? onTap;
  final Color? accent;
  final double height;
  final EdgeInsets cellPadding;

  @override
  State<_AppTableRow<T>> createState() => _AppTableRowState<T>();
}

class _AppTableRowState<T> extends State<_AppTableRow<T>> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isInteractive = widget.onTap != null;

    final rowContent = Container(
      constraints: BoxConstraints(minHeight: widget.height),
      color: _hover
          ? DsColors.surface2.withValues(alpha: .65)
          : DsColors.surface0,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (widget.accent != null)
            Container(width: 3, color: widget.accent),
          for (final col in widget.columns)
            _wrapColumn(
              column: col,
              child: Padding(
                padding: widget.cellPadding,
                child: Align(
                  alignment: col.align == TextAlign.right
                      ? Alignment.centerRight
                      : col.align == TextAlign.center
                          ? Alignment.center
                          : Alignment.centerLeft,
                  // Fixed-width cells (amounts, status, actions) shrink to
                  // fit rather than wrapping "Rs" onto its own line.
                  child: col.width != null
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: col.cell(widget.row),
                        )
                      : col.cell(widget.row),
                ),
              ),
            ),
          // If there is no accent strip, keep the right edge symmetric
          // with the missing left strip so column edges line up across
          // rows with mixed accents.
          if (widget.accent == null)
            // No-op padding — the cells already handle right padding.
            const SizedBox.shrink(),
        ],
      ),
    );

    if (!isInteractive) {
      return MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: rowContent,
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: rowContent,
      ),
    );
  }

  Widget _wrapColumn({
    required AppTableColumn<T> column,
    required Widget child,
  }) {
    if (column.width != null) {
      return SizedBox(width: column.width, child: child);
    }
    return Expanded(flex: column.flex, child: child);
  }
}

// ════════════════════════════════════════════════════════════════════════
// DENSITY TOGGLE
// ════════════════════════════════════════════════════════════════════════
class _DensityToggle extends StatelessWidget {
  const _DensityToggle({required this.value, required this.onChanged});

  final AppTableDensity value;
  final ValueChanged<AppTableDensity> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'DENSITY',
          style: DsType.label(color: DsColors.textSecondary),
        ),
        const SizedBox(width: DsSpacing.sm),
        _Pill(
          icon: Icons.density_medium_rounded,
          selected: value == AppTableDensity.comfortable,
          onTap: () => onChanged(AppTableDensity.comfortable),
          tooltip: 'Comfortable',
        ),
        const SizedBox(width: 2),
        _Pill(
          icon: Icons.density_small_rounded,
          selected: value == AppTableDensity.compact,
          onTap: () => onChanged(AppTableDensity.compact),
          tooltip: 'Compact',
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.tooltip,
  });
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 28,
            height: 24,
            decoration: BoxDecoration(
              color: selected ? DsColors.gold100 : Colors.transparent,
              borderRadius: DsRadius.smR,
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 14,
              color: selected ? DsColors.gold800 : DsColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// PAGE SIZE SELECTOR
// ════════════════════════════════════════════════════════════════════════
class _PageSizeSelector extends StatelessWidget {
  const _PageSizeSelector({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final int value;
  final List<int> options;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'ROWS',
          style: DsType.label(color: DsColors.textSecondary),
        ),
        const SizedBox(width: DsSpacing.sm),
        DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: value,
            isDense: true,
            borderRadius: DsRadius.mdR,
            style: DsType.smallStrong(),
            icon: const Icon(
              Icons.expand_more_rounded,
              size: 16,
              color: DsColors.textSecondary,
            ),
            items: [
              for (final o in options)
                DropdownMenuItem<int>(
                  value: o,
                  child: Text('$o'),
                ),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// PAGE NAV
// ════════════════════════════════════════════════════════════════════════
class _PageNav extends StatelessWidget {
  const _PageNav({
    required this.currentPage,
    required this.totalPages,
    required this.onChange,
  });

  final int currentPage;
  final int totalPages;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final atFirst = currentPage <= 0;
    final atLast = currentPage >= totalPages - 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _navBtn(
          icon: Icons.chevron_left_rounded,
          enabled: !atFirst,
          onTap: atFirst ? null : () => onChange(currentPage - 1),
        ),
        const SizedBox(width: DsSpacing.sm),
        Text(
          'Page ${currentPage + 1} of $totalPages',
          style: DsType.smallStrong(color: DsColors.textPrimary),
        ),
        const SizedBox(width: DsSpacing.sm),
        _navBtn(
          icon: Icons.chevron_right_rounded,
          enabled: !atLast,
          onTap: atLast ? null : () => onChange(currentPage + 1),
        ),
      ],
    );
  }

  Widget _navBtn({
    required IconData icon,
    required bool enabled,
    required VoidCallback? onTap,
  }) {
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: DsColors.surface0,
            borderRadius: DsRadius.smR,
            border: Border.all(color: DsColors.border, width: 1),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 16,
            color: enabled ? DsColors.ink700 : DsColors.ink300,
          ),
        ),
      ),
    );
  }
}
