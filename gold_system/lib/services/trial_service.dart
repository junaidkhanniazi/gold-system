import 'package:shared_preferences/shared_preferences.dart';

/// Persists the owner's 3-day (72-hour) free-trial deadline locally so the
/// countdown and auto-logout survive app restarts — including offline desktop,
/// where login is served from the local SQLite copy and never reaches the
/// server. One owner per device, so a single SharedPreferences key suffices.
///
/// The value is the server-issued `trialEndsAt` (UTC ISO-8601). All comparisons
/// go through Dart [DateTime], which compares absolute instants, so a UTC
/// deadline vs a local `DateTime.now()` is timezone-correct.
class TrialService {
  static const String _key = 'trial_ends_at';

  /// Monotonic "highest device time ever seen" — the anti clock-rollback
  /// guard. If the device clock is later found to be *behind* this value
  /// (beyond a small tolerance) we know someone wound the clock back to
  /// stretch their trial, and we stop trusting the local deadline.
  static const String _hwKey = 'trial_clock_highwater';

  /// Allow small legitimate backwards jumps (NTP correction, DST, timezone)
  /// before flagging tampering.
  static const Duration rollbackTolerance = Duration(minutes: 5);

  static Future<void> saveHighWater(DateTime t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_hwKey, t.toIso8601String());
  }

  static Future<DateTime?> loadHighWater() async {
    final prefs = await SharedPreferences.getInstance();
    return parse(prefs.getString(_hwKey));
  }

  static Future<void> clearHighWater() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_hwKey);
  }

  /// Store (or clear, when [trialEndsAt] is null) the trial deadline.
  static Future<void> save(DateTime? trialEndsAt) async {
    final prefs = await SharedPreferences.getInstance();
    if (trialEndsAt == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, trialEndsAt.toIso8601String());
    }
  }

  /// Parse a server `trialEndsAt` field (ISO string or null) and persist it.
  static Future<DateTime?> saveFromServer(dynamic raw) async {
    final parsed = parse(raw);
    await save(parsed);
    return parsed;
  }

  static Future<DateTime?> load() async {
    final prefs = await SharedPreferences.getInstance();
    return parse(prefs.getString(_key));
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Tolerant parse for whatever the server/prefs hand us.
  static DateTime? parse(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    final s = raw.toString();
    if (s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  static bool isActive(DateTime? trialEndsAt) =>
      trialEndsAt != null && trialEndsAt.isAfter(DateTime.now());

  /// Remaining trial time, never negative. [Duration.zero] when expired/unset.
  static Duration remaining(DateTime? trialEndsAt) {
    if (trialEndsAt == null) return Duration.zero;
    final d = trialEndsAt.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }
}
