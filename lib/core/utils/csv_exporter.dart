import '../../data/models/permit_models.dart';
import '../../domain/ptw_engine.dart';
import '../config/ptw_config.dart';
import 'kp_parser.dart';

class RegisterRowData {
  const RegisterRowData({
    required this.permitId,
    required this.permitNo,
    required this.type,
    required this.companyPic,
    required this.location,
    required this.dates,
    required this.enrNoticeNo,
    required this.enrRequirement,
    required this.swapNo,
    required this.status,
    required this.opened,
    required this.closed,
  });

  final String permitId;
  final String permitNo;
  final String type;
  final String companyPic;
  final String location;
  final String dates;
  final String enrNoticeNo;
  final String enrRequirement;
  final String swapNo;
  final String status;
  final String opened;
  final String closed;

  List<String> toColumns() => [
        permitNo,
        type,
        companyPic,
        location,
        dates,
        enrNoticeNo,
        enrRequirement,
        swapNo,
        status,
        opened,
        closed,
      ];
}

abstract final class CsvRegisterExporter {
  static final RegExp _formulaStart = RegExp(r'^[=+\-@\t\r]');

  /// Prevents CSV/formula injection: a cell that starts with `=`, `+`, `-`,
  /// `@`, tab or CR is prefixed with `'` so spreadsheets treat it as text.
  static String neutralizeFormula(String v) =>
      _formulaStart.hasMatch(v) ? "'$v" : v;

  static const List<String> headers = [
    'Permit No.',
    'Type',
    'Company / PIC',
    'Location (KP / room)',
    'Dates',
    'ENR Notice No.',
    'ENR requirement',
    'SWAP No.',
    'Status',
    'Opened',
    'Closed',
  ];

  static List<RegisterRowData> buildRows({
    required ProjectCode project,
    required List<Permit> allPermits,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final issued = allPermits
        .where((p) => p.project == project && p.number != null && p.number!.isNotEmpty)
        .toList()
      ..sort((a, b) {
        // By type, then running number (LOT 1 numbers also name the sector).
        final t = a.type.code.compareTo(b.type.code);
        return t != 0
            ? t
            : PtwEngine.chronoOf(a.number).compareTo(PtwEngine.chronoOf(b.number));
      });

    return issued.map((p) {
      final enr = p.type == PermitType.tap ? PtwEngine.enrOf(p, allPermits) : null;
      final linkedTap = p.type == PermitType.enr && p.tapId != null
          ? allPermits.where((x) => x.id == p.tapId).firstOrNull
          : null;

      final enrTap = PtwEngine.enrTapFields(p, linkedTap);
      final location = switch (p.type) {
        PermitType.tap =>
          'KP ${p.strField('kpFrom')}–${p.strField('kpTo')} ${p.strField('track')}',
        PermitType.enr =>
          'KP ${enrTap['kpFrom'] ?? ''}–${enrTap['kpTo'] ?? ''}',
        _ => '${p.strField('building')} / ${p.strField('room')}',
      };

      final enrNo = p.type == PermitType.enr
          ? (p.number ?? '')
          : (enr?.number ?? '');
      final enrReq = p.type == PermitType.tap
          ? PtwEngine.enrSummaryLabel(p.fields)
          : (p.type == PermitType.enr
              ? PtwEngine.enrSummaryLabel(
                  p.fields,
                  trackOverride: (enrTap['track'] ?? p.strField('track')).toString(),
                )
              : '');

      final eff = PtwEngine.effectiveStatus(p, t);
      return RegisterRowData(
        permitId: p.id,
        permitNo: p.number ?? '',
        type: p.type.code,
        companyPic: '${PtwEngine.companyName(p.fields)} / ${PtwEngine.picLabel(p.fields)}',
        location: location,
        dates:
            '${PtwFormatters.fmtDateDmy(p.strField('dateFrom'))} – ${PtwFormatters.fmtDateDmy(p.strField('dateTo'))}',
        enrNoticeNo: enrNo,
        enrRequirement: enrReq,
        swapNo: p.strField('swap'),
        status: statusMeta(eff).label,
        opened: PtwFormatters.fmtDateTimeShort(p.openedAt),
        closed: PtwFormatters.fmtDateTimeShort(p.closedAt),
      );
    }).toList();
  }

  static String toCsv(List<RegisterRowData> rows, {bool includeUtf8Bom = false}) {
    String escapeCell(String v) => '"${neutralizeFormula(v).replaceAll('"', '""')}"';
    final lines = <String>[
      headers.map(escapeCell).join(','),
      ...rows.map((r) => r.toColumns().map(escapeCell).join(',')),
    ];
    final body = lines.join('\n');
    return includeUtf8Bom ? '\uFEFF$body' : body;
  }
}
