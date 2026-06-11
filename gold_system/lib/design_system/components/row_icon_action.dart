import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../tokens/tokens.dart';

/// Compact icon button used in the trailing actions column of [AppTable]
/// rows. Quiet at rest, brightens on hover; danger tone gets a softer
/// hover fill so destructive actions feel intentional.
class RowIconAction extends StatefulWidget {
  const RowIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.tone,
    this.isFontAwesome = false,
    this.size = 17,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? tone;
  final bool isFontAwesome;
  final double size;

  @override
  State<RowIconAction> createState() => _RowIconActionState();
}

class _RowIconActionState extends State<RowIconAction> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isDanger = widget.tone == DsColors.danger;
    final activeColor = widget.tone ?? DsColors.ink700;
    final restColor =
        widget.tone == null ? DsColors.textSecondary : widget.tone!;
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 32,
            height: 32,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              color: _hover
                  ? (isDanger ? DsColors.dangerSoft : DsColors.surface2)
                  : Colors.transparent,
              borderRadius: DsRadius.smR,
            ),
            alignment: Alignment.center,
            child: widget.isFontAwesome
                ? FaIcon(
                    widget.icon,
                    size: widget.size - 3,
                    color: _hover ? activeColor : restColor,
                  )
                : Icon(
                    widget.icon,
                    size: widget.size,
                    color: _hover ? activeColor : restColor,
                  ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Standard destructive confirmation dialog. Returns `true` if the user
/// confirmed. Use for delete actions across list screens.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String body,
  String cancelLabel = 'Cancel',
  String confirmLabel = 'Delete',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancelLabel),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: DsColors.danger,
            foregroundColor: DsColors.surface0,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
