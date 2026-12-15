// Server mode: the controller talks to a fake PtwBackend. Checks sign-in
// gating, roles from the account, commits with versions, conflict handling,
// ENR link tokens kept in memory only, and JSON round-trip of server records.
import 'dart:async';

import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/remote/ptw_backend.dart';
import 'package:alstom_ptw_online/data/repositories/remote_permit_repository.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';
import 'package:alstom_ptw_online/domain/access_policy.dart';
import 'package:alstom_ptw_online/main.dart' show userFacingMessage;
import 'package:alstom_ptw_online/state/ptw_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sign = HandSignResult(imageBase64: '', isHandDrawn: false, pin: '1234');

class FakeBackend implements PtwBackend {
  FakeBackend({this.account});

  BackendAccount? account;
  bool signedIn = false;
  final Map<String, RemotePermit> server = {
    for (final p in buildSamplePermits()) p.id: RemotePermit(p, 1),
  };
  final commits = <List<(Permit, int?)>>[];
  int fetches = 0;
  BackendRejected? nextCommitError;
  bool offline = false;

  @override
  bool get isSignedIn => signedIn;

  @override
  String? get userEmail => signedIn ? 'sample@example.com' : null;

  @override
  Stream<bool> get sessionChanges => const Stream.empty();

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (password != 'correct horse') throw const BackendRejected(400, 'Wrong email or password.');
    signedIn = true;
  }

  @override
  Future<void> signOut() async => signedIn = false;

  @override
  Future<void> changePassword(String newPassword) async {}

  @override
  Future<BackendAccount?> loadAccount() async => signedIn ? account : null;

  @override
  Future<List<RemotePermit>> fetchPermits() async {
    fetches++;
    return server.values.toList();
  }

  @override
  Future<List<RemotePermit>> commit({
    required ProjectCode project,
    required PtwRole role,
    required List<(Permit, int?)> items,
  }) async {
    if (offline) throw const BackendRejected(0, 'No connection to the PTW server.');
    commits.add(items);
    final err = nextCommitError;
    if (err != null) {
      nextCommitError = null;
      throw err;
    }
    final out = <RemotePermit>[];
    for (final (p, v) in items) {
      final cur = server[p.id];
      if (cur != null && v != cur.version) throw const BackendRejected(409, 'conflict');
      // The server strips link tokens and numbers new permits on issue.
      final f = Map<String, dynamic>.from(p.fields)..remove('stage1Token')..remove('stage2Token');
      final stored = RemotePermit(p.copyWith(fields: f), (cur?.version ?? 0) + 1);
      server[p.id] = stored;
      out.add(stored);
    }
    return out;
  }

  @override
  Future<EnrLinkGrant> enrLink({
    required ProjectCode project,
    required PtwRole role,
    required String permitId,
    required int stage,
    bool reissue = false,
  }) async =>
      EnrLinkGrant(
        token: (reissue ? 'b' : 'a') * 64,
        expiresAt: DateTime.now().millisecondsSinceEpoch + 3600000,
      );

  @override
  Future<ExternalEnrView> openExternalEnr({
    required String number,
    required int stage,
    required String token,
  }) =>
      throw UnimplementedError();

  @override
  Future<ExternalEnrView> submitExternalEnr(Map<String, dynamic> body) =>
      throw UnimplementedError();

  final verified = <String>[];

  @override
  Future<List<Map<String, dynamic>>> verifyCode(String code) async {
    verified.add(code);
    if (code != 'A1B2C3D4') return const [];
    return const [
      {
        'number': 'CL1-ENR-0001', 'act': 'approval', 'signer_name': 'Sample TE',
        'signer_role': 'ENR', 'signed_at': '2026-12-15T10:00:00Z',
      },
    ];
  }
}

BackendAccount _account(Map<ProjectCode, Set<PtwRole>> roles) => BackendAccount(
      userId: 'u1',
      email: 'sample@example.com',
      fullName: 'Sample EHS Officer',
      company: 'ALSTOM',
      isAdmin: false,
      roles: roles,
    );

Future<(PtwController, FakeBackend)> _remote({
  bool signedIn = true,
  Map<ProjectCode, Set<PtwRole>>? roles,
}) async {
  SharedPreferences.setMockInitialValues({});
  final backend = FakeBackend(
    account: _account(roles ?? {ProjectCode.cl1: {PtwRole.ehs, PtwRole.pic}}),
  )..signedIn = signedIn;
  final c = PtwController(RemotePermitRepository(backend));
  await c.init();
  return (c, backend);
}

