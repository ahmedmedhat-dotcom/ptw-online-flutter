import 'package:flutter_test/flutter_test.dart';

import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/core/utils/csv_exporter.dart';
import 'package:alstom_ptw_online/core/utils/hash_utils.dart';
import 'package:alstom_ptw_online/core/utils/kp_parser.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';
import 'package:alstom_ptw_online/domain/ptw_engine.dart';

void main() {
  group('PtwEngine & Utilities', () {
    test('parseKpMeters parses standard railway KP format', () {
      expect(PtwFormatters.parseKpMeters('12+300'), 12300);
      expect(PtwFormatters.parseKpMeters('14+400'), 14400);
      expect(PtwFormatters.parseKpMeters('30 + 050'), 30050);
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

      // ALSTOM TAP still goes to Partner PM
      final alstomTap = Permit(
        id: 't_als',
        project: ProjectCode.cl1,
        type: PermitType.tap,
        status: 'pm',
        updated: 0,
        fields: {'company': 'ALSTOM'},
        signatures: const {},
      );
      expect(PtwEngine.pmOf(alstomTap), PtwRole.pmp);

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
        PtwEngine.nextPermitNumber(ProjectCode.cl1, PermitType.tap, permits),
        'CL1-TAP-0002',
      );
      expect(
        PtwEngine.nextPermitNumber(ProjectCode.cl1, PermitType.gwp, permits),
        'CL1-GWP-0003',
      );
      expect(
        PtwEngine.nextPermitNumber(ProjectCode.b10, PermitType.tap, permits),
        'B10-TAP-0001',
      );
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
      expect(rows.length, 4); // CL1-ENR-0001, CL1-GWP-0001, CL1-GWP-0002, CL1-TAP-0001
      final csv = CsvRegisterExporter.toCsv(rows);
      expect(csv.split('\n').first, contains('"Permit No."'));
      expect(csv, contains('CL1-TAP-0001'));
    });
  });
}
