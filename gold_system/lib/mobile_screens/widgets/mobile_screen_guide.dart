import 'package:flutter/material.dart';

import '../../design_system/components/components.dart';
import '../../design_system/components/screen_guide.dart';
import '../../design_system/tokens/tokens.dart';
import 'mobile_kit.dart';

/// Mobile equivalent of desktop `ScreenGuide`. Pass a `ScreenGuide`
/// instance — the same English + Urdu content is reused, just rendered
/// as a bottom sheet that suits a phone screen.
class MobileScreenGuide extends StatelessWidget {
  const MobileScreenGuide({super.key, required this.guide});
  final ScreenGuide guide;

  /// Convenience action that fits a `MobileScaffold` `actions:` slot.
  static Widget actionFor(BuildContext context, ScreenGuide guide) {
    return MobileAppBarAction(
      icon: Icons.help_outline_rounded,
      tooltip: 'How to use',
      onTap: () => show(context, guide),
    );
  }

  static Future<void> show(BuildContext context, ScreenGuide guide) {
    return MobileSheetShell.show<void>(
      context,
      builder: (_) => MobileScreenGuide(guide: guide),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MobileSheetShell(
      icon: guide.icon,
      title: guide.title,
      subtitle: guide.titleUrdu,
      onSecondary: () => Navigator.pop(context),
      secondaryLabel: 'Close',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Section(
            label: 'How to use',
            bullets: guide.bullets,
          ),
          const SizedBox(height: DsSpacing.lg),
          _Section(
            label: 'استعمال کا طریقہ',
            bullets: guide.bulletsUrdu,
            rtl: true,
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.label,
    required this.bullets,
    this.rtl = false,
  });

  final String label;
  final List<String> bullets;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label.toUpperCase(),
            style: DsType.label(color: DsColors.textSecondary)
                .copyWith(letterSpacing: 1.4),
          ),
          const SizedBox(height: DsSpacing.sm),
          ...bullets.map(
            (b) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: DsColors.gold500,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: DsSpacing.sm),
                  Expanded(
                    child: Text(b, style: DsType.body()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
