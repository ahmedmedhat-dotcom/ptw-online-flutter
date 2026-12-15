import 'dart:convert';

import '../../core/config/ptw_config.dart';
import '../models/permit_models.dart';
import '../remote/ptw_backend.dart';
import 'local_permit_repository.dart';
import 'permit_repository.dart';

/// Server-backed permits. Reads go through RLS; every change is sent to the
/// `ptw-commit` function, which checks the workflow and role, assigns numbers
/// and #CODEs, and returns the stored permit. The device keeps only the
/// signature drawing + PIN profile (via [LocalPermitRepository]).
class RemotePermitRepository implements PermitRepository {
  RemotePermitRepository(this.backend, {LocalPermitRepository? device})
      : _device = device ?? LocalPermitRepository();

  final PtwBackend backend;
  final LocalPermitRepository _device;

  /// Server version of each permit, sent back on save (no lost updates).
  final Map<String, int> _versions = {};

  int? versionOf(String id) => _versions[id];

  @override
  Future<List<Permit>> loadPermits() async {
    if (!backend.isSignedIn) return const [];
    final rows = await backend.fetchPermits();
    _versions
      ..clear()
      ..addEntries(rows.map((r) => MapEntry(r.permit.id, r.version)));
    return [for (final r in rows) r.permit];
  }

  /// Sends [changed] (one action, same project) and returns the permits as
  /// the server stored them.
  Future<List<Permit>> commit(
    List<Permit> changed, {
    required ProjectCode project,
    required PtwRole role,
    Map<String, int?>? baseVersions,
  }) async {
    final saved = await backend.commit(
      project: project,
      role: role,
      items: [
        for (final p in changed)
          (
            p,
            baseVersions != null && baseVersions.containsKey(p.id)
                ? baseVersions[p.id]
                : _versions[p.id],
          ),
      ],
    );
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
    final updated = grant.updated;
    if (updated != null) _versions[updated.permit.id] = updated.version;
    return grant;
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
