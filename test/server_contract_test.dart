// The app's own controller against the real server rules: every step a user can
// take is sent to the Edge Function handlers on real SQL (supabase/tests/
// bridge.mjs, PGlite). Needs node and `npm install` in supabase/; skipped
// otherwise.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/core/utils/kp_parser.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/remote/ptw_backend.dart';
import 'package:alstom_ptw_online/data/repositories/remote_permit_repository.dart';
import 'package:alstom_ptw_online/data/storage/image_store.dart';
import 'package:alstom_ptw_online/domain/access_policy.dart';
import 'package:alstom_ptw_online/domain/ptw_engine.dart';
import 'package:alstom_ptw_online/state/ptw_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'remote_backend_test.dart' show FakeBackend;

final _drawing = 'data:image/png;base64,${'iVBORw0KGgo' * 40}';
final _routine = HandSignResult(imageBase64: _drawing, isHandDrawn: false, pin: '1234');
final _fresh = HandSignResult(imageBase64: _drawing, isHandDrawn: true, pin: '1234');

/// Sends commits and ENR links to the node bridge; the rest stays fake.
class BridgeBackend extends FakeBackend {
  BridgeBackend(this._node, this._lines)
      : super(
          account: BackendAccount(
            userId: 'u1',
            email: 'sample@example.com',
            fullName: 'Sample User',
            company: 'RME',
            isAdmin: false,
            roles: {ProjectCode.cl1: PtwRole.values.toSet()},
          ),
        ) {
    signedIn = true;
    server.clear();
  }

  final Process _node;
  final StreamIterator<String> _lines;

  Future<Map<String, dynamic>> _call(String fn, {Map<String, dynamic>? body, Map<String, dynamic>? query}) async {
    _node.stdin.writeln(jsonEncode({
      'fn': fn,
      'method': body == null ? 'GET' : 'POST',
      'body': body,
      'query': query,
    }));
    await _lines.moveNext();
    final res = jsonDecode(_lines.current) as Map<String, dynamic>;
    final out = Map<String, dynamic>.from(res['body'] as Map);
    if (res['status'] != 200) throw BackendRejected(res['status'] as int, '${out['error']}');
    return out;
  }

  RemotePermit _row(Map m) =>
      RemotePermit(Permit.fromJson(Map<String, dynamic>.from(m['permit'] as Map)), m['version'] as int);

  @override
  Future<List<RemotePermit>> commit({
    required ProjectCode project,
    required PtwRole role,
    required List<(Permit, int?)> items,
  }) async {
    final d = await _call('ptw-commit', body: {
      'op': 'save',
      'project': 'CL1',
      'role': role.code,
      'permits': [
        for (final (p, v) in items) {'permit': p.toJson(), 'version': v},
      ],
    });
    return [for (final m in d['permits'] as List) _row(m as Map)];
  }

  @override
  Future<EnrLinkGrant> enrLink({
    required ProjectCode project,
    required PtwRole role,
    required String permitId,
    required int stage,
    bool reissue = false,
  }) async {
    final d = await _call('ptw-commit', body: {
      'op': 'enr-link', 'project': 'CL1', 'role': role.code, //
      'permitId': permitId, 'stage': stage, 'reissue': reissue,
    });
    return EnrLinkGrant(token: d['token'] as String, expiresAt: d['expiresAt'] as int);
  }

  @override
  Future<List<RemotePermit>> fetchPermits() async =>
      [for (final m in (await _call('permits'))['rows'] as List) _row(m as Map)];

  ExternalEnrView _view(Map<String, dynamic> d, int stage) => ExternalEnrView(
        state: '${d['state']}',
        stage: stage,
        permit: Permit.fromJson(Map<String, dynamic>.from(d['enr'] as Map)),
        tap: d['tap'] is Map ? Permit.fromJson(Map<String, dynamic>.from(d['tap'] as Map)) : null,
      );

  @override
  Future<ExternalEnrView> openExternalEnr({required String number, required int stage, required String token}) async =>
      _view(await _call('enr-link', query: {'no': number, 'stage': stage, 'token': token}), stage);

  @override
  Future<ExternalEnrView> submitExternalEnr(Map<String, dynamic> body) async =>
      _view(await _call('enr-link', body: body), body['stage'] as int);
}

