import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/permit_models.dart';
import '../seed/sample_permits.dart';
import 'permit_repository.dart';

/// Local device persistence matching the prototype's storage keys
/// (`ptw.v2`, `ptw.names`, `ptw.signs`) via SharedPreferences.
class LocalPermitRepository implements PermitRepository {
  static const String keyPermits = 'ptw.v2';
  static const String keyNames = 'ptw.names';
  static const String keySigns = 'ptw.signs';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<List<Permit>> loadPermits() async {
    final prefs = await _prefs;
    final raw = prefs.getString(keyPermits);
    if (raw == null || raw.isEmpty) {
      final seed = buildSamplePermits();
      await savePermits(seed);
      return seed;
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Permit.fromJson)
          .toList();
    } catch (_) {
      final seed = buildSamplePermits();
      await savePermits(seed);
      return seed;
    }
  }

  @override
  Future<void> savePermits(List<Permit> permits) async {
    final prefs = await _prefs;
    final encoded = jsonEncode(permits.map((p) => p.toJson()).toList());
    await prefs.setString(keyPermits, encoded);
  }

  @override
  Future<Map<String, String>> loadRoleNames() async {
    final prefs = await _prefs;
    final raw = prefs.getString(keyNames);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v ?? '').toString()));
    } catch (_) {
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
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> saveSignatures(Map<String, StoredSignatureProfile> signs) async {
    final prefs = await _prefs;
    final encoded = jsonEncode(signs.map((k, v) => MapEntry(k, v.toJson())));
    await prefs.setString(keySigns, encoded);
  }

  @override
  Future<List<Permit>> resetToSample() async {
    final seed = buildSamplePermits();
    await savePermits(seed);
    return seed;
  }
}
