import 'dart:convert';

import '../../core/config/ptw_config.dart';
import '../../core/logging/error_log.dart';
import '../models/permit_models.dart';
import '../remote/ptw_backend.dart';
import '../storage/image_store.dart';
import 'local_permit_repository.dart';
import 'permit_repository.dart';

/// Server-backed permits. Reads go through RLS; every change is sent to the
/// `ptw-commit` function, which checks the workflow and role, assigns numbers
/// and #CODEs, and returns the stored permit. The device keeps only the
/// signature drawing + PIN profile (via [LocalPermitRepository]).
///
/// Photos and signature drawings are stored once on the server and permits
/// hold `ptwimg:<hash>`. This device downloads each image once into
/// [_images] and puts it back in place, so the app sees full permits while a
/// refresh moves only the permit JSON. Saves upload only images the server
/// does not have yet.
class RemotePermitRepository implements PermitRepository {
  RemotePermitRepository(this.backend,
      {LocalPermitRepository? device, ImageStore? images})
      : _device = device ?? LocalPermitRepository(),
        _images = images ?? createServerImageCache();

  final PtwBackend backend;
  final LocalPermitRepository _device;
  final ImageStore _images;

  /// `project|hash` of images the server is known to hold.
  final Set<String> _onServer = {};
  bool _pruned = false;

  /// Server version of each permit, sent back on save (no lost updates).
  final Map<String, int> _versions = {};

  int? versionOf(String id) => _versions[id];

  @override
  Future<List<Permit>> loadPermits() async {
    if (!backend.isSignedIn) return const [];
    final rows = await _withImages(await backend.fetchPermits(), prune: true);
    _versions.clear();
    _cursor = null;
    acceptChanges(rows);
    return [for (final r in rows) r.permit];
  }

  /// Latest server change time seen (refresh cursor).
  DateTime? _cursor;

  /// A change can commit a little after its timestamp (transaction start),
  /// so each refresh looks back this far; repeats are dropped by version.
  static const refreshOverlap = Duration(minutes: 2);

  /// Permits changed on the server since the last load, newer than what this
  /// device holds, with their images, plus the cursor to keep once they are
  /// shown ([acceptChanges]). Null when there is no cursor yet (the caller
  /// does a full [loadPermits]).
  Future<({List<RemotePermit> fresh, DateTime? cursor})?> fetchChanges() async {
    final since = _cursor;
    if (!backend.isSignedIn || since == null) return null;
    final rows = await backend.fetchPermitsChangedSince(since.subtract(refreshOverlap));
    final fresh = [
      for (final r in rows)
        if (r.version > (_versions[r.permit.id] ?? 0)) r,
    ];
    return (
      fresh: fresh.isEmpty ? const <RemotePermit>[] : await _withImages(fresh),
      cursor: _latest(rows),
    );
  }

  /// Records [rows] as held by this device (versions for the next save) and
  /// moves the refresh cursor.
  void acceptChanges(List<RemotePermit> rows, [DateTime? cursor]) {
    for (final r in rows) {
      _versions[r.permit.id] = r.version;
    }
    final t = cursor ?? _latest(rows);
    if (t != null && (_cursor == null || t.isAfter(_cursor!))) _cursor = t;
  }

  static DateTime? _latest(List<RemotePermit> rows) {
    DateTime? out;
    for (final r in rows) {
      final t = r.updatedAt;
      if (t != null && (out == null || t.isAfter(out))) out = t;
    }
    return out;
  }

  /// Replaces image references with the images: from this device's cache,
  /// else downloaded once. An image that cannot be fetched stays a reference
  /// (shown as no picture) and is still sent back as that reference.
  Future<List<RemotePermit>> _withImages(List<RemotePermit> rows,
      {bool prune = false}) async {
    final trees = <Map<String, dynamic>>[];
    final refsByProject = <String, Set<String>>{};
    for (final r in rows) {
      final tree = r.permit.toJson();
      trees.add(tree);
      final refs = LocalPermitRepository.imageRefsIn(jsonEncode(tree));
      if (refs.isNotEmpty) {
        (refsByProject[tree['project'] as String] ??= {}).addAll(refs);
      }
    }
    final all = {for (final s in refsByProject.values) ...s};
    if (prune) _pruneCache(all);
    if (all.isEmpty) return rows;

    final images = <String, String>{};
    try {
      images.addAll(await _images.getAll(all));
    } catch (e, st) {
      ErrorLog.record('storage.serverImageCache', e, st);
    }
    for (final MapEntry(key: project, value: refs) in refsByProject.entries) {
      for (final h in refs) {
        _onServer.add('$project|$h');
      }
      final missing = refs.difference(images.keys.toSet());
      if (missing.isEmpty) continue;
      try {
        final got = await backend.fetchImages(project, missing);
        images.addAll(got);
        if (got.isNotEmpty) await _images.putAll(got);
      } catch (e, st) {
        ErrorLog.record('remote.fetchImages', e, st);
      }
    }
    return [
      for (var i = 0; i < rows.length; i++)
        RemotePermit(
          Permit.fromJson(LocalPermitRepository.inlineImages(trees[i], images)
              as Map<String, dynamic>),
          rows[i].version,
          updatedAt: rows[i].updatedAt,
        ),
    ];
  }

