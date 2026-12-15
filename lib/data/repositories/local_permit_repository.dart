import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/logging/error_log.dart';
import '../models/permit_models.dart';
import '../seed/sample_permits.dart';
import '../storage/image_store.dart';
import 'permit_repository.dart';

/// Local device persistence matching the prototype's storage keys
/// (`ptw.v2`, `ptw.names`, `ptw.signs`) via SharedPreferences.
///
/// Permits are stored in a versioned envelope `{"schema": N, "permits": [...]}`.
/// The legacy bare-list format is migrated on read. Data that cannot be read
/// is copied to [keyCorrupt] and never overwritten silently.
///
/// Photos and signature images are kept out of that JSON: each large
/// `data:image/...` string is stored once in an [ImageStore] (IndexedDB on the
/// web) and the JSON holds `ptwimg:<sha256>` instead. Loading puts the images
/// back, so the rest of the app always sees complete permits.
class LocalPermitRepository implements PermitRepository {
  LocalPermitRepository({ImageStore? images})
      : _images = images ?? createImageStore();

  final ImageStore _images;

  static const String imageRefPrefix = 'ptwimg:';
  static final RegExp _imageRef = RegExp(r'ptwimg:([0-9a-f]{64})');

  /// Smaller data URLs stay inline (not worth a separate record).
  static const int _minExternalChars = 1024;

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
      return await _decodeWithImages(raw);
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

  /// Replaces each large data-URL string in [node] with an image reference,
  /// collecting the images in [out].
  static Object? externalizeImages(Object? node, Map<String, String> out) {
    if (node is String) {
      if (node.length >= _minExternalChars && node.startsWith('data:image/')) {
        final key = sha256.convert(utf8.encode(node)).toString();
        out[key] = node;
        return '$imageRefPrefix$key';
      }
      return node;
    }
    if (node is Map) {
      return <String, Object?>{
        for (final e in node.entries)
          e.key.toString(): externalizeImages(e.value, out),
      };
    }
    if (node is List) return [for (final v in node) externalizeImages(v, out)];
    return node;
  }

  /// Puts the images back in place of their references (unknown ones stay).
  static Object? inlineImages(Object? node, Map<String, String> images) {
    if (node is String) {
      if (node.startsWith(imageRefPrefix)) {
        return images[node.substring(imageRefPrefix.length)] ?? node;
      }
      return node;
    }
    if (node is Map) {
      return <String, Object?>{
        for (final e in node.entries)
          e.key.toString(): inlineImages(e.value, images),
      };
    }
    if (node is List) return [for (final v in node) inlineImages(v, images)];
    return node;
  }

  /// Image hashes referenced in a JSON text.
  static Set<String> imageRefsIn(String raw) =>
      {for (final m in _imageRef.allMatches(raw)) m.group(1)!};

  /// Decodes stored permits and puts their images back. A missing image is
  /// logged and left as its reference (shown as no picture), never fatal.
  Future<List<Permit>> _decodeWithImages(String raw) async {
    Object? tree = jsonDecode(raw);
    final refs = imageRefsIn(raw);
    if (refs.isNotEmpty) {
      var images = const <String, String>{};
      try {
        images = await _images.getAll(refs);
      } catch (e, st) {
        ErrorLog.record('storage.loadImages', e, st);
      }
      if (images.length < refs.length) {
        ErrorLog.record(
          'storage.missingImages',
          StateError(
              '${refs.length - images.length} of ${refs.length} images missing'),
          StackTrace.current,
        );
      }
      tree = inlineImages(tree, images);
    }
    return _decodePermits(tree);
  }

  /// Deletes stored images that no permit copy (current, backup, preserved
  /// corrupt data) refers to any more.
  Future<void> _collectImageGarbage(SharedPreferences prefs) async {
    final keep = <String>{};
    for (final key in prefs.getKeys()) {
      if (key == keyPermits || key == keyBackup || key.startsWith(keyCorrupt)) {
        final v = prefs.getString(key);
        if (v != null) keep.addAll(imageRefsIn(v));
      }
    }
    await _images.deleteExcept(keep);
  }

  static String _encodePermits(List<Permit> permits) => jsonEncode({
        'schema': schemaVersion,
        'permits': permits.map((p) => p.toJson()).toList(),
      });

  @override
  Future<void> savePermits(List<Permit> permits) async {
    final prefs = await _prefs;
    final inline = _encodePermits(permits);
    final images = <String, String>{};
    var encoded = jsonEncode(externalizeImages(jsonDecode(inline), images));
    if (images.isNotEmpty) {
      try {
        await _images.putAll(images);
      } catch (e, st) {
        // Image store unavailable (e.g. private browsing): keep them inline.
        ErrorLog.record('storage.saveImages', e, st);
        encoded = inline;
        images.clear();
      }
    }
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
    try {
      await _collectImageGarbage(prefs);
    } catch (e, st) {
      ErrorLog.record('storage.imageCleanup', e, st);
    }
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
    // The backup file always carries the images themselves.
    final permits = (raw == null || raw.isEmpty)
        ? <Permit>[]
        : await _decodeWithImages(raw);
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