void main() {
  final ready = Directory('supabase/node_modules/@electric-sql/pglite').existsSync() &&
      Process.runSync('which', ['node']).exitCode == 0;

  group('app against the real server rules', skip: ready ? false : 'needs node and npm install in supabase/', () {
    late Process node;
    late PtwController c;
    late BridgeBackend backend;

    setUp(() async {
      node = await Process.start('node', ['tests/bridge.mjs'], workingDirectory: 'supabase');
      unawaited(node.stderr.transform(utf8.decoder).forEach(stderr.write));
      final lines = StreamIterator(node.stdout.transform(utf8.decoder).transform(const LineSplitter()));
      await lines.moveNext();
      expect(lines.current, 'ready');
      SharedPreferences.setMockInitialValues({});
      backend = BridgeBackend(node, lines);
      c = PtwController(RemotePermitRepository(backend, images: MemoryImageStore()));
      await c.init();
    });
    tearDown(() => node.kill());

    Permit at(String id) => c.state.permits.firstWhere((p) => p.id == id);
    Future<void> as(PtwRole r, Future<void> Function() act) async {
      c.setRole(r);
      await act();
    }

    final now = DateTime.now();
    String day(int n) => PtwFormatters.isoDate(DateTime(now.year, now.month, now.day + n));
    Map<String, dynamic> dates() => {'dateFrom': day(0), 'dateTo': day(3), 'timeFrom': '08:00', 'timeTo': '20:00'};

    Future<Permit> request(PermitType type, Map<String, dynamic> f) async {
      c.setRole(PtwRole.pic);
      final code = type == PermitType.tap ? 'Sec01' : 'EIS01';
      return c.submitNew(type: type, fields: {'numCode': code, 'ehsP': {'Cold work': ''}, 'ehsPhotos': {'Cold work': ['data:image/jpeg;base64,AAAA']}, ...f, ...dates()}, sign: _routine);
    }

    Future<void> check(String id) async {
      expect(at(id).status, 'ehs');
      await as(PtwRole.ehs, () => c.approve(permit: at(id), sign: _routine, ehsNotes: 'Sample note'));
    }

    Future<Permit> enrNotice(String tapId) async {
      late Permit enr;
      await as(PtwEngine.pmOf(at(tapId)), () async {
        final e = await c.createEnrNotice(
          tap: at(tapId),
          enrFormFields: {'requested': 'Cut line', ...dates(), 'timeFrom': '00:00', 'timeTo': '23:59'},
          sign: _routine,
        );
        enr = at(e.id);
      });
      return enr;
    }

    // Each engineer opens the link on their own device, without an account.
    Future<void> engineersSign(Permit enr) async {
      Future<String> link(int stage) async => (await backend.enrLink(
              project: ProjectCode.cl1, role: PtwEngine.pmOf(enr), permitId: enr.id, stage: stage))
          .token;
      Future<PtwController> open(int stage, String token) async {
        final e = PtwController(RemotePermitRepository(backend, images: MemoryImageStore()));
        expect(await e.openExternalEnr(number: enr.number!, stage: stage, token: token), 'valid');
        return e;
      }

      Permit seen(PtwController e) => e.state.permits.firstWhere((p) => p.id == enr.id);
      final t1 = await link(1);
      final resident = await open(1, t1);
      await resident.endorseOrReturnEnr(
        enr: seen(resident), residentEngineerName: 'Sample Resident', dateIso: day(0), comments: '', //
        isReturn: false, signatureBase64: _drawing, channel: 'qr-portal', linkToken: t1,
      );
      final t2 = await link(2);
      final track = await open(2, t2);
      await track.approveEnrExternal(
        enr: seen(track), engineerName: 'Sample Track', dateIso: day(0), decision: 'Approved', //
        conditions: '', signatureBase64: _drawing, linkToken: t2,
      );
      await c.refreshFromServer();
    }

    test('ENR TAP: changed after approval, new notice, windows, suspension with people inside, close', () async {
      final f = {
        'company': 'RME', 'pic': 'Sample PIC', 'line': 'Sample line', 'track': 'UP', 'kpFrom': '12+000', //
        'kpTo': '13+000', 'enrReq': 'Cut line', 'workDays': [1, 2, 3, 4, 5, 6, 7], 'activity': ['Tests', 'Survey'],
        'desc': 'Sample work', 'picPhone': '0100 000 0001',
      };
      final id = (await request(PermitType.tap, f)).id;
      await check(id);
      final first = await enrNotice(id);
      final view = await backend.openExternalEnr(
        number: first.number!,
        stage: 1,
        token: (await backend.enrLink(project: ProjectCode.cl1, role: PtwRole.pmp, permitId: first.id, stage: 1)).token,
      );
      expect(view.tap!.strField('kpFrom'), '12+000', reason: 'the engineer sees where the work is');
      expect(view.tap!.log, isEmpty);
      await engineersSign(first);

      // Returned at issue, KPs changed, resubmitted: the approval is outdated.
      await as(PtwRole.pmp, () => c.reject(permit: at(id), reason: 'Clash', sign: _routine));
      await as(PtwRole.pic,
          () => c.resubmitEdited(existing: at(id), updatedFields: {...at(id).fields, 'kpTo': '14+000'}, sign: _routine));
      await check(id);
      c.setRole(PtwRole.pmp);
      await expectLater(c.issuePermit(permit: at(id), sign: _fresh), throwsA(isA<PtwAccessDenied>()));
      final second = await enrNotice(id);
      expect(at(first.id).status, 'enr-rejected');
      await engineersSign(second);
      c.setRole(PtwRole.pmp);
      await expectLater(c.issuePermit(permit: at(id), sign: _routine), throwsA(isA<BackendRejected>()),
          reason: 'issue needs a new drawing');
      await c.issuePermit(permit: at(id), sign: _fresh);
      expect(at(id).number, 'ALS-LT1-Sec01-OPC-TAP-FRM-0001');
      expect(at(id).dailyWindows, hasLength(4));

      final w = at(id).dailyWindows.map((x) => x.id).toList();
      await as(PtwRole.pic, () => c.requestDailyWindow(tap: at(id), windowId: w[0], sign: _routine));
      await as(PtwRole.pic, () => c.cancelOrSkipDailyWindow(tap: at(id), windowId: w[2], cancelledByEnr: false, reason: 'No work'));
      c.setRole(PtwRole.pmp);
      for (final x in [w[0], w[1]]) {
        await c.confirmDailyWindow(tap: at(id), windowId: x, confirmedStart: '00:00', confirmedEnd: '23:59', sign: _routine);
      }
      await c.cancelOrSkipDailyWindow(tap: at(id), windowId: w[1], cancelledByEnr: true, reason: 'Withdrawn');

      Future<void> bookIn() => as(
          PtwRole.pic,
          () => c.requestBookIn(
              permit: at(id), blockPost: 'BP', blockNo: '7', blockStart: '00:00', blockEnd: '23:59', workers: '5', photoBase64: _drawing));
      await bookIn();
      await as(PtwRole.pmp, () => c.giveGoAhead(permit: at(id), sign: _routine));
      expect(at(id).dailyWindows.first.status, 'active');
      await as(PtwRole.ehs, () => c.suspendPermit(permit: at(id), reason: 'Unsafe', sign: _routine));
      await as(PtwRole.pic, () => c.bookOut(permit: at(id)));
      await as(PtwRole.pmp, () => c.recordPmBookOut(permit: at(id), sign: _routine));
      expect(at(id).status, 'suspended');
      expect(at(id).dailyWindows.first.status, 'handed-back');
      await c.resumePermit(permit: at(id));

      await as(PtwRole.pic, () => c.signWeeklyRenewal(permit: at(id), workers: '5', sign: _routine));
      await as(PtwRole.ehs, () => c.signWeeklyRenewal(permit: at(id), sign: _routine));
      await as(PtwRole.pmp, () => c.signWeeklyRenewal(permit: at(id), sign: _routine));
      await as(PtwRole.pic, () => c.requestClosure(permit: at(id), result: 'Completed', sign: _routine));
      await as(PtwRole.pmp, () => c.confirmClose(permit: at(id), sign: _fresh));
      expect(at(id).status, 'closed');
    });

    test('ALSTOM TAP goes to its own PM; ENR withdraws the window while a book-in waits; cancel with people inside', () async {
      final id = (await request(PermitType.tap, {
        'company': 'ALSTOM', 'track': 'UP', 'kpFrom': '12', 'kpTo': '13', 'enrReq': 'Cut line', //
        'workDays': [1, 2, 3, 4, 5, 6, 7],
      }))
          .id;
      await check(id);
      await engineersSign(await enrNotice(id));
      await as(PtwRole.pma, () => c.issuePermit(permit: at(id), sign: _fresh));
      final w = at(id).dailyWindows.first.id;
      await c.confirmDailyWindow(tap: at(id), windowId: w, confirmedStart: '00:00', confirmedEnd: '23:59', sign: _routine);
      await as(PtwRole.pic,
          () => c.requestBookIn(permit: at(id), blockPost: '', blockNo: '', blockStart: '', blockEnd: '', workers: '2'));
      await as(PtwRole.pma, () => c.cancelOrSkipDailyWindow(tap: at(id), windowId: w, cancelledByEnr: true, reason: 'Withdrawn'));
      expect(at(id).bookins.single.state, 'done');
      await as(PtwRole.pic,
          () => c.cancelOpenPermit(permit: at(id), reasonCategory: 'Emergency', sign: _fresh));
      expect(at(id).status, 'cancelled');
    });

    test('plain TAP: cancelled with people inside, then booked out', () async {
      final id = (await request(PermitType.tap,
              {'company': 'RME', 'track': 'UP', 'kpFrom': '12', 'kpTo': '13', 'enrReq': 'None'}))
          .id;
      await check(id);
      await as(PtwRole.pmp, () => c.issuePermit(permit: at(id), sign: _fresh));
      await as(PtwRole.pic,
          () => c.requestBookIn(permit: at(id), blockPost: '', blockNo: '', blockStart: '', blockEnd: '', workers: '2'));
      await as(PtwRole.pmp, () => c.giveGoAhead(permit: at(id), sign: _routine));
      await as(PtwRole.host, () => c.cancelOpenPermit(permit: at(id), reasonCategory: 'Emergency', sign: _fresh));
      await as(PtwRole.pic, () => c.bookOut(permit: at(id)));
      await as(PtwRole.pmp, () => c.recordPmBookOut(permit: at(id), sign: _routine));
      expect(at(id).bookins.single.state, 'done');
    });

    test('SWAP goes through the Host and closes with area conditions', () async {
      final id = (await request(PermitType.swap, {
        'company': 'RME', 'host': 'ALSTOM', 'building': 'B1', 'room': 'R1', //
        'cond': [
          {'item': 'Floor', 'before': 'Clean'},
        ],
      }))
          .id;
      await check(id);
      expect(at(id).status, 'host');
      await as(
          PtwRole.host,
          () => c.approve(
              permit: at(id), sign: _routine, hostInfo: const HostApprovalInfo(keysHandedOver: true, otherInstructions: '', hostEhs: 'Sample')));
      await as(PtwRole.pma, () => c.issuePermit(permit: at(id), sign: _fresh));
      await as(
          PtwRole.pic,
          () => c.requestClosure(
              permit: at(id), result: 'Completed', sign: _routine, //
              updatedConditions: const [AreaConditionItem(item: 'Floor', before: 'Clean', after: 'Clean')]));
      await as(PtwRole.host, () => c.confirmClose(permit: at(id), sign: _fresh));
      expect(at(id).status, 'closed');
    });

    test('LOT 1 GWP: building code required, photos kept, numbered on issue, closed', () async {
      final photo = 'data:image/jpeg;base64,${'QUJD' * 500}';
      final f = {
        'company': 'RME', 'pic': 'Sample PIC', 'picPhone': '0100 000 0001', 'building': 'B1', 'room': 'R1', //
        'desc': 'Sample work', 'workersList': true, 'workersPhotos': [photo],
        'ehsP': {'Confined space': ''}, 'ehsPhotos': {'Confined space': [photo]},
      };
      await expectLater(request(PermitType.gwp, {...f, 'numCode': ''}), throwsA(anything));
      expect(c.state.permits, isEmpty);

      final id = (await request(PermitType.gwp, f)).id;
      expect(at(id).number, isNull);
      await check(id);
      await as(PtwRole.pmp, () => c.issuePermit(permit: at(id), sign: _fresh));
      expect(at(id).status, 'open');
      expect(at(id).number, 'ALS-LT1-EIS01-OPC-GWP-FRM-0001');
      await c.refreshFromServer();
      expect(PtwEngine.attachedPhotos(at(id).fields).map((x) => x.$2), [photo, photo]);

      await as(PtwRole.pic, () => c.requestClosure(permit: at(id), result: 'Completed', sign: _routine));
      await as(PtwRole.pmp, () => c.confirmClose(permit: at(id), sign: _fresh));
      expect(at(id).status, 'closed');

      final next = (await request(PermitType.gwp, {...f, 'numCode': 'EIS02'})).id;
      await check(next);
      await as(PtwRole.pmp, () => c.issuePermit(permit: at(next), sign: _fresh));
      expect(at(next).number, 'ALS-LT1-EIS02-OPC-GWP-FRM-0002');
    });
  });
}
