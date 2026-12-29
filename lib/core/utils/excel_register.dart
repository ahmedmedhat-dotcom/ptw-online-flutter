import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../data/models/permit_models.dart';
import '../../domain/ptw_engine.dart';
import '../config/ptw_config.dart';
import 'csv_exporter.dart';
import 'kp_parser.dart';

/// One line of the "Permit Register" sheet, in the order of its columns.
class ExcelRegisterRow {
  const ExcelRegisterRow({
    required this.permitNo,
    required this.type,
    required this.companyPic,
    required this.location,
    required this.dates,
    required this.enrApprovalDate,
    required this.enrRequirement,
    required this.swapNo,
    required this.status,
  });

  final String permitNo;
  final String type;
  final String companyPic;
  final String location;
  final String dates;
  final String enrApprovalDate;
  final String enrRequirement;
  final String swapNo;
  final String status;

  List<String> toColumns() => [
        permitNo,
        type,
        companyPic,
        location,
        dates,
        enrApprovalDate,
        enrRequirement,
        swapNo,
        status,
      ];
}

/// Fills the official Excel register of a project (Annex D of the procedure):
/// `assets/register/` holds the workbook of each project as issued; only the
/// register lines and the results of the summary formulas are written.
abstract final class ExcelRegister {
  static const statuses = [
    'Requested', 'Approved', 'Open', 'Suspended', 'Closed', 'Cancelled', //
  ];

  static const _none = '–';
  static const _firstRow = 4;
  static const _templateLastRow = 303;

  static String assetOf(ProjectCode c) => 'assets/register/${c.name}.xlsx';

  static String fileNameOf(ProjectCode c) => c == ProjectCode.cl1
      ? 'ALS-LT1-GEN-OPC-PTW-REG-0001_RevB.xlsx'
      : '${kProjects[c]!.prefix}-PMG-Permit Register.xlsx';

  /// The six register statuses of the procedure (sections 5 and 11).
  static String statusOf(Permit p, List<Permit> all, DateTime now) {
    switch (PtwEngine.effectiveStatus(p, now)) {
      case 'pm':
        // Validated by everyone; a TAP also needs the approval of ENR.
        final ready = !PtwEngine.needsEnr(p) ||
            PtwEngine.enrOf(p, all)?.status == 'approved';
        return ready ? 'Approved' : 'Requested';
      case 'open' || 'expired' || 'closing':
        return 'Open'; // until the Permit Manager closes it
      case 'suspended' || 'overdue':
        return 'Suspended';
      case 'closed':
        return 'Closed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Requested';
    }
  }

  static String _enrApprovalDate(Permit p, List<Permit> all) {
    if (!PtwEngine.needsEnr(p)) return _none;
    final enr = PtwEngine.enrOf(p, all);
    final a = enr?.approval;
    if (a == null || enr!.status != 'approved') return 'Pending';
    return a.date.isNotEmpty
        ? PtwFormatters.fmtDateDmy(a.date, fallback: a.date)
        : PtwFormatters.fmtEpochDmy(a.timestamp);
  }