  /// Keeps the image cache to what current permits use (best effort, once
  /// per session: later loads only add).
  void _pruneCache(Set<String> keep) {
    if (_pruned) return;
    _pruned = true;
    _images.deleteExcept(keep).catchError(
        (Object e, StackTrace st) => ErrorLog.record('storage.serverImageCache', e, st));
  }

  /// [p] as sent to the server: images it already has become references,
  /// new ones stay inline. Returns the permit and every image it holds.
  (Permit, Map<String, String>) _forUpload(Permit p) {
    final found = <String, String>{};
    final tree = LocalPermitRepository.externalizeImages(p.toJson(), found)
        as Map<String, dynamic>;
    if (found.isEmpty) return (p, found);
    final project = tree['project'] as String;
    final upload = {
      for (final e in found.entries)
        if (!_onServer.contains('$project|${e.key}')) e.key: e.value,
    };
    return (
      Permit.fromJson(LocalPermitRepository.inlineImages(tree, upload)
          as Map<String, dynamic>),
      found,
    );
  }

  /// Sends [changed] (one action, same project) and returns the permits as
  /// the server stored them.
  Future<List<Permit>> commit(
    List<Permit> changed, {
    required ProjectCode project,
    required PtwRole role,
    Map<String, int?>? baseVersions,
  }) async {
    final held = <String, String>{};
    final items = <(Permit, int?)>[];
    for (final p in changed) {
      final (upload, images) = _forUpload(p);
      held.addAll(images);
      items.add((
        upload,
        baseVersions != null && baseVersions.containsKey(p.id)
            ? baseVersions[p.id]
            : _versions[p.id],
      ));
    }
    var saved = await backend.commit(project: project, role: role, items: items);
    if (held.isNotEmpty) {
      try {
        await _images.putAll(held);
      } catch (e, st) {
        ErrorLog.record('storage.serverImageCache', e, st);
      }
    }
    saved = await _withImages(saved);
    for (final r in saved) {
      _versions[r.permit.id] = r.version;
    }
    return [for (final r in saved) r.permit];
  }

  /// Token for an ENR stage, fetched for the permit's PM (never stored).
  Future<EnrLinkGrant> enrLink(
    Permit enr, {
    required PtwRole role,
    required int stage,
    bool reissue = false,
  }) async {
    final grant = await backend.enrLink(
      project: enr.project,
      role: role,
      permitId: enr.id,
      stage: stage,
      reissue: reissue,
    );
    var updated = grant.updated;
    if (updated == null) return grant;
    updated = (await _withImages([updated])).single;
    _versions[updated.permit.id] = updated.version;
    return EnrLinkGrant(
        token: grant.token, expiresAt: grant.expiresAt, updated: updated);
  }

  /// Local-mode persistence is not used with a server.
  @override
  Future<void> savePermits(List<Permit> permits) async {}

  @override
  Future<Map<String, String>> loadRoleNames() async => const {};

  @override
  Future<void> saveRoleNames(Map<String, String> names) async {}

  @override
  Future<Map<String, StoredSignatureProfile>> loadSignatures() =>
      _device.loadSignatures();

  @override
  Future<void> saveSignatures(Map<String, StoredSignatureProfile> signs) =>
      _device.saveSignatures(signs);

  @override
  Future<List<Permit>> resetToSample() =>
      throw UnsupportedError('Sample data cannot replace server permits.');

  @override
  Future<List<Permit>> importBackup(String json) => throw UnsupportedError(
      'Import is not available with a server; restore is done by an admin.');

  @override
  Future<String> exportBackup() async {
    final permits = await loadPermits();
    return const JsonEncoder.withIndent(' ').convert({
      'format': LocalPermitRepository.backupFormat,
      'schema': LocalPermitRepository.schemaVersion,
      'source': 'server',
      'exportedAt': DateTime.now().toIso8601String(),
      'permits': permits.map((p) => p.toJson()).toList(),
      'roleNames': const <String, String>{},
    });
  }
}
