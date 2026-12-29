// Regression tests for the December 2026 review of the app.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/core/utils/kp_parser.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/remote/ptw_backend.dart';
import 'package:alstom_ptw_online/data/repositories/local_permit_repository.dart';
import 'package:alstom_ptw_online/data/repositories/remote_permit_repository.dart';
import 'package:alstom_ptw_online/data/storage/image_store.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';
import 'package:alstom_ptw_online/domain/access_policy.dart';
import 'package:alstom_ptw_online/domain/ptw_engine.dart';
import 'package:alstom_ptw_online/pdf/form_shared.dart';
import 'package:alstom_ptw_online/pdf/ptw_pdf_service.dart';
import 'package:alstom_ptw_online/state/ptw_controller.dart';
import 'remote_backend_test.dart' show FakeBackend;

class SlowBackend extends FakeBackend {
  SlowBackend({super.account});
  Completer<void>? gate;
  @override
  Future<List<RemotePermit>> commit({required ProjectCode project, required PtwRole role, required List<(Permit, int?)> items}) async {
    if (gate != null) await gate!.future;
    return super.commit(project: project, role: role, items: items);
  }
}

String iso(DateTime d) => PtwFormatters.isoDate(d);
Permit tap(String id, {String status = 'open', String? number, String from = '2026-12-20', String to = '2026-12-30',
  String kpA = '12+000', String kpB = '13+000', String req = 'None', List<DailyEnrWindow> win = const [], List<BookInRecord> bi = const [], int? opened}) =>
  Permit(id: id, project: ProjectCode.cl1, type: PermitType.tap, status: status, number: number, updated: 0, signatures: const {},
    openedAt: opened ?? DateTime(2026, 12, 20, 8).millisecondsSinceEpoch,
    fields: {'dateFrom': from, 'dateTo': to, 'track': 'UP', 'kpFrom': kpA, 'kpTo': kpB, 'enrReq': req, 'workDays': [1,2,3,4,5,6,7]},
    dailyWindows: win, bookins: bi);
DailyEnrWindow w(String date, String a, String b, String st) => DailyEnrWindow(id: 'w$date', date: date, plannedStart: a, plannedEnd: b, requestType: 'Cut line', status: st);
final active = BookInRecord(id: 'b1', date: '2026-12-20', blockPost: '', blockNo: '', blockStart: '08:00', blockEnd: '14:00', workers: '5', pic: 'X', inAt: 1, state: 'in');

Future<(PtwController, SlowBackend)> remote(Set<PtwRole> roles) async {
  SharedPreferences.setMockInitialValues({});
  final b = SlowBackend(account: BackendAccount(userId: 'u1', email: 'a@b.c', fullName: 'Sample', company: 'RME', isAdmin: false, roles: {ProjectCode.cl1: roles}))..signedIn = true;
  final c = PtwController(RemotePermitRepository(b, images: MemoryImageStore()));
  return (c, b);
}

