import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/ptw_config.dart';
import '../models/permit_models.dart';
import 'ptw_backend.dart';

/// [PtwBackend] on Supabase: Auth for sign-in, RLS-protected reads, and the
/// `ptw-commit` / `enr-link` Edge Functions for every write.
class SupabasePtwBackend implements PtwBackend {
  SupabasePtwBackend(this._client);

  final SupabaseClient _client;

  static const _pageSize = 1000;

  @override
  bool get isSignedIn => _client.auth.currentSession != null;

  @override
  String? get userEmail => _client.auth.currentUser?.email;

  @override
  Stream<bool> get sessionChanges =>
      _client.auth.onAuthStateChange.map((s) => s.session != null);

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _client.auth
          .signInWithPassword(email: email.trim(), password: password);
    } on AuthRetryableFetchException {
      // Network failure / timeout: the request never reached the server.
      throw const BackendRejected(0,
          'No connection to the PTW server. Check the connection and try again.');
    } on AuthException catch (e) {
      throw BackendRejected(
          e.statusCode == null ? 400 : int.tryParse(e.statusCode!) ?? 400,
          _authMessage(e));
    } on BackendRejected {
      rethrow;
    } catch (_) {
      throw const BackendRejected(0,
          'No connection to the PTW server. Check the connection and try again.');
    }
  }

  String _authMessage(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Wrong email or password.';
    if (m.contains('email not confirmed')) {
      return 'Email not confirmed yet. Check your inbox.';
    }
    if (m.contains('rate') || m.contains('too many')) {
      return 'Too many attempts. Wait a few minutes.';
    }
    return e.message;
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> changePassword(String newPassword) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException catch (e) {
      throw BackendRejected(400, e.message);
    }
  }

  @override
  Future<BackendAccount?> loadAccount() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final profile = await _client
        .from('profiles')
        .select('full_name, company_code, is_admin, active')
        .eq('user_id', user.id)
        .maybeSingle();
    if (profile == null || profile['active'] != true) return null;
    final rows = await _client
        .from('memberships')
        .select('project, role')
        .eq('user_id', user.id);
    final roles = <ProjectCode, Set<PtwRole>>{};
    for (final r in rows) {
      final project = projectFromPrefix(r['project'] as String?);
      roles
          .putIfAbsent(project, () => <PtwRole>{})
          .add(PtwRole.fromCode(r['role'] as String?));
    }
    return BackendAccount(
      userId: user.id,
      email: user.email ?? '',
      fullName: (profile['full_name'] ?? '').toString(),
      company: (profile['company_code'] ?? '').toString(),
      isAdmin: profile['is_admin'] == true,
      roles: roles,
    );
  }

  @override
  Future<List<RemotePermit>> fetchPermits() async {
    final out = <RemotePermit>[];
    for (var from = 0;; from += _pageSize) {
      final rows = await _client
          .from('permits')
          .select('version, data, updated_at')
          .order('created_at')
          .order('id')
          .range(from, from + _pageSize - 1);
      out.addAll(rows.map(_row));
      if (rows.length < _pageSize) break;
    }
    return out;
  }

  RemotePermit _row(Map<String, dynamic> r) => RemotePermit(
        Permit.fromJson(Map<String, dynamic>.from(r['data'] as Map)),
        (r['version'] as num).toInt(),
        updatedAt: DateTime.tryParse('${r['updated_at']}'),
      );

  @override
  Future<List<RemotePermit>> fetchPermitsChangedSince(DateTime since) async {
    final out = <RemotePermit>[];
    for (var from = 0;; from += _pageSize) {
      final rows = await _client
          .from('permits')
          .select('version, data, updated_at')
          .gte('updated_at', since.toUtc().toIso8601String())
          .order('updated_at')
          .order('id')
          .range(from, from + _pageSize - 1);
      out.addAll(rows.map(_row));
      if (rows.length < _pageSize) break;
    }
    return out;
  }

  @override
  Future<Map<String, String>> fetchImages(
      String project, Set<String> hashes) async {
    final out = <String, String>{};
    final all = hashes.toList();
    // Small batches: each image can be a few hundred KB.
    for (var i = 0; i < all.length; i += 20) {
      final rows = await _client
          .from('permit_images')
          .select('hash, data')
          .eq('project', project)
          .inFilter('hash', all.sublist(i, (i + 20).clamp(0, all.length)));
      for (final r in rows) {
        out[r['hash'] as String] = r['data'] as String;
      }
    }
    return out;
  }

  Future<Map<String, dynamic>> _invoke(
    String fn, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? query,
  }) async {
    try {
      final res = await _client.functions.invoke(
        fn,
        body: body,
        queryParameters: query,
        method: body == null ? HttpMethod.get : HttpMethod.post,
      );
      return Map<String, dynamic>.from(res.data as Map);
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = details is Map && details['error'] != null
          ? details['error'].toString()
          : (e.reasonPhrase ?? 'Server error');
      throw BackendRejected(e.status, msg);
    } on BackendRejected {
      rethrow;
    } catch (_) {
      // Network failure, timeout, CORS: nothing reached the server.
      throw const BackendRejected(0, 'No connection to the PTW server.');
    }
  }

  RemotePermit _remote(Map m) => RemotePermit(
        Permit.fromJson(Map<String, dynamic>.from(m['permit'] as Map)),
        (m['version'] as num).toInt(),
      );

  @override
  Future<List<RemotePermit>> commit({
    required ProjectCode project,
    required PtwRole role,
    required List<(Permit, int?)> items,
  }) async {
    final data = await _invoke('ptw-commit', body: {
      'op': 'save',
      'project': kProjects[project]!.prefix,
      'role': role.code,
      'permits': [
        for (final (p, v) in items) {'permit': p.toJson(), 'version': v},
      ],
    });
    return [for (final m in data['permits'] as List) _remote(m as Map)];
  }

  @override
  Future<EnrLinkGrant> enrLink({
    required ProjectCode project,
    required PtwRole role,
    required String permitId,
    required int stage,
    bool reissue = false,
  }) async {
    final data = await _invoke('ptw-commit', body: {
      'op': 'enr-link',
      'project': kProjects[project]!.prefix,
      'role': role.code,
      'permitId': permitId,
      'stage': stage,
      'reissue': reissue,
    });
    return EnrLinkGrant(
      token: data['token'] as String,
      expiresAt: (data['expiresAt'] as num).toInt(),
      updated: data['permit'] is Map ? _remote(data) : null,
    );
  }

  ExternalEnrView _view(Map<String, dynamic> d, int stage) => ExternalEnrView(
        state: (d['state'] ?? 'completed').toString(),
        stage: stage,
        permit: Permit.fromJson(Map<String, dynamic>.from(d['enr'] as Map)),
        tap: d['tap'] is Map
            ? Permit.fromJson(Map<String, dynamic>.from(d['tap'] as Map))
            : null,
        code: d['code'] as String?,
      );

  @override
  Future<ExternalEnrView> openExternalEnr({
    required String number,
    required int stage,
    required String token,
  }) async {
    final d = await _invoke('enr-link', query: {
      'no': number,
      'stage': '$stage',
      'token': token,
    });
    return _view(d, stage);
  }

  @override
  Future<List<Map<String, dynamic>>> verifyCode(String code) async {
    final d = await _invoke('verify-code', query: {'code': code});
    return [
      for (final m in (d['matches'] as List? ?? const []))
        Map<String, dynamic>.from(m as Map),
    ];
  }

  @override
  Future<ExternalEnrView> submitExternalEnr(Map<String, dynamic> body) async {
    final d = await _invoke('enr-link', body: body);
    return _view(d, (body['stage'] as num).toInt());
  }
}
