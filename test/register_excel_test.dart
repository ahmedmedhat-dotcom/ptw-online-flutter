import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/core/utils/excel_register.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';

Uint8List template(ProjectCode c) =>
    File(ExcelRegister.assetOf(c)).readAsBytesSync();

String part(List<int> xlsx, String name) => utf8.decode(
    ZipDecoder().decodeBytes(xlsx).findFile(name)!.readBytes()!);

/// The text of a cell of the first sheet ('' when empty).
String cell(String sheet, String ref) {
  final m = RegExp('<c r="$ref"[^>]*>(.*?)</c>', dotAll: true).firstMatch(sheet);
  final t = RegExp(r'<t[^>]*>(.*?)</t>', dotAll: true).firstMatch(m?.group(1) ?? '');
  return (t?.group(1) ?? '').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');
}

/// The saved result of a formula on the summary sheet.
String count(String sheet, String ref) =>
    RegExp('<c r="$ref"[^>]*><f>[^<]*</f><v>([^<]*)</v>').firstMatch(sheet)!.group(1)!;

void main() {
  final now = DateTime.now();
  final all = buildSamplePermits();
  Permit s(String id) => all.firstWhere((p) => p.id == id);
  const sheet1 = 'xl/worksheets/sheet1.xml';
  const sheet2 = 'xl/worksheets/sheet2.xml';

  test('each project has its own workbook, title and file name', () {
    for (final (code, title, file) in [
      (ProjectCode.cl1, 'CATLDP-LOT 1', 'ALS-LT1-GEN-OPC-PTW-REG-0001_RevB.xlsx'),
      (ProjectCode.cl2, 'CATLDP-LOT 2', 'CL2-PMG-Permit Register.xlsx'),
      (ProjectCode.cl3, 'CATLDP-LOT 3', 'CL3-PMG-Permit Register.xlsx'),
      (ProjectCode.b10, 'B10', 'B10-PMG-Permit Register.xlsx'),
    ]) {
      expect(ExcelRegister.fileNameOf(code), file);
      final out = ExcelRegister.fill(template(code), const []);
      expect(cell(part(out, sheet1), 'A1'), contains(title));
      expect(cell(part(out, sheet2), 'A1'), contains(title));
    }
  });

  test('a TAP with an ENR Notice fills every column on one line', () {
    final r = ExcelRegister.rows(
        project: ProjectCode.cl1, allPermits: all, now: now);
    final tap = r.firstWhere((x) => x.permitNo == s('s1').number);
    expect(tap.type, 'TAP');
    expect(tap.companyPic, 'RME / A. Samir / 0100 000 0001');
    expect(tap.location, 'KP 12+300–12+800 UP');
    expect(tap.dates, matches(r'^\d\d/\d\d/\d{4} – \d\d/\d\d/\d{4}$'));
    expect(tap.enrApprovalDate, matches(r'^\d\d/\d\d/\d{4}$'));
    expect(tap.enrRequirement, 'Slackness 30 km/h');
    expect(tap.swapNo, '–');
    expect(r.map((x) => x.type), everyElement(isIn(['TAP', 'GWP', 'SWAP'])),
        reason: 'the ENR Notice is part of its TAP');
  });

  test('values match the dropdowns of the workbook', () {
    final r = [
      for (final c in ProjectCode.values)
        ...ExcelRegister.rows(project: c, allPermits: all, now: now),
    ];
    expect(r.map((x) => x.status), everyElement(isIn(ExcelRegister.statuses)));
    expect(
        r.map((x) => x.enrRequirement),
        everyElement(isIn(
            ['None', 'Cut line', 'Slackness 8 km/h', 'Slackness 30 km/h'])));
  });

  test('register status follows the procedure', () {
    String st(Permit p, [List<Permit> others = const []]) =>
        ExcelRegister.statusOf(p, [p, ...others], now);
    final gwp = s('s3').copyWith(renewals: const []);
    for (final (status, label) in [
      ('ehs', 'Requested'),
      ('host', 'Requested'),
      ('rejected', 'Requested'),
      ('pm', 'Approved'),
      ('closing', 'Open'),
      ('suspended', 'Suspended'),
      ('closed', 'Closed'),
      ('cancelled', 'Cancelled'),
    ]) {
      expect(st(gwp.copyWith(status: status)), label, reason: status);
    }
    // Waiting for ENR: not approved yet.
    final tap = s('s1').copyWith(status: 'pm');
    expect(st(tap), 'Requested');
    final enr = all.firstWhere((p) => p.tapId == 's1');
    expect(st(tap, [enr]), 'Approved');
  });

  test('a cut line is written as in the dropdown, so the summary counts it', () {
    final tap = s('s1').copyWith(
        fields: {...s('s1').fields, 'enrReq': 'Cut line', 'track': 'UP'});
    final r = ExcelRegister.rows(
        project: ProjectCode.cl1, allPermits: [tap], now: now);
    expect(r.single.enrRequirement, 'Cut line');
    expect(r.single.enrApprovalDate, 'Pending');
    final out = part(ExcelRegister.fill(template(ProjectCode.cl1), r), sheet2);
    expect(count(out, 'E8'), '1');
  });

  test('both sheets are filled and the counts are saved', () {
    final r = ExcelRegister.rows(
        project: ProjectCode.cl1, allPermits: all, now: now);
    final out = ExcelRegister.fill(template(ProjectCode.cl1), r);
    final reg = part(out, sheet1), sum = part(out, sheet2);
    for (var i = 0; i < r.length; i++) {
      expect([for (final c in 'ABCDEFGHI'.split('')) cell(reg, '$c${i + 4}')],
          r[i].toColumns());
    }
    expect(cell(reg, 'A${r.length + 4}'), '');
    expect(count(sum, 'B11'), '${r.length}');
    expect(count(sum, 'E5'), '${r.where((x) => x.type == 'TAP').length}');
    for (var i = 0; i < 6; i++) {
      expect(count(sum, 'B${i + 5}'),
          '${r.where((x) => x.status == ExcelRegister.statuses[i]).length}');
    }
  });

  test('typed text cannot break the file or become a formula', () {
    const evil = '=1+1 <a> & "b"\u0001';
    final p = s('s3').copyWith(fields: {...s('s3').fields, 'room': evil});
    final r = ExcelRegister.rows(
        project: ProjectCode.cl1, allPermits: [p], now: now);
    final reg = part(ExcelRegister.fill(template(ProjectCode.cl1), r), sheet1);
    expect(cell(reg, 'D4'), endsWith('=1+1 <a> & "b"'));
    expect(reg, isNot(contains('<f>')));
  });

  test('more permits than the 300 lines of the workbook', () {
    final one = ExcelRegister.rows(
        project: ProjectCode.cl1, allPermits: all, now: now).first;
    final out = ExcelRegister.fill(
        template(ProjectCode.cl1), List.filled(350, one));
    final reg = part(out, sheet1), sum = part(out, sheet2);
    expect(cell(reg, 'A353'), one.permitNo);
    expect(RegExp(r'<row r="353"').allMatches(reg).length, 1);
    expect(reg, contains('I4:I353'));
    expect(sum, contains(r'$A$4:$A$353'));
    expect('$reg$sum', isNot(contains(r'$303')));
    expect(count(sum, 'B11'), '350');
    expect(part(out, 'xl/workbook.xml'), contains(r'$A$3:$I$353'));
  });
}
