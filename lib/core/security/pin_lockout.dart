import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

/// Persistent wrong-PIN counter with escalating lockout, per signer name.
///
/// After [maxAttempts] consecutive failures the signer is locked for
/// [baseLock]; every further failure doubles the lock, capped at [maxLock].
/// A successful PIN clears the counter.
class PinLockoutStore {
  PinLockoutStore({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const String storageKey = 'ptw.pinlock';
  static const int maxAttempts = 5;
  static const Duration baseLock = Duration(minutes: 5);
  static const Duration maxLock = Duration(hours: 1);

  final DateTime Function() _clock;

  static String _key(String name) => name.trim().toLowerCase();

  Future<Map<String, dynamic>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : {};
    } on FormatException {
      return {};
    }
  }

  Future<void> _write(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(data));
  }

  /// Remaining lock time for [name], or null when the signer may try a PIN.
  Future<Duration?> lockedFor(String name) async {
    final entry = (await _read())[_key(name)];
    if (entry is! Map) return null;
    final until = (entry['u'] as num?)?.toInt() ?? 0;
    final remaining = until - _clock().millisecondsSinceEpoch;
    return remaining > 0 ? Duration(milliseconds: remaining) : null;
  }

  /// Records a wrong PIN; returns the new lock duration if one was applied.
  Future<Duration?> recordFailure(String name) async {
    final data = await _read();
    final k = _key(name);
    final entry = data[k] is Map ? Map<String, dynamic>.from(data[k] as Map) : <String, dynamic>{};
    final failures = ((entry['f'] as num?)?.toInt() ?? 0) + 1;
    Duration? lock;
    if (failures >= maxAttempts) {
      final factor = math.pow(2, failures - maxAttempts).toInt();
      final ms = math.min(baseLock.inMilliseconds * factor, maxLock.inMilliseconds);
      lock = Duration(milliseconds: ms);
      entry['u'] = _clock().millisecondsSinceEpoch + ms;
    }
    entry['f'] = failures;
    data[k] = entry;
    await _write(data);
    return lock;
  }

  /// Attempts left before the next lock (0 when already at/over the limit).
  Future<int> attemptsLeft(String name) async {
    final entry = (await _read())[_key(name)];
    final failures = entry is Map ? ((entry['f'] as num?)?.toInt() ?? 0) : 0;
    return math.max(0, maxAttempts - failures);
  }

  Future<void> recordSuccess(String name) async {
    final data = await _read();
    if (data.remove(_key(name)) != null) await _write(data);
  }
}