void main() {
  test('night window 23:00-02:00 is NOT overdue at 00:30', () {
    final t = tap('a', number: 'CL1-TAP-0001', req: 'Cut line', win: [w('2026-12-21', '23:00', '02:00', 'active')]);
    expect(PtwEngine.overdueDailyWindow(t, DateTime(2026, 12, 22, 0, 30)), isNull);
  });
  test('stale ENR: edited TAP cannot be issued on the old approval', () {
    final t = tap('a', status: 'pm', req: 'Cut line', from: '2027-02-01', to: '2027-02-05', kpA: '40+000', kpB: '41+000')
        .copyWith(signatures: {'req': const SignatureRecord(name: 'R', role: 'REQ', timestamp: 9)});
    final enr = Permit(id: 'e', project: ProjectCode.cl1, type: PermitType.enr, tapId: 'a', number: 'CL1-ENR-0001', status: 'approved', updated: 0,
      signatures: {'pm': const SignatureRecord(name: 'P', role: 'PMP', timestamp: 5)},
      fields: {'dateFrom': '2026-12-20', 'dateTo': '2026-12-24', 'requested': 'Cut line'});
    expect(PtwAccessPolicy.canIssue(PtwRole.pmp, t, [t, enr]), isFalse);
  });
  for (final (n, st, to) in [('expired', 'open', '2026-12-21'), ('closing', 'closing', '2026-12-30'), ('cancelled', 'cancelled', '2026-12-30')]) {
    test('clash seen while a $n TAP still has people on track', () {
      final old = tap('o', number: 'CL1-TAP-0001', status: st, to: to, bi: [active]);
      final neu = tap('n', status: 'pm', from: '2026-12-21', to: '2026-12-25');
      expect(PtwEngine.findClashes(neu, [old, neu], DateTime(2026, 12, 22, 9)), isNotEmpty);
    });
  }
  test('slackness limit looks at the new permit dates', () {
    final now = DateTime(2026, 12, 22, 9);
    final neu = tap('n', req: 'Slackness 30 km/h', from: '2027-01-04', to: '2027-01-06', kpA: '30', kpB: '30+400');
    final a = tap('a', number: '1', req: 'Slackness 30 km/h', from: '2027-01-05', to: '2027-01-08');
    final b = tap('b', number: '2', req: 'Slackness 30 km/h', from: '2027-01-05', to: '2027-01-08', kpA: '20', kpB: '20+400');
    expect(PtwEngine.slackOnSameDates('Slackness 30 km/h', neu, [a, b, neu], now), hasLength(2));
    final later = tap('l', from: '2027-01-10', to: '2027-01-12');
    expect(PtwEngine.slackOnSameDates('Slackness 30 km/h', later, [a, b], now), isEmpty);
  });
  test('controller refuses book-in without confirmed window', () async {
    final (c, b) = await remote({PtwRole.pic});
    final t = tap('tapzz1', number: 'CL1-TAP-0009', req: 'Cut line', win: [w(iso(DateTime.now()), '00:00', '23:59', 'planned')], opened: DateTime.now().millisecondsSinceEpoch);
    b.server[t.id] = RemotePermit(t, 1, updatedAt: b.now);
    await c.init();
    await expectLater(c.requestBookIn(permit: t, blockPost: 'P', blockNo: '1', blockStart: '08:00', blockEnd: '14:00', workers: '3'), throwsA(isA<PtwActionBlocked>()));
  });
  test('delta refresh stays on when permits contain drawings', () async {
    final (c, b) = await remote({PtwRole.pic});
    final img = 'data:image/png;base64,${'A' * 2000}';
    final t = tap('tapzz1', number: 'CL1-TAP-0009').copyWith(signatures: {'pm': SignatureRecord(name: 'X', role: 'PMP', timestamp: 1, imageBase64: img)});
    b.server[t.id] = RemotePermit(t, 1, updatedAt: b.now);
    // store as reference, like the server does
    final sent = <String, String>{};
    b.server[t.id] = RemotePermit(Permit.fromJson(LocalPermitRepository.externalizeImages(t.toJson(), sent) as Map<String, dynamic>), 1, updatedAt: b.now);
    b.images['CL1'] = sent;
    await c.init();
    final before = b.fetches;
    await c.pullChanges(); await c.pullChanges(); await c.pullChanges();
    expect(b.fetches - before, 0);
  });
  test('a change queued while another one is being sent is not lost', () async {
    final (c, b) = await remote({PtwRole.pic});
    final today = iso(DateTime.now());
    Permit open(String id) => tap(id, number: 'CL1-TAP-$id', opened: DateTime.now().millisecondsSinceEpoch, from: today, to: today, bi: [active]);
    for (final id in ['tapzz1', 'tapzz2']) {
      b.server[id] = RemotePermit(open(id), 1, updatedAt: b.now);
    }
    await c.init();
    c.setRole(PtwRole.pic);
    Permit cur(String id) => c.state.permits.firstWhere((p) => p.id == id);
    b.offline = true;
    await c.bookOut(permit: cur('tapzz1'));
    expect(c.state.outbox, hasLength(1));

    b.offline = false;
    b.gate = Completer();
    final sync = c.syncOutbox();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    // The second permit is booked out with no connection, mid-send.
    final second = c.bookOut(permit: cur('tapzz2'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    b.offline = true;
    b.gate!.complete();
    b.gate = null;
    await second;
    await sync;
    expect(c.state.outbox.map((e) => e.permit.id), contains('tapzz2'));
    b.offline = false;
    await c.syncOutbox();
    expect(c.state.outbox, isEmpty);
    for (final id in ['tapzz1', 'tapzz2']) {
      expect(b.server[id]!.permit.bookins.single.state, 'out', reason: id);
    }
  });

  test('a night shift runs into work of the next morning', () {
    final now = DateTime(2026, 12, 20, 9);
    final night = tap('o', number: 'CL1-TAP-0001', req: 'Cut line', to: '2026-12-21', win: [w('2026-12-21', '23:00', '02:00', 'planned')]);
    final next = tap('n', from: '2026-12-22', to: '2026-12-23');
    expect(PtwEngine.findClashes(next, [night], now), hasLength(1));
    final day = tap('o', number: 'CL1-TAP-0001', req: 'Cut line', to: '2026-12-21', win: [w('2026-12-21', '08:00', '14:00', 'planned')]);
    expect(PtwEngine.findClashes(next, [day], now), isEmpty);
  });

  test('a book-in after midnight belongs to the evening shift', () {
    final at = DateTime(2026, 12, 22, 0, 30);
    expect(PtwEngine.shiftDate(at, '23:00', '02:00'), '2026-12-21');
    expect(PtwEngine.shiftDate(at, '08:00', '14:00'), '2026-12-22');
    expect(PtwEngine.shiftDate(DateTime(2026, 12, 21, 23, 10), '23:00', '02:00'), '2026-12-21');
  });

  test('people inside a suspended or cancelled permit: PIC and PM get the task', () {
    final now = DateTime(2026, 12, 21, 9);
    for (final st in ['suspended', 'closing', 'cancelled']) {
      final p = tap('a', number: '1', status: st, bi: [active]);
      expect(PtwEngine.todoForRole(p, PtwRole.pic, [p], now), 'Book out now', reason: st);
      expect(PtwEngine.closureBlockReason(p, now), isNotNull);
    }
  });

  test('a KP that cannot be read is refused, and never hides a clash', () {
    expect(PtwEngine.validateKps(PermitType.tap, {'kpFrom': '12+000', 'kpTo': '12-300'}), contains('12-300'));
    expect(PtwEngine.validateKps(PermitType.tap, {'kpFrom': '12+000', 'kpTo': '12+300'}), isNull);
    final bad = tap('o', number: '1', kpA: '12-000', kpB: '12-300');
    expect(PtwEngine.findClashes(tap('n'), [bad], DateTime(2026, 12, 21, 9)), hasLength(1));
  });

  test('a new notice replaces the one signed for other KPs', () {
    final t = tap('a', req: 'Cut line');
    final enr = Permit(id: 'e', project: ProjectCode.cl1, type: PermitType.enr, tapId: 'a', status: 'approved', updated: 0, signatures: const {}, fields: {'tapScope': PtwEngine.tapScope(t.fields)});
    expect(PtwEngine.enrOf(t, [enr]), isNotNull);
    final moved = t.copyWith(fields: {...t.fields, 'kpTo': '15+000'});
    expect(PtwEngine.enrOf(moved, [enr]), isNull);
    expect(PtwEngine.enrTapFields(enr, moved)['kpTo'], '13+000', reason: 'prints what was signed');
  });

  test('the PIC requests: one signature for both boxes, straight to EHS', () async {
    SharedPreferences.setMockInitialValues({});
    final c = PtwController(LocalPermitRepository());
    await c.init();
    const sign = HandSignResult(imageBase64: 'img', isHandDrawn: false, pin: '1234');
    expect(c.state.role, PtwRole.pic);
    expect(c.state.availableRoles, isNot(contains(PtwRole.req)));

    c.setRole(PtwRole.ehs);
    const f = {'company': 'RME', 'dateFrom': '2026-12-20', 'dateTo': '2026-12-22', 'timeFrom': '08:00', 'timeTo': '16:00', 'ehsP': {'Cold work': ''}, 'ehsPhotos': {'Cold work': ['data:image/jpeg;base64,AAAA']}};
    await expectLater(c.submitNew(type: PermitType.gwp, fields: f, sign: sign), throwsA(isA<PtwAccessDenied>()));
    c.setRole(PtwRole.pic);
    final p = await c.submitNew(type: PermitType.gwp, fields: f, sign: sign);
    expect(p.status, 'ehs');
    expect(p.signatures['req']!.role, 'PIC');
    expect(p.signatures['pic']!.verificationCode, p.signatures['req']!.verificationCode);

    c.setRole(PtwRole.ehs);
    await c.reject(permit: p, reason: 'Missing MS', sign: sign);
    Permit cur() => c.state.permits.firstWhere((x) => x.id == p.id);
    expect(PtwEngine.todoForRole(cur(), PtwRole.pic, c.state.permits, DateTime.now()), 'Revise and resubmit');
    c.setRole(PtwRole.pic);
    await c.resubmitEdited(existing: cur(), updatedFields: f, sign: sign);
    expect(cur().status, 'ehs');
    expect(cur().signatures.keys, containsAll(['req', 'pic']));
  });

  test('only the PIC who requested books in and out', () async {
    SharedPreferences.setMockInitialValues({});
    final today = iso(DateTime.now());
    final p = tap('tapbk1', number: 'CL1-TAP-0009', opened: DateTime.now().millisecondsSinceEpoch, from: today, to: today)
        .copyWith(signatures: {'pic': const SignatureRecord(name: 'First PIC', role: 'PIC', timestamp: 1)});
    await LocalPermitRepository().savePermits([p]);
    final c = PtwController(LocalPermitRepository());
    await c.init();
    c.setRole(PtwRole.pic);
    Permit cur() => c.state.permits.single;
    Future<void> bookIn() => c.requestBookIn(permit: cur(), blockPost: 'P', blockNo: '1', blockStart: '00:00', blockEnd: '23:59', workers: '3');

    await c.setCurrentUserName('Second PIC');
    await expectLater(bookIn(), throwsA(isA<PtwActionBlocked>().having((e) => e.message, 'message', contains('First PIC'))));
    await c.setCurrentUserName(' First PIC ');
    await bookIn();
    c.setRole(PtwRole.pmp);
    await c.giveGoAhead(permit: cur(), sign: const HandSignResult(imageBase64: 'img', isHandDrawn: false, pin: '1234'));
    c.setRole(PtwRole.pic);
    await c.setCurrentUserName('Second PIC');
    await expectLater(c.bookOut(permit: cur()), throwsA(isA<PtwActionBlocked>()));
    await c.setCurrentUserName('First PIC');
    await c.bookOut(permit: cur());
    expect(cur().bookins.single.state, 'out');
  });

  test('the book-in task goes only to the PIC who requested', () {
    final now = DateTime(2026, 12, 21, 9);
    final p = tap('a', number: '1', req: 'Cut line', win: [w('2026-12-21', '08:00', '14:00', 'confirmed')])
        .copyWith(signatures: {'pic': const SignatureRecord(name: 'First PIC', role: 'PIC', timestamp: 1)});
    String? todo(String name) => PtwEngine.todoForRole(p, PtwRole.pic, [p], now, userName: name);
    expect(todo('First PIC'), startsWith('Book in'));
    expect(todo('Second PIC'), isNull);
    expect(PtwEngine.todosForRole([p], PtwRole.pic, [p], now, userName: 'Second PIC'), isEmpty);
  });

  test('the book-out task goes only to the PIC who requested', () {
    final now = DateTime(2026, 12, 21, 9);
    for (final st in ['open', 'suspended']) {
      final p = tap('a', number: '1', status: st, bi: [active])
          .copyWith(signatures: {'pic': const SignatureRecord(name: 'First PIC', role: 'PIC', timestamp: 1)});
      String? todo(String name) => PtwEngine.todoForRole(p, PtwRole.pic, [p], now, userName: name);
      expect(todo('First PIC'), startsWith('Book out'));
      expect(todo('Second PIC') ?? '', isNot(contains('ook out')));
    }
  });

  test('daily working time: required, 12 hours at most, may pass midnight', () {
    String? check(String? a, String? b) => PtwEngine.validateDailyTime({'timeFrom': a, 'timeTo': b});
    for (final (a, b) in [('08:00', '20:00'), ('20:00', '08:00'), ('23:30', '02:00')]) {
      expect(check(a, b), isNull, reason: '$a-$b');
    }
    for (final (a, b) in [('08:00', '08:00'), ('08:00', '20:01'), ('20:00', '08:30')]) {
      expect(check(a, b), contains('12 hours'), reason: '$a-$b');
    }
    expect(check('', '10:00'), contains('Time from'));
    expect(check('08:00', null), contains('Time from'));
  });

  test('PIC name and phone: own fields, printed together', () {
    expect(PtwEngine.picLabel({'pic': 'A. Sample', 'picPhone': '0100 000 0001'}), 'A. Sample / 0100 000 0001');
    expect(PtwEngine.picLabel({'pic': 'A. Sample / 0100 000 0001'}), 'A. Sample / 0100 000 0001', reason: 'older permits');
    expect(PtwEngine.splitPic({'pic': 'A. Sample / 0100 000 0001'}), ('A. Sample', '0100 000 0001'));
    expect(PtwEngine.splitPic({'pic': 'A. Sample', 'picPhone': '0100'}), ('A. Sample', '0100'));
    expect(PtwEngine.splitPic({'pic': 'A. / B. Sample'}), ('A. / B. Sample', ''));
    expect(PtwEngine.isPhone('0100 000 0001'), isTrue);
    expect(PtwEngine.isPhone('+20 100-000-0001'), isTrue);
    expect(PtwEngine.isPhone('٠١٠٠٠٠٠٠٠٠١'), isTrue);
    for (final bad in ['', '123', 'call me 0100000001', '0100+0000001']) {
      expect(PtwEngine.isPhone(bad), isFalse, reason: bad);
    }
  });

  test('attached photos are printed after the form, one per page', () async {
    const png = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    final permits = buildSamplePermits();
    pw.Font font(String f) => pw.Font.ttf(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync()));
    final img = pw.MemoryImage(base64Decode(png.split(',').last));
    final logos = PdfLogoBundle(alstom: img, rowad: img, cp: img, theme: pw.ThemeData.withFont(base: font('Roboto-Regular.ttf')));
    Future<int> pages(Permit p) async {
      final bytes = await PtwPdfService.buildPermitPdfBytes(permit: p, allPermits: permits, logosOverride: logos);
      return RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length;
    }

    for (final id in ['s1', 's3', 's5']) {
      final p = permits.firstWhere((x) => x.id == id);
      final before = await pages(p);
      final withPhotos = p.copyWith(fields: {
        ...p.fields,
        'workersPhotos': [png, png],
        'ehsPhotos': {'Excavation': [png], 'Hot work': ['data:image/jpeg;base64,AAAA']},
      });
      expect(await pages(withPhotos), before + 4, reason: '$id (an unreadable photo still gets its page)');
    }
  });

  test('continue as new permit: workers photos are copied, EHS permits are not', () async {
    SharedPreferences.setMockInitialValues({});
    final c = PtwController(LocalPermitRepository());
    await c.init();
    final p = c.state.permits.firstWhere((x) => x.id == 's1');
    c.startContinueAsNewPermit(p.copyWith(fields: {
      ...p.fields,
      'workersPhotos': ['data:image/png;base64,AA'],
      'ehsPhotos': {'Excavation': ['data:image/png;base64,AA']},
    }));
    expect(c.state.draftTemplateFields!['workersPhotos'], hasLength(1));
    expect(c.state.draftTemplateFields!.containsKey('ehsPhotos'), isFalse);
  });

  test('EHS permit on the form: its number, or that it is attached', () {
    const f = {
      'ehsP': {'Hot work': '', 'Excavation': 'EX-031', 'Other': 'Diving'},
      'ehsPhotos': {
        'Hot work': ['data:image/png;base64,AA'],
      },
    };
    expect(PdfFormShared.ehsPermitLabel(f, 'Hot work'), 'Hot work No. (attached)');
    expect(PdfFormShared.ehsPermitLabel(f, 'Excavation'), 'Excavation No. EX-031');
    expect(PdfFormShared.ehsPermitLabel(f, 'Other'), 'Other: Diving');
    expect(PdfFormShared.ehsPermitLabel(f, 'Lifting'), 'Lifting No. _____');
  });
}
