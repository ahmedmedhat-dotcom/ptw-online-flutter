import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/logging/error_log.dart';
import '../models/permit_models.dart';
import '../seed/sample_permits.dart';
import 'permit_repository.dart';

/// Local device persistence matching the prototype's storage keys
/// (`ptw.v2`, `ptw.names`, `ptw.signs`) via SharedPreferences.
///
/// Permits are stored in a versioned envelope `{"schema": N, "permits": [...]}`.
/// The legacy bare-list format is migrated on read. Data that cannot be read
/// is copied to [keyCorrupt] and never overwritten silently.
class LocalPermitRepository implements PermitRepository {
  static const String keyPermits = 'ptw.v2';
  static const String keyNames = 'ptw.names';
  static const String keySigns = 'ptw.signs';
  static const String keyCorrupt = 'ptw.v2.corrupt';
  static const String keyBackup = 'ptw.v2.backup';

  /// Current permit storage schema. Bump and extend [_migrate] on change.
  static const int schemaVersion = 3;
  static const String backupFormat = 'alstom-ptw-backup';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  /// Browsers keep about 5 million characters per site in localStorage.
  /// Past this size the app warns, well before saves start to fail.
  static const int warnChars = 3500000;

  /// Size of the stored permits after the last load or save, in characters.
  int storedChars = 0;

  @override
  Future<List<Permit>> loadPermits() async {
    final prefs = await _prefs;
    final raw = prefs.getString(keyPermits);
    if (raw == null || raw.isEmpty) {
      // First run only: seed sample data.
      final seed = buildSamplePermits();
      await savePermits(seed);
      return seed;
    }
    storedChars = raw.length;
    try {
      return _decodePermits(jsonDecode(raw));
    } catch (e, st) {
      // Never overwrite an earlier preserved copy.
      final backupKey = prefs.containsKey(keyCorrupt)
          ? '$keyCorrupt.${DateTime.now().millisecondsSinceEpoch}'
          : keyCorrupt;
      await prefs.setString(backupKey, raw);
      ErrorLog.record('storage.loadPermits', e, st);
      throw PermitStoreCorrupt(backupKey, e);
    }
  }

  /// Accepts the legacy bare list (schema 2) or the versioned envelope.
  static List<Permit> _decodePermits(Object? decoded) {
    final List<dynamic> list;
    if (decoded is List) {
      list = decoded;
    } else if (decoded is Map<String, dynamic>) {
      final schema = (decoded['schema'] as num?)?.toInt() ?? 0;
      if (schema < 3 || schema > schemaVersion) {
        throw FormatException('Unsupported permit schema $schema');
      }
      final p = decoded['permits'];
      if (p is! List) throw const FormatException('Missing permits list');
      list = p;
    } else {
      throw const FormatException('Unexpected permit storage format');
    }
    return list.map((e) {
      if (e is! Map<String, dynamic>) {
        throw const FormatException('Permit entry is not an object');
      }
      return Permit.fromJson(e);
    }).toList();
  }

  static String _encodePermits(List<Permit> permits) => jsonEncode({
        'schema': schemaVersion,
        'permits': permits.map((p) => p.toJson()).toList(),
      });

  @override
  Future<void> savePermits(List<Permit> permits) async {
    final prefs = await _prefs;
    final encoded = _encodePermits(permits);
    final bool ok;
    try {
      ok = await prefs.setString(keyPermits, encoded);
    } catch (e, st) {
      // Web: QuotaExceededError when localStorage is full.
      ErrorLog.record('storage.savePermits', e, st);
      throw PermitStoreFull(encoded.length, e);
    }
    if (!ok) throw PermitStoreFull(encoded.length, null);
    storedChars = encoded.length;
  }

  @override
  Future<Map<String, String>> loadRoleNames() async {
    final prefs = await _prefs;
    final raw = prefs.getString(keyNames);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v ?? '').toString()));
    } catch (e, st) {
      ErrorLog.record('storage.loadRoleNames', e, st);
      return {};
    }
  }

  @override
  Future<void> saveRoleNames(Map<String, String> names) async {
    final prefs = await _prefs;
    await prefs.setString(keyNames, jsonEncode(names));
  }

  @override
  Future<Map<String, StoredSignatureProfile>> loadSignatures() async {
    final prefs = await _prefs;
    final raw = prefs.getString(keySigns);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final out = <String, StoredSignatureProfile>{};
      for (final e in decoded.entries) {
        if (e.value is Map<String, dynamic>) {
          out[e.key] = StoredSignatureProfile.fromJson(
            e.value as Map<String, dynamic>,
          );
        }
      }
      return out;
    } catch (e, st) {
      ErrorLog.record('storage.loadSignatures', e, st);
      return {};
    }
  }

  @override
  Future<void> saveSignatures(Map<String, StoredSignatureProfile> signs) async {
    final prefs = await _prefs;
    final encoded = jsonEncode(signs.map((k, v) => MapEntry(k, v.toJson())));
    await prefs.setString(keySigns, encoded);
  }

  /// Copies the current permit data to [keyBackup] before a destructive step.
  Future<void> _backupCurrent(String reason) async {
    final prefs = await _prefs;
    final raw = prefs.getString(keyPermits);
    if (raw == null || raw.isEmpty) return;
    await prefs.setString(
      keyBackup,
      jsonEncode({
        'reason': reason,
        'at': DateTime.now().millisecondsSinceEpoch,
        'data': raw,
      }),
    );
  }

  @override
  Future<List<Permit>> resetToSample() async {
    await _backupCurrent('reset-to-sample');
    final seed = buildSamplePermits();
    await savePermits(seed);
    return seed;
  }

  @override
  Future<String> exportBackup() async {
    final prefs = await _prefs;
    final raw = prefs.getString(keyPermits);
    final permits = (raw == null || raw.isEmpty)
        ? <Permit>[]
        : _decodePermits(jsonDecode(raw));
    return const JsonEncoder.withIndent(' ').convert({
      'format': backupFormat,
      'schema': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'permits': permits.map((p) => p.toJson()).toList(),
      'roleNames': await loadRoleNames(),
    });
  }

  @override
  Future<List<Permit>> importBackup(String json) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      throw const FormatException('The backup is not valid JSON');
    }
    if (decoded is! Map<String, dynamic> || decoded['format'] != backupFormat) {
      throw const FormatException('This is not a PTW Online backup file');
    }
    final permits = _decodePermits({
      'schema': decoded['schema'],
      'permits': decoded['permits'],
    });
    final namesRaw = decoded['roleNames'];
    final names = namesRaw is Map
        ? namesRaw.map((k, v) => MapEntry(k.toString(), (v ?? '').toString()))
        : <String, String>{};

    await _backupCurrent('before-import');
    await savePermits(permits);
    if (names.isNotEmpty) await saveRoleNames(names);
    return permits;
  }
}
