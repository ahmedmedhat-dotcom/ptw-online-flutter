import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One recorded error: what happened, where, who was acting, and when.
class ErrorLogEntry {
  const ErrorLogEntry({
    required this.timestamp,
    required this.source,
    required this.message,
    this.actor = '',
    this.stack = '',
  });

  final int timestamp;
  final String source;
  final String message;
  final String actor;
  final String stack;

  Map<String, dynamic> toJson() => {
        't': timestamp,
        's': source,
        'm': message,
        if (actor.isNotEmpty) 'a': actor,
        if (stack.isNotEmpty) 'st': stack,
      };

  factory ErrorLogEntry.fromJson(Map<String, dynamic> j) => ErrorLogEntry(
        timestamp: (j['t'] as num?)?.toInt() ?? 0,
        source: (j['s'] ?? '').toString(),
        message: (j['m'] ?? '').toString(),
        actor: (j['a'] ?? '').toString(),
        stack: (j['st'] ?? '').toString(),
      );
}

/// Device-local structured error log (ring buffer in SharedPreferences).
///
/// Errors are never shown raw to users; they land here with context and can be
/// exported with the JSON backup. A remote sink (Sentry / Crashlytics) can be
/// attached through [remoteSink] once a project account exists.
abstract final class ErrorLog {
  static const String storageKey = 'ptw.errors';
  static const int maxEntries = 200;
  static const int _maxStackChars = 2000;

  /// Current actor ("ROLE · Name"); set by the app controller.
  static String actor = '';

  /// Optional forwarder to a remote crash-reporting service.
  static void Function(ErrorLogEntry entry)? remoteSink;

  static final List<ErrorLogEntry> _pending = [];
  static bool _flushing = false;

  static void record(String source, Object error, [StackTrace? stack]) {
    final stackText = (stack ?? '').toString();
    final entry = ErrorLogEntry(
      timestamp: DateTime.now().millisecondsSinceEpoch,
      source: source,
      message: error.toString(),
      actor: actor,
      stack: stackText.length > _maxStackChars
          ? stackText.substring(0, _maxStackChars)
          : stackText,
    );
    debugPrint('[PTW][$source] ${entry.message}');
    try {
      remoteSink?.call(entry);
    } catch (_) {
      // A failing remote sink must never crash the app.
    }
    _pending.add(entry);
    _flush();
  }

  static Future<void> _flush() async {
    if (_flushing) return;
    _flushing = true;
    try {
      while (_pending.isNotEmpty) {
        final batch = List<ErrorLogEntry>.from(_pending);
        _pending.clear();
        final prefs = await SharedPreferences.getInstance();
        final all = [..._decode(prefs.getString(storageKey)), ...batch];
        final trimmed = all.length > maxEntries
            ? all.sublist(all.length - maxEntries)
            : all;
        await prefs.setString(
          storageKey,
          jsonEncode(trimmed.map((e) => e.toJson()).toList()),
        );
      }
    } catch (e) {
      debugPrint('[PTW][ErrorLog] could not persist: $e');
    } finally {
      _flushing = false;
    }
  }

  static List<ErrorLogEntry> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(ErrorLogEntry.fromJson)
          .toList();
    } on FormatException {
      return [];
    }
  }

  static Future<List<ErrorLogEntry>> entries() async {
    await _flush();
    final prefs = await SharedPreferences.getInstance();
    return _decode(prefs.getString(storageKey));
  }
}
