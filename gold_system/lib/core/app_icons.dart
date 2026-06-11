import 'package:flutter/widgets.dart';

/// App-wide brand glyphs that aren't in Material Icons.
///
/// These are plain [IconData] pointing at the FontAwesome Brands font that the
/// `font_awesome_flutter` package bundles, so they render through the standard
/// [Icon] widget. We expose them as [IconData] (not the package's `FaIconData`)
/// so they flow through every component that types its icon field as
/// [IconData] — avoiding the v11 `FaIconData`/`IconData` type split.
class AppIcons {
  AppIcons._();

  /// WhatsApp brand glyph (FontAwesome Brands, U+F232).
  static const IconData whatsapp = IconData(
    0xf232,
    fontFamily: 'FontAwesomeBrands',
    fontPackage: 'font_awesome_flutter',
  );
}
