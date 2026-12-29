import 'package:flutter_test/flutter_test.dart';

import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/core/utils/csv_exporter.dart';
import 'package:alstom_ptw_online/core/utils/hash_utils.dart';
import 'package:alstom_ptw_online/core/utils/kp_parser.dart';
import 'package:alstom_ptw_online/core/utils/site_brief_formatter.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';
import 'package:alstom_ptw_online/domain/ptw_engine.dart';

void main() {
  group('PtwEngine & Utilities', () {
    test('parseKpMeters parses standard railway KP, plain km, KP prefix, and Arabic digits', () {
      expect(PtwFormatters.parseKpMeters('12+300'), 12300);
      expect(PtwFormatters.parseKpMeters('14+400'), 14400);
      expect(PtwFormatters.parseKpMeters('30 + 050'), 30050);
      expect(PtwFormatters.parseKpMeters('12'), 12000);
      expect(PtwFormatters.parseKpMeters('14'), 14000);
      expect(PtwFormatters.parseKpMeters('KP 12.5'), 12500);
      expect(PtwFormatters.parseKpMeters('١٢'), 12000);
      expect(PtwFormatters.parseKpMeters('١٤'), 14000);
      expect(PtwFormatters.parseKpMetersOrNull('0'), 0);
      expect(PtwFormatters.parseKpMetersOrNull(''), isNull);
    });

    test('pmOf routes TAP, ENR, GWP, and SWAP correctly', () {
      final permits = buildSamplePermits();
      final tap = permits.firstWhere((p) => p.id == 's1');
      final enr = permits.firstWhere((p) => p.id == 's2');
      final gwpAlstom = permits.firstWhere((p) => p.id == 's3');
      final swapHostRme = permits.firstWhere((p) => p.id == 's5');

      expect(PtwEngine.pmOf(tap), PtwRole.pmp);
      expect(PtwEngine.pmOf(enr), PtwRole.pmp);
      expect(PtwEngine.pmOf(gwpAlstom), PtwRole.pma);
      expect(PtwEngine.pmOf(swapHostRme), PtwRole.pmp);

      // A TAP goes to the PM of the company doing the work
      final alstomTap = Permit(
        id: 't_als',
        project: ProjectCode.cl1,
        type: PermitType.tap,
        status: 'pm',
        updated: 0,
        fields: {'company': 'ALSTOM'},
        signatures: const {},
      );
      expect(PtwEngine.pmOf(alstomTap), PtwRole.pma);
      // Issued before this rule: stays with the PM who signed the issue.
      const issued = SignatureRecord(name: 'P', role: 'PMP', timestamp: 1);
      expect(PtwEngine.pmOf(alstomTap.copyWith(signatures: {'pm': issued})),
          PtwRole.pmp);
      // An ENR Notice belongs to the PM who sent it.
      Permit enrBy(String role) => alstomTap.copyWith(signatures: {
            'pm': SignatureRecord(name: 'P', role: role, timestamp: 1),
          });
      expect(PtwEngine.pmOf(enrBy('PMA')), PtwRole.pma);

      // Subcontractor GWP working for ALSTOM goes to ALSTOM PM
      final subGwp = Permit(
        id: 'g_sub',
        project: ProjectCode.cl1,
        type: PermitType.gwp,
        status: 'pm',
        updated: 0,
        fields: {'company': 'Subcontractor', 'workFor': 'ALSTOM'},
        signatures: const {},
      );
      expect(PtwEngine.pmOf(subGwp), PtwRole.pma);
    });

    test('nextPermitNumber increments sequentially per project and type', () {
      final permits = buildSamplePermits();
      expect(
        PtwEngine.nextPermitNumber(ProjectCode.cl1, PermitType.tap, permits,
            fields: {'numCode': 'Sec02'}),
        'ALS-LT1-Sec02-OPC-TAP-FRM-0002',
      );
      expect(
        PtwEngine.nextPermitNumber(ProjectCode.cl1, PermitType.gwp, permits,
            fields: {'numCode': 'EIS01'}),
        'ALS-LT1-EIS01-OPC-GWP-FRM-0003',
      );
      expect(
        PtwEngine.nextPermitNumber(ProjectCode.cl1, PermitType.swap, permits,
            fields: {'numCode': 'L001'}),
        'ALS-LT1-L001-OPC-SWAP-FRM-0001',
      );
      expect(
        PtwEngine.nextPermitNumber(ProjectCode.cl1, PermitType.enr, permits),
        'CL1-ENR-0002',
      );
      expect(
        PtwEngine.nextPermitNumber(ProjectCode.b10, PermitType.tap, permits),
        'B10-TAP-0001',
      );
    });

    test('LOT 1 numbers continue after permits numbered the old way', () {
      final permits = [
        for (final p in buildSamplePermits())
          if (p.id == 's1') p.copyWith(number: 'CL1-TAP-0007') else p,
      ];
      expect(
        PtwEngine.nextPermitNumber(ProjectCode.cl1, PermitType.tap, permits,
            fields: {'numCode': 'Sec01'}),
        'ALS-LT1-Sec01-OPC-TAP-FRM-0008',
      );
      // A request sent before the code was asked for keeps the old format.
      expect(
        PtwEngine.nextPermitNumber(ProjectCode.cl1, PermitType.tap, permits),
        'CL1-TAP-0008',
      );
    });

    test('LOT 1 sector / building code is checked and tidied', () {
      String? tap(String s) => PtwEngine.numberCode(PermitType.tap, s);
      String? room(String s) => PtwEngine.numberCode(PermitType.gwp, s);
      expect([tap('Sec01'), tap(' sec 1 '), tap('SEC12')], ['Sec01', 'Sec01', 'Sec12']);
      expect([tap(''), tap('01'), tap('EIS01'), tap('Sec123'), tap('Secxx')],
          everyElement(isNull));
      expect([room('eis1'), room('SER02'), room('L12'), room('L-003')],
          ['EIS01', 'SER02', 'L012', 'L003']);
      expect([room('Sec01'), room('Building 1'), room('EIS001')], everyElement(isNull));
      expect(PtwEngine.asksNumberCode(ProjectCode.cl1, PermitType.gwp), isTrue);
      expect(PtwEngine.asksNumberCode(ProjectCode.cl1, PermitType.enr), isFalse);
      expect(PtwEngine.asksNumberCode(ProjectCode.cl2, PermitType.tap), isFalse);
    });

    test('findClashes detects overlapping TAP KPs & tracks and GWP rooms', () {
      final now = DateTime.now();
      final permits = buildSamplePermits(now);
      final openTap = permits.firstWhere((p) => p.id == 's1'); // KP 12+300..12+800 UP

      final clashingTap = Permit(
        id: 'clash_tap',
        project: ProjectCode.cl1,
        type: PermitType.tap,
        status: 'pm',
        updated: now.millisecondsSinceEpoch,
        fields: {
          'track': 'Both',
          'kpFrom': '12+600',
          'kpTo': '13+000',
          'dateFrom': openTap.strField('dateFrom'),
          'dateTo': openTap.strField('dateTo'),
        },
        signatures: const {},
      );

      final clashes = PtwEngine.findClashes(clashingTap, permits, now);
      expect(clashes.map((c) => c.id), contains('s1'));

      final nonClashingTap = clashingTap.copyWith(
        fields: {
          ...clashingTap.fields,
          'track': 'DOWN',
        },
      );
      expect(PtwEngine.findClashes(nonClashingTap, permits, now), isEmpty);
    });

    test('Appendix 4 500m warning triggers only for Slackness 30 km/h > 500m', () {
      expect(
        PtwEngine.slackness30LengthWarning({
          'enrReq': 'Slackness 30 km/h',
          'length': '650',
        }),
        isNotNull,
      );
      expect(
        PtwEngine.slackness30LengthWarning({
          'enrReq': 'Slackness 30 km/h',
          'length': '500',
        }),
        isNull,
      );
      expect(
        PtwEngine.slackness30LengthWarning({
          'enrReq': 'Slackness 30 km/h',
          'kpFrom': '12',
          'kpTo': '14',
        }),
        isNotNull,
      );
      expect(
        PtwEngine.slackness30LengthWarning({
          'enrReq': 'Slackness 8 km/h',
          'length': '900',
        }),
        isNull,
      );
    });

    test('h53, pinHash, and 6-char verificationCode are deterministic', () {
      final p1 = PtwHashUtils.pinHash('A. Samir', '1234');
      final p2 = PtwHashUtils.pinHash('  a. samir ', '1234');
      expect(p1, p2);
      expect(p1.length, 14);

      final v = PtwHashUtils.verificationCode(
        formFields: {'desc': 'Test'},
        signerName: 'K. Fathy',
        signerRole: 'REQ',
        timestampMs: 1700000000000,
      );
      expect(v.length, 6);
      expect(v, RegExp(r'^[0-9A-F]{6}$').stringMatch(v));
    });

    test('CSV exporter builds exact 11 columns for issued CL1 permits', () {
      final permits = buildSamplePermits();
      final rows = CsvRegisterExporter.buildRows(
        project: ProjectCode.cl1,
        allPermits: permits,
      );
      expect(rows.length, 4); // one ENR Notice, two GWPs, one TAP
      final csv = CsvRegisterExporter.toCsv(rows);
      expect(csv.split('\n').first, contains('"Permit No."'));
      expect(csv, contains('ALS-LT1-Sec01-OPC-TAP-FRM-0001'));
    });

    test('validatePermitDateRange enforces 30 days max duration', () {
      expect(PtwEngine.validatePermitDateRange('2026-12-01', '2026-12-31'), isNull);
      expect(PtwEngine.validatePermitDateRange('2026-12-01', '2027-01-01'), isNotNull);
      expect(PtwEngine.validatePermitDateRange('2026-12-10', '2026-12-09'), isNotNull);
    });

    test('overnight Daily ENR Window anchors to start date and ends next day', () {
      final start = PtwEngine.windowStartDateTime('2026-12-08', '23:00')!;
      final end = PtwEngine.windowEndDateTime('2026-12-08', '23:00', '02:00')!;
      expect(start, DateTime(2026, 12, 8, 23, 0));
      expect(end, DateTime(2026, 12, 9, 2, 0));
      expect(end.difference(start).inHours, 3);
    });

    test('generateDailyWindows respects working days, excludes Friday and excludedDates', () {
      // 2026-12-08 is Tue .. 2026-12-12 is Sat (2026-12-11 is Fri)
      final tap = Permit(
        id: 't_daily',
        project: ProjectCode.cl1,
        type: PermitType.tap,
        status: 'open',
        updated: 0,
        fields: {
          'enrReq': 'Cut line',
          'dateFrom': '2026-12-08',
          'dateTo': '2026-12-12',
          'timeFrom': '01:00',
          'timeTo': '04:00',
          'workDays': [6, 7, 1, 2, 3, 4],
          'excludedDates': ['2026-12-09'],
        },
        signatures: const {},
      );
      final windows = PtwEngine.generateDailyWindows(tap, null);
      expect(windows.map((w) => w.date).toList(), [
        '2026-12-08',
        '2026-12-10',
        '2026-12-12',
      ]);
      expect(windows.every((w) => w.plannedStart == '01:00' && w.plannedEnd == '04:00'), isTrue);
    });

    test('Daily ENR tasks surface at D-1, block book-in when overdue/unconfirmed, and support weekly renewal', () {
      final tap = Permit(
        id: 't_enr_flow',
        project: ProjectCode.cl1,
        type: PermitType.tap,
        number: 'CL1-TAP-0099',
        status: 'open',
        openedAt: DateTime(2026, 12, 7, 8).millisecondsSinceEpoch,
        updated: 0,
        fields: {
          'enrReq': 'Slackness 8 km/h',
          'dateFrom': '2026-12-08',
          'dateTo': '2026-12-10',
          'timeFrom': '09:00',
          'timeTo': '12:00',
        },
        signatures: const {},
        dailyWindows: const [
          DailyEnrWindow(
            id: 'dw1',
            date: '2026-12-08',
            plannedStart: '09:00',
            plannedEnd: '12:00',
            requestType: 'Slackness 8 km/h',
            status: 'planned',
          ),
        ],
      );

      expect(PtwEngine.supportsWeeklyRenewal(tap), isTrue);

      // D-1 trigger within 24h before 2026-12-08 09:00 surfaces to PIC first
      final dMinusOne = DateTime(2026, 12, 7, 10, 0);
      expect(
        PtwEngine.todoForRole(tap, PtwRole.pic, [tap], dMinusOne),
        contains('Request daily ENR'),
      );
      expect(PtwEngine.todoForRole(tap, PtwRole.pmp, [tap], dMinusOne), isNull);

      // Once PIC requests the window, PM receives Confirm daily ENR task
      final requestedTap = tap.copyWith(
        dailyWindows: [
          tap.dailyWindows.first.copyWith(status: 'requested'),
        ],
      );
      expect(
        PtwEngine.todoForRole(requestedTap, PtwRole.pmp, [requestedTap], dMinusOne),
        contains('Confirm daily ENR'),
      );

      // Unconfirmed blocks book-in
      final workMorning = DateTime(2026, 12, 8, 9, 0);
      expect(PtwEngine.bookInBlockReason(tap, workMorning), isNotNull);

      // Cancelled-by-ENR day is skipped by slackActive
      final cancelledTap = tap.copyWith(
        dailyWindows: [
          tap.dailyWindows.first.copyWith(status: 'cancelled-enr', cancelReason: 'Train delay'),
        ],
      );
      expect(
        PtwEngine.slackActive('Slackness 8 km/h', ProjectCode.cl1, [cancelledTap], workMorning),
        isEmpty,
      );

      // Active past end time triggers OVERDUE and blocks book-in
      final activeLate = tap.copyWith(
        dailyWindows: [
          tap.dailyWindows.first.copyWith(status: 'active'),
        ],
      );
      final afternoon = DateTime(2026, 12, 8, 13, 0);
      expect(
        PtwEngine.todoForRole(activeLate, PtwRole.pic, [activeLate], afternoon),
        startsWith('OVERDUE:'),
      );
      expect(PtwEngine.bookInBlockReason(activeLate, afternoon), isNotNull);
    });

    test('Permit JSON round-trip preserves dailyWindows and portal signatures', () {
      final orig = Permit(
        id: 'p_rt',
        project: ProjectCode.cl1,
        type: PermitType.enr,
        number: 'CL1-ENR-0010',
        status: 'approved',
        updated: 1700000000000,
        ehsNotes: 'Maintain 2m safety barrier at night',
        fields: {'portalToken': 'tok1', 'portalAccessCode': '4321'},
        signatures: const {},
        endorse: const EnrEndorsement(
          name: 'Eng. Res',
          date: '08/12/2026',
          timestamp: 1700000000000,
          signatureBase64: 'data:image/png;base64,AAA',
          verificationCode: '123ABC',
          channel: 'qr-portal',
        ),
        approval: const EnrApproval(
          name: 'Eng. Track',
          date: '08/12/2026',
          timestamp: 1700000005000,
          decision: 'Approved',
          signatureBase64: 'data:image/png;base64,BBB',
          verificationCode: '456DEF',
          enrRefNo: 'ENR-REF-99',
          channel: 'qr-portal',
        ),
        dailyWindows: const [
          DailyEnrWindow(
            id: 'dw1',
            date: '2026-12-08',
            plannedStart: '09:00',
            plannedEnd: '12:00',
            requestType: 'Cut line',
            status: 'handed-back',
            handbackNote: 'Line handed back',
          ),
        ],
      );
      final decoded = Permit.fromJson(orig.toJson());
      expect(decoded.ehsNotes, 'Maintain 2m safety barrier at night');
      expect(decoded.endorse?.channel, 'qr-portal');
      expect(decoded.endorse?.verificationCode, '123ABC');
      expect(decoded.approval?.enrRefNo, 'ENR-REF-99');
      expect(decoded.dailyWindows.single.handbackNote, 'Line handed back');
    });

    test('Cut line on UP/DOWN auto-applies Slackness 8 km/h on adjacent track & counts in Appendix 4', () {
      expect(PtwEngine.adjacentTrack('UP'), 'DOWN');
      expect(PtwEngine.adjacentTrack('DOWN'), 'UP');
      expect(PtwEngine.adjacentTrack('Both'), isNull);

      expect(
        PtwEngine.enrOptionLabel('Cut line', track: 'UP'),
        'Cut line (UP) + Slackness 8 km/h (DOWN)',
      );
      expect(
        PtwEngine.enrOptionLabel('Cut line', track: ''),
        'Cut line + Slackness 8 km/h (adj. track)',
      );
      expect(
        PtwEngine.enrOptionLabel('Slackness 8 km/h', track: 'UP'),
        'Slackness 8 km/h (only)',
      );
      expect(
        PtwEngine.enrSummaryLabel({'enrReq': 'Cut line', 'track': 'UP'}),
        'Cut line (UP) + Slackness 8 km/h (DOWN)',
      );
      expect(
        PtwEngine.enrSummaryLabel({'enrReq': 'Slackness 8 km/h', 'track': 'UP'}),
        'Slackness 8 km/h',
      );

      final now = DateTime(2026, 12, 9, 10, 0);
      final cutLineUp = Permit(
        id: 't_cl_up',
        project: ProjectCode.cl1,
        type: PermitType.tap,
        number: 'CL1-TAP-0050',
        status: 'open',
        openedAt: now.millisecondsSinceEpoch,
        updated: now.millisecondsSinceEpoch,
        fields: {
          'enrReq': 'Cut line',
          'track': 'UP',
          'kpFrom': '10+000',
          'kpTo': '10+500',
          'dateFrom': '2026-12-09',
          'dateTo': '2026-12-10',
        },
        signatures: const {},
      );
      final cutLineBoth = Permit(
        id: 't_cl_both',
        project: ProjectCode.cl1,
        type: PermitType.tap,
        number: 'CL1-TAP-0051',
        status: 'open',
        openedAt: now.millisecondsSinceEpoch,
        updated: now.millisecondsSinceEpoch,
        fields: {...cutLineUp.fields, 'track': 'Both'},
        signatures: const {},
      );
      final downWork = Permit(
        id: 't_down_work',
        project: ProjectCode.cl1,
        type: PermitType.tap,
        status: 'pm',
        updated: now.millisecondsSinceEpoch,
        fields: {
          'track': 'DOWN',
          'kpFrom': '10+200',
          'kpTo': '10+400',
          'dateFrom': '2026-12-09',
          'dateTo': '2026-12-10',
        },
        signatures: const {},
      );

      // Single-track Cut line counts toward Appendix 4 Slackness 8 km/h; Both does not
      expect(
        PtwEngine.slackActive('Slackness 8 km/h', ProjectCode.cl1, [cutLineUp, cutLineBoth], now)
            .map((p) => p.id)
            .toList(),
        ['t_cl_up'],
      );
      // Cross-track clash detected because Cut line on UP affects adjacent DOWN
      expect(
        PtwEngine.findClashes(downWork, [cutLineUp], now).map((p) => p.id),
        contains('t_cl_up'),
      );
      expect(
        PtwEngine.defaultHandbackNote(cutLineUp),
        'Line handed back (UP) & 8 km/h slackness lifted (DOWN)',
      );

      final brief = SiteBriefFormatter.buildDailyBrief(
        project: ProjectCode.cl1,
        permits: [cutLineUp],
        now: now,
      );
      expect(brief, contains('8 km/h (1/2)'));
      expect(brief, contains('Cut line (UP) + Slackness 8 km/h (DOWN)'));
    });
    test('todosForRole matches todoForRole for every permit and role', () {
      final now = DateTime.now();
      final permits = buildSamplePermits(now);
      for (final role in PtwRole.values) {
        final batch = PtwEngine.todosForRole(permits, role, permits, now);
        for (final p in permits) {
          expect(batch[p.id], PtwEngine.todoForRole(p, role, permits, now),
              reason: '${p.id} as ${role.name}');
        }
      }
    });
  });
}
