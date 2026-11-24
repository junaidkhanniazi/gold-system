import 'package:flutter/material.dart';

import '../design_system/tokens/tokens.dart';

/// App-wide [ScaffoldMessenger] that restyles plain-text snackbars so they
/// are hard to miss: red with an error icon for failures, green with a tick
/// otherwise, larger text, and longer on screen. Snackbars that already set
/// their own colour or use custom content are shown unchanged.
class AppScaffoldMessenger extends ScaffoldMessenger {
  const AppScaffoldMessenger({super.key, required super.child});

  @override
  ScaffoldMessengerState createState() => _AppScaffoldMessengerState();
}

class _AppScaffoldMessengerState extends ScaffoldMessengerState {
  static final _error = RegExp(
    r'fail|error|invalid|cannot|can.t|could not|denied|refused|already|'
    r'required|not found|unable|wrong|missing|expired|is used by|'
    r'not allowed|use digits|valid ',
    caseSensitive: false,
  );

  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    final content = snackBar.content;
    if (snackBar.backgroundColor != null || content is! Text) {
      return super.showSnackBar(snackBar,
          snackBarAnimationStyle: snackBarAnimationStyle);
    }
    final text = content.data ?? '';
    final isError = _error.hasMatch(text);
    return super.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: DsSpacing.md),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isError ? DsColors.danger : DsColors.success,
        duration: isError
            ? const Duration(seconds: 6)
            : const Duration(seconds: 4),
        action: snackBar.action,
        showCloseIcon: isError,
        closeIconColor: Colors.white,
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      snackBarAnimationStyle: snackBarAnimationStyle,
    );
  }
}