  /// Issued permits by number, then the requests that have no number yet.
  /// The ENR Notice is part of its TAP and has no line of its own.
  static List<ExcelRegisterRow> rows({
    required ProjectCode project,
    required List<Permit> allPermits,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final byId = {for (final p in allPermits) p.id: p};
    final issued = [
      for (final r in CsvRegisterExporter.buildRows(
          project: project, allPermits: allPermits, now: t))
        if (byId[r.permitId]!.type != PermitType.enr) byId[r.permitId]!,
    ];
    int sent(Permit p) => p.signatures['req']?.timestamp ?? p.updated;
    final requests = [
      for (final p in allPermits)
        if (p.project == project &&
            p.type != PermitType.enr &&
            (p.number ?? '').isEmpty)
          p,
    ]..sort((a, b) => sent(a).compareTo(sent(b)));

    return [
      for (final p in [...issued, ...requests])
        ExcelRegisterRow(
          permitNo: p.displayLabel,
          type: p.type.code,
          companyPic:
              '${PtwEngine.companyName(p.fields)} / ${PtwEngine.picLabel(p.fields)}',
          location: p.type == PermitType.tap
              ? 'KP ${p.strField('kpFrom')}–${p.strField('kpTo')} ${p.strField('track')}'
              : '${p.strField('building')} / ${p.strField('room')}',
          dates:
              '${PtwFormatters.fmtDateDmy(p.strField('dateFrom'))} – ${PtwFormatters.fmtDateDmy(p.strField('dateTo'))}',
          enrApprovalDate: _enrApprovalDate(p, allPermits),
          // As in the dropdown: the summary sheet counts these exact words.
          enrRequirement: PtwEngine.needsEnr(p) ? p.strField('enrReq') : 'None',
          swapNo: p.strField('swap').isEmpty ? _none : p.strField('swap'),
          status: statusOf(p, allPermits, t),
        ),
    ];
  }

  static Uint8List fill(Uint8List template, List<ExcelRegisterRow> rows) {
    final last = math.max(_templateLastRow, _firstRow + rows.length - 1);
    final out = Archive();
    for (final f in ZipDecoder().decodeBytes(template)) {
      if (!f.isFile) continue;
      final bytes = f.readBytes()!;
      final edit = switch (f.name) {
        'xl/worksheets/sheet1.xml' => (String x) => _register(x, rows, last),
        'xl/worksheets/sheet2.xml' => (String x) => _summary(x, rows, last),
        'xl/workbook.xml' => (String x) => _extend(x, last),
        _ => null,
      };
      out.addFile(ArchiveFile.bytes(
        f.name,
        edit == null ? bytes : utf8.encode(edit(utf8.decode(bytes))),
      ));
    }
    return ZipEncoder().encodeBytes(out);
  }

  /// Ranges that end at the last line of the workbook follow the last permit.
  static String _extend(String xml, int last) => last == _templateLastRow
      ? xml
      : xml.replaceAllMapped(
          RegExp('(:\\\$?[A-I]\\\$?)$_templateLastRow\\b'),
          (m) => '${m[1]}$last',
        );

  static final _rowPattern =
      RegExp(r'<row r="(\d+)"[^>]*>.*?</row>', dotAll: true);

  static String _register(String xml, List<ExcelRegisterRow> rows, int last) {
    final styles = <int, List<String>>{};
    String line(int r) {
      final cells = rows[r - _firstRow].toColumns();
      // The banding of the workbook: even and odd lines.
      final s = styles[_firstRow + (r - _firstRow) % 2]!;
      final b = StringBuffer(
          '<row r="$r" ht="${_height(cells)}" customHeight="1">');
      for (var i = 0; i < cells.length; i++) {
        b.write('<c r="${String.fromCharCode(65 + i)}$r" s="${s[i]}" '
            't="inlineStr"><is><t xml:space="preserve">${_esc(cells[i])}</t></is></c>');
      }
      return (b..write('</row>')).toString();
    }

    for (final m in _rowPattern.allMatches(xml)) {
      final r = int.parse(m[1]!);
      if (r == _firstRow || r == _firstRow + 1) {
        styles[r] = [
          for (final c in RegExp(r'<c r="[A-I]\d+" s="(\d+)"').allMatches(m[0]!))
            c[1]!,
        ];
      }
    }
    final filled = xml.replaceAllMapped(_rowPattern, (m) {
      final r = int.parse(m[1]!);
      return r < _firstRow || r >= _firstRow + rows.length ? m[0]! : line(r);
    });
    final extra = StringBuffer();
    for (var r = _templateLastRow + 1; r <= last; r++) {
      extra.write(line(r));
    }
    return _extend(filled, last)
        .replaceFirst('</sheetData>', '$extra</sheetData>');
  }

  /// Excel recalculates the counts when it opens the file; they are also saved
  /// so that previews (phone, mail) show them.
  static String _summary(String xml, List<ExcelRegisterRow> rows, int last) {
    int status(String s) => rows.where((r) => r.status == s).length;
    int type(String t) => rows.where((r) => r.type == t).length;
    final counts = {
      for (var i = 0; i < statuses.length; i++) 'B${i + 5}': status(statuses[i]),
      'B11': rows.length,
      'E5': type('TAP'),
      'E6': type('GWP'),
      'E7': type('SWAP'),
      'E8': rows
          .where((r) =>
              r.enrRequirement == 'Cut line' ||
              r.enrRequirement.startsWith('Slackness'))
          .length,
    };
    return _extend(xml, last).replaceAllMapped(
      RegExp(r'(<c r="([A-Z]+\d+)"[^>]*><f>[^<]*</f>)<v>[^<]*</v>'),
      (m) => '${m[1]}<v>${counts[m[2]] ?? ''}</v>',
    );
  }

  /// Column widths of the workbook, in characters.
  static const _widths = [30, 11, 22, 24, 18, 28, 20, 26, 15];

  /// Tall enough for the longest cell, which wraps inside its column.
  static int _height(List<String> cells) {
    var lines = 1;
    for (var i = 0; i < cells.length; i++) {
      lines = math.max(lines, (cells[i].length / (_widths[i] - 2)).ceil());
    }
    return lines == 1 ? 20 : math.min(400, 8 + lines * 14);
  }

  static String _esc(String s) => s
      .replaceAll(RegExp('[\u0000-\u0008\u000B\u000C\u000E-\u001F\uFFFE\uFFFF]'), '')
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}
