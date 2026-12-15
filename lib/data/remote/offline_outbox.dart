import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/ptw_config.dart';
import '../../core/logging/error_log.dart';
import '../models/permit_models.dart';

/// A change saved on the device while the server could not be reached.
/// One entry per permit: later offline changes to the same permit replace the
/// snapshot but keep the server version they started from, so the server sees
/// one diff and still rejects it if someone else changed the permit meanwhile.
class OutboxEntry {
  const OutboxEntry({
    required this.permit,
    required this.baseVersion,
    required this.role,
    required this.userId,
    required this.savedAt,
    this.refusal,
  });

  final Permit permit;

  /// Account that made the change; only that account sends it.
  final String userId;
  final int? baseVersion;
  final PtwRole role;
  final int savedAt;

  /// Set when the server refused the change; kept so the user can see it.
  final String? refusal;

  OutboxEntry refused(String why) => OutboxEntry(
        permit: permit,
        baseVersion: baseVersion,
        role: role,
        userId: userId,
        savedAt: savedAt,
        refusal: why,
      );

  Map<String, dynamic> toJson() => {
        'permit': permit.toJson(),
        'baseVersion': baseVersion,
        'role': role.code,
        'userId': userId,
        'savedAt': savedAt,
        if (refusal != null) 'refusal': refusal,
      };

  static OutboxEntry fromJson(Map<String, dynamic> j) => OutboxEntry(
        permit: Permit.fromJson(Map<String, dynamic>.from(j['permit'] as Map)),
        baseVersion: (j['baseVersion'] as num?)?.toInt(),
        role: PtwRole.fromCode(j['role'] as String?),
        userId: (j['userId'] ?? '').toString(),
        savedAt: (j['savedAt'] as num?)?.toInt() ?? 0,
        refusal: j['refusal'] as String?,
      );
}

/// Device-side queue for book-in / book-out actions made without a
/// connection (server mode only). Approvals, issue, closure etc. are never
/// queued: they must reach the server at the moment they are made.
class OfflineOutbox {
  static const String key = 'ptw.outbox';

  Future<List<OutboxEntry>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          OutboxEntry.fromJson(Map<String, dynamic>.from(e as Map)),
      ];
    } catch (e, st) {
      // Never drop queued field records silently: keep the raw copy.
      ErrorLog.record('outbox.load', e, st);
      await prefs.setString(
          '$key.corrupt.${DateTime.now().millisecondsSinceEpoch}', raw);
      await prefs.remove(key);
      return [];
    }
  }

  Future<void> save(List<OutboxEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    if (entries.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(
          key, jsonEncode([for (final e in entries) e.toJson()]));
    }
  }
}
