import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/api_constants.dart';
import '../../core/platform_helper.dart';

/// Renders a jewellery item image regardless of where its path came from.
///
/// The app stores image paths two different ways:
///   • **Desktop** (offline-first) keeps a LOCAL absolute file path — the photo
///     lives on disk and is shown with [Image.file].
///   • **Mobile** (online-only) gets a SERVER-RELATIVE path from the API, e.g.
///     `uploads\users\6\items\2\123.jpg`. That has to be turned into a full
///     URL and shown with [Image.network].
///
/// The backend runs on Windows in places, so server paths can come back with
/// BACKSLASHES — invalid in a URL. [resolveUrl] normalises those to `/` so the
/// image actually loads. A missing path or a load failure falls back to a
/// neutral placeholder instead of throwing / showing a broken box.
class ItemImageView extends StatelessWidget {
  const ItemImageView({
    super.key,
    required this.imagePath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
  });

  final String? imagePath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;

  /// Build a fully-qualified, URL-safe image URL from a stored path.
  /// Returns `null` when there's nothing to show.
  static String? resolveUrl(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    final p = path.trim();
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    // Windows backslashes → forward slashes, then strip any leading slashes so
    // we don't produce a `//uploads` double slash against the base URL.
    final normalised = p.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
    return '${ApiConstants.baseImageUrl}/$normalised';
  }

  @override
  Widget build(BuildContext context) {
    final ph = placeholder ?? _placeholder();
    final path = imagePath?.trim() ?? '';
    if (path.isEmpty) return ph;

    // Already a full URL → straight to the network.
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return _network(path, ph);
    }

    // Desktop keeps photos on disk — show the local file when it's there.
    if (PlatformHelper.isDesktop) {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (context, error, stack) => ph,
        );
      }
    }

    // Otherwise it's a server-relative path → resolve + load over the network.
    final url = resolveUrl(path);
    if (url == null) return ph;
    return _network(url, ph);
  }

  Widget _network(String url, Widget ph) {
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (context, error, stack) => ph,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          width: width,
          height: height,
          color: const Color(0xFFF1F1F1),
          alignment: Alignment.center,
          child: const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
    );
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFF1F1F1),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_outlined,
        color: Color(0xFFBDBDBD),
      ),
    );
  }
}