void main() {
  test('not signed in: sign-in screen, no permits', () async {
    final (c, _) = await _remote(signedIn: false);
    expect(c.state.remote, isTrue);
    expect(c.state.needsSignIn, isTrue);
    expect(c.state.permits, isEmpty);
  });

  test('sign in loads account, roles and permits; wrong password refused', () async {
    final (c, backend) = await _remote(signedIn: false);
    await expectLater(
      c.signIn(email: 'sample@example.com', password: 'nope'),
      throwsA(isA<BackendRejected>()),
    );
    expect(c.state.needsSignIn, isTrue);

    await c.signIn(email: 'sample@example.com', password: 'correct horse');
    expect(c.state.needsSignIn, isFalse);
    expect(c.state.currentUserName, 'Sample EHS Officer');
    expect(c.state.availableRoles, [PtwRole.pic, PtwRole.ehs]);
    expect(c.state.availableProjects, [ProjectCode.cl1]);
    expect(c.state.permits, isNotEmpty);
    expect(backend.fetches, 1);
  });

  test('roles and projects are limited to the account', () async {
    final (c, _) = await _remote();
    c.setRole(PtwRole.pma);
    expect(c.state.role, isNot(PtwRole.pma), reason: 'role not held');
    c.setRole(PtwRole.ehs);
    expect(c.state.role, PtwRole.ehs);
    c.setProject(ProjectCode.cl2);
    expect(c.state.project, ProjectCode.cl1, reason: 'no membership on CL2');
    await c.setCurrentUserName('Someone Else');
    expect(c.state.currentUserName, 'Sample EHS Officer', reason: 'name comes from the profile');
  });

  test('account without roles is signed out with a clear message', () async {
    final (c, backend) = await _remote(roles: {});
    expect(c.state.needsSignIn, isTrue);
    expect(backend.signedIn, isFalse);
    expect(c.state.storageError, contains('no project roles'));
  });

  test('actions are committed to the server with the known version', () async {
    final (c, backend) = await _remote();
    c.setRole(PtwRole.ehs);
    final ehsPermit = c.state.permits.firstWhere((p) => p.status == 'ehs');
    await c.approve(permit: ehsPermit, sign: _sign);

    expect(backend.commits, hasLength(1));
    final (sent, version) = backend.commits.single.single;
    expect(sent.id, ehsPermit.id);
    expect(version, 1);
    expect(backend.server[ehsPermit.id]!.version, 2);
    expect(c.state.permits.firstWhere((p) => p.id == ehsPermit.id).status, isNot('ehs'));
    expect(sent.signatures['ehs']!.name, 'Sample EHS Officer');
  });

  test('role guard still runs before anything is sent', () async {
    final (c, backend) = await _remote();
    c.setRole(PtwRole.pic);
    final ehsPermit = c.state.permits.firstWhere((p) => p.status == 'ehs');
    await expectLater(c.approve(permit: ehsPermit, sign: _sign), throwsA(isA<PtwAccessDenied>()));
    expect(backend.commits, isEmpty);
  });

  test('conflict: nothing changes locally, latest data is reloaded', () async {
    final (c, backend) = await _remote();
    c.setRole(PtwRole.ehs);
    final ehsPermit = c.state.permits.firstWhere((p) => p.status == 'ehs');
    backend.nextCommitError = const BackendRejected(409, 'conflict');
    await expectLater(
      c.approve(permit: ehsPermit, sign: _sign),
      throwsA(isA<BackendRejected>().having((e) => e.status, 'status', 409)),
    );
    expect(backend.fetches, 2, reason: 'reloaded after the conflict');
    expect(c.state.permits.firstWhere((p) => p.id == ehsPermit.id).status, 'ehs');
  });

  test('ENR link token is fetched for the PM and kept in memory only', () async {
    final (c, backend) = await _remote(roles: {ProjectCode.cl1: {PtwRole.pmp}});
    final enr = Permit.fromJson({
      'id': 'enrtest001', 'project': 'CL1', 'type': 'ENR', 'status': 'enr-sent',
      'number': 'CL1-ENR-0099', 'tapId': 's7', 'updated': 1, 'f': <String, dynamic>{},
      'sig': <String, dynamic>{}, 'bookins': [], 'renewals': [], 'log': [],
    });
    backend.server[enr.id] = RemotePermit(enr, 1);
    await c.refreshFromServer();
    await c.loadEnrLink(enr);
    final local = c.state.permits.firstWhere((p) => p.id == enr.id);
    expect(local.strField('stage1Token'), 'a' * 64);

    // Re-issue replaces the token in memory; it is never written to the server copy.
    await c.reissueEnrLink(enr: local);
    expect(c.state.permits.firstWhere((p) => p.id == enr.id).strField('stage1Token'), 'b' * 64);
    expect(backend.server[enr.id]!.permit.strField('stage1Token'), isEmpty);
  });

  test('server-made ENR records survive the app JSON round-trip unchanged', () {
    final json = <String, dynamic>{
      'id': 'enr0000001',
      'project': 'CL1',
      'type': 'ENR',
      'status': 'approved',
      'number': 'CL1-ENR-0001',
      'tapId': 'tap0000001',
      'updated': 1765800000000,
      'f': {'track': 'UP', 'stage1ExpiresAt': 1766400000000, 'stage1UsedAt': 1765800000000},
      'sig': {
        'pm': {'n': 'Sample PM', 'r': 'PMP', 't': 1765700000000, 'v': 'A1B2C3D4'},
      },
      'endorse': {
        'n': 'Sample RE', 'd': '15/12/2026', 't': 1765750000000, 'why': '', 'comments': 'ok',
        'res': 'Recommended', 'sig': 'data:image/png;base64,AAAA', 'v': '0A1B2C3D', 'ch': 'qr-portal',
      },
      'approval': {
        'n': 'Sample TE', 'd': '15/12/2026', 't': 1765800000000, 'dec': 'Approved', 'cond': '',
        'sig': 'data:image/png;base64,BBBB', 'v': '1A2B3C4D', 'ref': 'REF-1', 'ch': 'qr-portal',
      },
      'log': [
        {'t': 1765800000000, 'r': 'ENR', 'n': 'Sample TE', 'w': 'approved #1A2B3C4D'},
      ],
      'bookins': [],
      'renewals': [],
    };
    final back = Permit.fromJson(json).toJson();
    for (final k in ['sig', 'endorse', 'approval', 'log', 'f', 'number', 'status']) {
      expect(back[k], json[k], reason: k);
    }
  });

  test('Verify #CODE asks the server for 8-character codes', () async {
    final (c, backend) = await _remote();
    final ok = await c.verifyCode('#a1b2c3d4');
    expect(backend.verified, ['A1B2C3D4']);
    expect(ok.single.permitLabel, 'CL1-ENR-0001');
    expect(ok.single.role, 'ENR');
    expect(await c.verifyCode('FFFFFFFF'), isEmpty);
    // Older 6-character device codes are checked locally, not sent.
    await c.verifyCode('#ABC123');
    expect(backend.verified, ['A1B2C3D4', 'FFFFFFFF']);
  });

  group('offline book-in/out', () {
    Future<void> bookIn(PtwController c, Permit p, String workers) => c.requestBookIn(
          permit: c.state.permits.firstWhere((x) => x.id == p.id),
          blockPost: 'BP1',
          blockNo: '7',
          blockStart: '08:00',
          blockEnd: '12:00',
          workers: workers,
        );

    test('book-in is queued offline, shown locally, sent later in one commit', () async {
      final (c, backend) = await _remote();
      c.setRole(PtwRole.pic);
      final open = c.state.permits.firstWhere((p) => p.status == 'open');
      final before = open.bookins.length;
      backend.offline = true;

      await bookIn(c, open, '4');
      await bookIn(c, open, '5');
      expect(c.state.pendingSyncCount, 1, reason: 'one snapshot per permit');
      expect(c.state.permits.firstWhere((p) => p.id == open.id).bookins.length, before + 2);
      expect(backend.commits, isEmpty);

      // Survives an app restart (stored on the device).
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ptw.outbox'), contains(open.id));

      backend.offline = false;
      await c.syncOutbox();
      expect(c.state.pendingSyncCount, 0);
      expect(backend.commits, hasLength(1));
      final (sent, version) = backend.commits.single.single;
      expect(version, 1, reason: 'base version from before going offline');
      expect(sent.bookins.length, before + 2);
      expect(prefs.getString('ptw.outbox'), isNull);
    });

    test('approvals are never queued', () async {
      final (c, backend) = await _remote();
      c.setRole(PtwRole.ehs);
      backend.offline = true;
      final ehsPermit = c.state.permits.firstWhere((p) => p.status == 'ehs');
      await expectLater(
        c.approve(permit: ehsPermit, sign: _sign),
        throwsA(isA<BackendRejected>().having((e) => e.status, 'status', 0)),
      );
      expect(c.state.pendingSyncCount, 0);
      expect(c.state.permits.firstWhere((p) => p.id == ehsPermit.id).status, 'ehs');
    });

    test('a queued change refused by the server is kept with the reason', () async {
      final (c, backend) = await _remote();
      c.setRole(PtwRole.pic);
      final open = c.state.permits.firstWhere((p) => p.status == 'open');
      backend.offline = true;
      await bookIn(c, open, '3');
      // Someone else changed the permit meanwhile.
      backend.server[open.id] = RemotePermit(open, 2);
      backend.offline = false;
      await c.syncOutbox();
      expect(c.state.pendingSyncCount, 0);
      expect(c.state.refusedSync.single.refusal, 'conflict');
      expect(c.state.permits.firstWhere((p) => p.id == open.id).bookins.length, open.bookins.length,
          reason: 'screen shows the server copy again');
      await c.dismissRefusedSync();
      expect(c.state.outbox, isEmpty);
    });
  });

  test('user-facing messages for refused actions', () {
    expect(userFacingMessage(const BackendRejected(409, 'x')), contains('changed by someone else'));
    expect(userFacingMessage(const BackendRejected(0, 'x')), contains('no connection'));
    expect(userFacingMessage(const BackendRejected(403, 'no PMA role on CL1')), 'Not saved: no PMA role on CL1');
    expect(userFacingMessage(const PtwAccessDenied('approve', PtwRole.req)), contains('Requester'));
    expect(userFacingMessage(StateError('x')), isNull);
  });
}
