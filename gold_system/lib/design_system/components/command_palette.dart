import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/tokens.dart';

/// A single command in the [CommandPalette].
class CommandItem {
  const CommandItem({
    required this.id,
    required this.title,
    required this.icon,
    required this.onRun,
    this.subtitle,
    this.group,
    this.keywords = const [],
    this.shortcut,
    this.isPrimary = false,
  });

  /// Unique key used for stable selection.
  final String id;

  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback onRun;

  /// Section label shown above the first item in a run of items that share
  /// the same group. e.g. "Navigation", "Create", "Account".
  final String? group;

  /// Extra fuzzy-match strings — synonyms, abbreviations.
  final List<String> keywords;

  /// Optional shortcut hint displayed on the right (e.g. "⌘N").
  final String? shortcut;

  /// Highlights the row with a gold tint (used for "New Sale").
  final bool isPrimary;
}

/// Modern Atelier command palette. Opens as a centered overlay with a
/// search input and a fuzzy-filtered, keyboard-navigable list of commands.
///
/// Call [CommandPalette.show] from anywhere with a list of commands —
/// the palette manages its own state, focus, and dismissal.
class CommandPalette extends StatefulWidget {
  const CommandPalette._({required this.commands});

  final List<CommandItem> commands;

  /// Opens the palette as a [showGeneralDialog] overlay.
  static Future<void> show(
    BuildContext context, {
    required List<CommandItem> commands,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierLabel: 'Command palette',
      barrierDismissible: true,
      barrierColor: DsColors.scrim,
      transitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (ctx, _, _) =>
          CommandPalette._(commands: commands),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: Transform.translate(
            offset: Offset(0, (1 - curved.value) * -8),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<CommandPalette> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _scrollController = ScrollController();
  String _query = '';
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _query = _searchController.text;
        _selectedIndex = 0;
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<CommandItem> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.commands;
    return widget.commands.where((c) {
      bool matches(String s) => s.toLowerCase().contains(q);
      if (matches(c.title)) return true;
      if (c.subtitle != null && matches(c.subtitle!)) return true;
      if (c.group != null && matches(c.group!)) return true;
      for (final k in c.keywords) {
        if (matches(k)) return true;
      }
      return false;
    }).toList();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final filtered = _filtered;
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() {
        _selectedIndex =
            filtered.isEmpty ? 0 : (_selectedIndex + 1) % filtered.length;
      });
      _ensureVisible();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() {
        _selectedIndex = filtered.isEmpty
            ? 0
            : (_selectedIndex - 1 + filtered.length) % filtered.length;
      });
      _ensureVisible();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (filtered.isNotEmpty &&
          _selectedIndex >= 0 &&
          _selectedIndex < filtered.length) {
        _run(filtered[_selectedIndex]);
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _ensureVisible() {
    // Approximate by jumping — each row is ~48px tall, with section labels
    // ~28px above some rows. Good enough for keyboard nav.
    if (!_scrollController.hasClients) return;
    final target = (_selectedIndex * 48.0).clamp(
      0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target.toDouble(),
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOutCubic,
    );
  }

  void _run(CommandItem item) {
    Navigator.of(context).pop();
    // Defer to next frame so the palette is fully dismissed before the
    // command's side effects (which often open another dialog).
    WidgetsBinding.instance.addPostFrameCallback((_) => item.onRun());
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
          child: Material(
            color: Colors.transparent,
            child: Focus(
              autofocus: true,
              onKeyEvent: _onKey,
              child: Container(
                decoration: BoxDecoration(
                  color: DsColors.surface0,
                  borderRadius: DsRadius.xlR,
                  border: Border.all(color: DsColors.border, width: 1),
                  boxShadow: DsElevation.modal,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildSearchRow(),
                    const Divider(height: 1, color: DsColors.divider),
                    Flexible(
                      child: filtered.isEmpty
                          ? _buildEmpty()
                          : _buildList(filtered),
                    ),
                    _buildFooter(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchRow() {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 18, color: DsColors.ink400),
          const SizedBox(width: DsSpacing.md),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocus,
              decoration: InputDecoration(
                hintText: 'Jump to a screen or run a quick action…',
                hintStyle: DsType.body(color: DsColors.textDisabled),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                fillColor: Colors.transparent,
                filled: false,
                contentPadding: EdgeInsets.zero,
                isDense: true,
              ),
              style: DsType.bodyLarge(),
              cursorColor: DsColors.gold600,
            ),
          ),
          _KeyHint(text: 'esc', onTap: () => Navigator.of(context).maybePop()),
        ],
      ),
    );
  }

  Widget _buildList(List<CommandItem> items) {
    String? lastGroup;
    final widgets = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (item.group != null && item.group != lastGroup) {
        widgets.add(Padding(
          padding: const EdgeInsets.fromLTRB(
            DsSpacing.lg,
            DsSpacing.md,
            DsSpacing.lg,
            DsSpacing.xs,
          ),
          child: Text(
            item.group!.toUpperCase(),
            style: DsType.label(color: DsColors.textSecondary),
          ),
        ));
        lastGroup = item.group;
      }
      widgets.add(_CommandRow(
        item: item,
        selected: i == _selectedIndex,
        onHover: () => setState(() => _selectedIndex = i),
        onTap: () => _run(item),
      ));
    }
    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: DsSpacing.sm),
      children: widgets,
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.all(DsSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: DsColors.surface2,
              borderRadius: DsRadius.lgR,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.search_off_rounded,
              size: 22,
              color: DsColors.textSecondary,
            ),
          ),
          const SizedBox(height: DsSpacing.md),
          Text('No matches', style: DsType.bodyStrong()),
          const SizedBox(height: 2),
          Text(
            'Try a different keyword.',
            style: DsType.small(color: DsColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: DsSpacing.lg),
      decoration: const BoxDecoration(
        color: DsColors.surface1,
        border: Border(
          top: BorderSide(color: DsColors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          _hint('↑↓', 'navigate'),
          const SizedBox(width: DsSpacing.lg),
          _hint('↵', 'select'),
          const SizedBox(width: DsSpacing.lg),
          _hint('esc', 'dismiss'),
          const Spacer(),
          Text(
            'Command palette',
            style: DsType.small(color: DsColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _hint(String key, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(
            color: DsColors.surface0,
            border: Border.all(color: DsColors.border, width: 1),
            borderRadius: const BorderRadius.all(Radius.circular(4)),
          ),
          child: Text(
            key,
            style: DsType.small(color: DsColors.textSecondary)
                .copyWith(fontSize: 10),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: DsType.small(color: DsColors.textSecondary),
        ),
      ],
    );
  }
}

class _KeyHint extends StatelessWidget {
  const _KeyHint({required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: DsColors.surface1,
        borderRadius: const BorderRadius.all(Radius.circular(5)),
        border: Border.all(color: DsColors.border, width: 1),
      ),
      child: Text(
        text,
        style: DsType.small(color: DsColors.textSecondary)
            .copyWith(fontSize: 11),
      ),
    );
    if (onTap == null) return pill;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: pill),
    );
  }
}

class _CommandRow extends StatelessWidget {
  const _CommandRow({
    required this.item,
    required this.selected,
    required this.onHover,
    required this.onTap,
  });

  final CommandItem item;
  final bool selected;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color bg = selected
        ? (item.isPrimary ? DsColors.gold50 : DsColors.surface2)
        : Colors.transparent;
    final Color iconBg = item.isPrimary ? DsColors.gold100 : DsColors.surface2;
    final Color iconFg = item.isPrimary ? DsColors.gold700 : DsColors.ink600;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: DsSpacing.sm),
          padding: const EdgeInsets.symmetric(
            horizontal: DsSpacing.sm,
            vertical: DsSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: DsRadius.mdR,
            border: selected
                ? Border.all(color: DsColors.gold300, width: 1)
                : Border.all(color: Colors.transparent, width: 1),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: DsRadius.smR,
                ),
                alignment: Alignment.center,
                child: Icon(item.icon, size: 16, color: iconFg),
              ),
              const SizedBox(width: DsSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.title,
                      style: DsType.bodyStrong(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        item.subtitle!,
                        style: DsType.small(color: DsColors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (item.shortcut != null) ...[
                const SizedBox(width: DsSpacing.md),
                Text(
                  item.shortcut!,
                  style: DsType.small(color: DsColors.textSecondary),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
