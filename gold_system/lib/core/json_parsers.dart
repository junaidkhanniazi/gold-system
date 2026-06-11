/// Safe primitive parsers for JSON payloads.
///
/// The backend serializes numeric columns as strings in many endpoints
/// (e.g. MySQL DECIMAL → `"722732.00"`). Calling `.toDouble()` directly
/// on a `String` throws `NoSuchMethodError`, so every model `fromJson`
/// must funnel through these helpers.
library;

import 'dart:convert';

/// Decode an HTTP response body without throwing. A non-JSON body (e.g. an
/// HTML 5xx error page or empty body) returns an empty map instead of a
/// `FormatException` that would crash the caller (audit SYNC-09 / H4). Callers
/// then see `result['success']` as null rather than the app blowing up.
dynamic safeJson(String? body) {
  if (body == null || body.isEmpty) return <String, dynamic>{};
  try {
    return jsonDecode(body);
  } catch (_) {
    return <String, dynamic>{};
  }
}

/// Parse any JSON value into a `double`. Accepts `num`, numeric strings
/// (with or without thousands separators / currency prefix), `bool`, or
/// `null`. Returns [fallback] for anything unparseable.
double parseDouble(dynamic value, {double fallback = 0}) {
  if (value == null) return fallback;
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is num) return value.toDouble();
  if (value is bool) return value ? 1 : 0;
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return fallback;
    // Strip common formatting artifacts: thousands sep, currency, spaces.
    final cleaned =
        trimmed.replaceAll(RegExp(r'[^\d\.\-Ee]'), '');
    if (cleaned.isEmpty) return fallback;
    return double.tryParse(cleaned) ?? fallback;
  }
  return fallback;
}

/// Parse any JSON value into an `int`. Accepts `num`, integer-looking
/// strings, `bool`, or `null`. Floating values are truncated.
int parseInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is double) return value.toInt();
  if (value is num) return value.toInt();
  if (value is bool) return value ? 1 : 0;
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return fallback;
    final cleaned = trimmed.replaceAll(RegExp(r'[^\d\-]'), '');
    if (cleaned.isEmpty) return fallback;
    return int.tryParse(cleaned) ??
        double.tryParse(trimmed)?.toInt() ??
        fallback;
  }
  return fallback;
}

/// Parse any JSON value into a nullable `int`. Returns `null` only when
/// the value is `null` / empty / unparseable — useful for FK columns.
int? parseIntOrNull(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is double) return value.toInt();
  if (value is num) return value.toInt();
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final cleaned = trimmed.replaceAll(RegExp(r'[^\d\-]'), '');
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned) ??
        double.tryParse(trimmed)?.toInt();
  }
  return null;
}

/// Parse any JSON value into a nullable `double`. Returns `null` only
/// when the input is `null` / empty / unparseable.
double? parseDoubleOrNull(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is num) return value.toDouble();
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final cleaned = trimmed.replaceAll(RegExp(r'[^\d\.\-Ee]'), '');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }
  return null;
}

/// Parse any JSON value into a `bool`. Accepts `bool`, `num` (non-zero
/// is true), or strings like `"true"` / `"1"` / `"yes"`.
bool parseBool(dynamic value, {bool fallback = false}) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final s = value.trim().toLowerCase();
    if (s.isEmpty) return fallback;
    if (['true', '1', 'yes', 'y', 't'].contains(s)) return true;
    if (['false', '0', 'no', 'n', 'f'].contains(s)) return false;
  }
  return fallback;
}

/// Parse any JSON value into a `String?`. Coerces non-string scalars to
/// their `toString()` representation; trims and returns `null` for
/// empty / null inputs.
String? parseString(dynamic value) {
  if (value == null) return null;
  if (value is String) {
    final t = value.trim();
    return t.isEmpty ? null : t;
  }
  return value.toString();
}
