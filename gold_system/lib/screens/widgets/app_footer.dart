import 'package:flutter/material.dart';

import '../../design_system/tokens/tokens.dart';

/// Modern Atelier footer. Forms the bottom of the continuous ink900 frame
/// that wraps the shell (header + sidebar + footer all share the same
/// surface so the workspace feels like a single piece).
///
/// Content preserved 1-to-1 from the legacy footer — same copyright text,
/// phone numbers, email, address. Visual treatment switched to design
/// tokens: muted gold icons, calm onInk text colors, hairline divider.
class AppFooter extends StatelessWidget {
  const AppFooter({super.key});

  static const String _copyright = '© 2026 GOFTECH';
  static const String _phone1 = '+92 335 5265622';
  static const String _phone2 = '+92 339 4683250';
  static const String _email = 'info@goftechsolutions.com';
  static const String _address =
      'F-2, Second Floor, Near Mini Minor, Sector C PWD';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DsSpacing.xxl,
        vertical: DsSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: DsColors.ink900,
        border: Border(
          top: BorderSide(color: DsColors.onInkDivider, width: 1),
        ),
      ),
      child: Row(
        children: [
          Text(
            _copyright,
            style: DsType.smallStrong(color: DsColors.onInkMedium),
          ),
          const SizedBox(width: DsSpacing.md),
          Container(
            width: 1,
            height: 14,
            color: DsColors.onInkDivider,
          ),
          const SizedBox(width: DsSpacing.md),
          Text(
            'Powered by GOFTECH',
            style: DsType.small(color: DsColors.onInkLow),
          ),
          const Spacer(),
          _InfoItem(
            icon: Icons.call_outlined,
            children: [
              Text(_phone1, style: DsType.small(color: DsColors.onInkMedium)),
              const SizedBox(width: DsSpacing.sm),
              Container(width: 3, height: 3, decoration: const BoxDecoration(
                color: DsColors.onInkLow, shape: BoxShape.circle,
              )),
              const SizedBox(width: DsSpacing.sm),
              Text(_phone2, style: DsType.small(color: DsColors.onInkMedium)),
            ],
          ),
          const SizedBox(width: DsSpacing.xl),
          _InfoItem(
            icon: Icons.alternate_email_rounded,
            children: [
              Text(_email, style: DsType.small(color: DsColors.onInkMedium)),
            ],
          ),
          const SizedBox(width: DsSpacing.xl),
          _InfoItem(
            icon: Icons.place_outlined,
            children: [
              Text(_address, style: DsType.small(color: DsColors.onInkMedium)),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({required this.icon, required this.children});
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: DsColors.gold400),
        const SizedBox(width: DsSpacing.sm),
        ...children,
      ],
    );
  }
}
