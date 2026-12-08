import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/config/ptw_config.dart';
import '../core/services/image_compressor.dart';
import '../core/utils/kp_parser.dart';
import '../data/models/permit_models.dart';
import '../domain/ptw_engine.dart';
import 'form_shared.dart';
import 'official_form_styles.dart';

abstract final class EnrPdfBuilder {
  static void build(
    pw.Document doc, {
    required Permit permit,
    required List<Permit> allPermits,
    required PdfLogoBundle logos,
  }) {
    final proj = kProjects[permit.project]!;
    final f = permit.fields;
    final linkedTap = permit.tapId != null
        ? allPermits.where((x) => x.id == permit.tapId).firstOrNull
        : null;
    final tf = linkedTap?.fields ?? const <String, dynamic>{};

    final en = permit.endorse;
    final ap = permit.approval;
    final isReturned =
        en != null && (en.result == 'Returned' || permit.status == 'returned');
    final isRecommended = en != null && !isReturned;

    final decision = ap != null
        ? (ap.decision.isNotEmpty
            ? ap.decision
            : (permit.status == 'approved'
                ? (ap.conditions.isNotEmpty ? 'Approved with conditions' : 'Approved')
                : (permit.status == 'enr-rejected' ? 'Rejected' : '')))
        : '';

    final announce = (f['announce'] ?? '').toString();
    final announceYes = announce == 'Yes' || announce.startsWith('Yes');
    final announceNo = announce == 'No' || announce.startsWith('No');
    final requested = (f['requested'] ?? '').toString();
    final track = (tf['track'] ?? '').toString();
    final approvedPhoto = PtwImageHelper.decodeDataUrl(ap?.photoBase64);

    final linkedTapText = linkedTap?.number ??
        (linkedTap?.ref != null
            ? 'Request ${linkedTap!.ref}'
            : '${proj.prefix}-TAP-______');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: OfficialFormStyles.pageMargin,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            ...PdfFormShared.sheetHeader(
              permit: permit,
              logos: logos,
              pageNumber: 1,
              totalPages: 1,
            ),
            PdfFormShared.gridRow([
              (
                8,
                PdfFormShared.labelValue(
                  'Linked TAP No. (completed): ',
                  linkedTapText,
                ),
                null,
              ),
              (
                4,
                PdfFormShared.labelValue(
                  'Date: ',
                  PtwFormatters.fmtEpochDmy(permit.signatures['pm']?.timestamp),
                ),
                null,
              ),
            ]),
            PdfFormShared.fullWidthBar(
              'PART 1 · REQUEST (prepared by the Permit Manager)',
            ),
            PdfFormShared.gridRow([
              (
                12,
                pw.Text(
                  'To: Mr. ENR Resident Engineer',
                  style: OfficialFormStyles.baseText(size: 7.8),
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (4, PdfFormShared.labelValue('Line / section: ', tf['line']?.toString()), null),
              (4, PdfFormShared.labelValue('Station(s): ', tf['station']?.toString()), null),
              (
                4,
                pw.Wrap(
                  spacing: 6,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    pw.Text('Track:', style: OfficialFormStyles.baseText(size: 7.8)),
                    for (final trOpt in const ['UP', 'DOWN', 'Both'])
                      PdfFormShared.checkBox(track == trOpt, trOpt),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (2, pw.Text('From KP:', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (2, pw.Text(tf['kpFrom']?.toString() ?? '', style: OfficialFormStyles.valueText(size: 7.8)), null),
              (2, pw.Text('To KP:', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (2, pw.Text(tf['kpTo']?.toString() ?? '', style: OfficialFormStyles.valueText(size: 7.8)), null),
              (2, pw.Text('Distance d:', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (2, pw.Text(tf['dist']?.toString() ?? '', style: OfficialFormStyles.valueText(size: 7.8)), null),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Description of the work:', style: OfficialFormStyles.baseText(size: 7.8)),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      (f['desc'] ?? tf['desc'] ?? '').toString(),
                      style: OfficialFormStyles.valueText(size: 7.8),
                    ),
                  ],
                ),
                null,
              ),
            ], height: 34),
            PdfFormShared.gridRow([
              (2, pw.Text('Requested:', style: OfficialFormStyles.baseText(size: 7.8, bold: true)), null),
              (
                10,
                pw.Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  children: [
                    for (final opt in const [
                      'Cut line',
                      'Slackness 8 km/h',
                      'Slackness 30 km/h',
                    ])
                      PdfFormShared.checkBox(requested == opt, opt),
                    PdfFormShared.checkBox(
                      requested == 'Other',
                      'Other: ${PdfFormShared.blankText(requested == 'Other' ? f['requested_o']?.toString() : null, 12)}',
                    ),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (2, pw.Text('Date(s):', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (
                4,
                pw.Text(
                  (f['dates'] ?? '').toString().isNotEmpty
                      ? f['dates'].toString()
                      : '${PtwFormatters.fmtDateDmy(f['dateFrom']?.toString())} – ${PtwFormatters.fmtDateDmy(f['dateTo']?.toString())}',
                  style: OfficialFormStyles.valueText(size: 7.8),
                ),
                null,
              ),
              (2, pw.Text('Time from – to:', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (4, pw.Text(f['times']?.toString() ?? '', style: OfficialFormStyles.valueText(size: 7.8)), null),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                pw.Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    pw.Text('Train traffic announcement needed:', style: OfficialFormStyles.baseText(size: 7.8)),
                    PdfFormShared.checkBox(announceNo, 'No (local coordination, 24 h before)'),
                    PdfFormShared.checkBox(
                      announceYes,
                      'Yes – site protocol No.: ${PdfFormShared.blankText(f['protocolNo']?.toString(), 6)} announcement No.: ${PdfFormShared.blankText(f['announceNo']?.toString(), 6)}',
                    ),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                PdfFormShared.labelValue(
                  'Executing company / PIC (name / mobile): ',
                  '${(f['company'] ?? PtwEngine.companyName(tf)).toString()} / ${(f['pic'] ?? tf['pic'] ?? '').toString()}',
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Permit Manager (name / sign / date):',
                      style: OfficialFormStyles.baseText(size: 7.8),
                    ),
                    if (permit.signatures['pm'] != null)
                      PdfFormShared.nsdWidget(permit.signatures['pm']),
                  ],
                ),
                null,
              ),
            ], height: 28),
            pw.SizedBox(height: 3.5 * PdfPageFormat.mm),
            PdfFormShared.fullWidthBar('PART 2 · ENDORSEMENT OF THE ENR RESIDENT ENGINEER'),
            PdfFormShared.gridRow([
              (
                12,
                pw.Wrap(
                  spacing: 12,
                  runSpacing: 2,
                  children: [
                    PdfFormShared.checkBox(
                      isRecommended,
                      'Recommended and submitted to the track engineering engineer',
                    ),
                    PdfFormShared.checkBox(
                      isReturned,
                      'Returned – reason: ${PdfFormShared.blankText(isReturned ? en.why : null, 20)}',
                    ),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (12, PdfFormShared.labelValue('Comments: ', en?.comments), null),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                pw.RichText(
                  text: pw.TextSpan(
                    style: OfficialFormStyles.baseText(size: 7.8),
                    children: [
                      const pw.TextSpan(text: 'ENR resident engineer (name / sign / date): '),
                      if (en != null) ...[
                        PdfFormShared.valSpan(
                          '${en.name} · ${en.date.isNotEmpty ? en.date : PtwFormatters.fmtEpochDmy(en.timestamp)}',
                        ),
                        pw.TextSpan(
                          text: ' (signed on paper, recorded in the app)',
                          style: OfficialFormStyles.smallText(italic: true),
                        ),
                      ],
                    ],
                  ),
                ),
                null,
              ),
            ]),
            pw.SizedBox(height: 3.5 * PdfPageFormat.mm),
            PdfFormShared.fullWidthBar(
              'PART 3 · APPROVAL OF THE ENR TRACK ENGINEERING ENGINEER',
            ),
            PdfFormShared.gridRow([
              (
                12,
                pw.Wrap(
                  spacing: 16,
                  children: [
                    PdfFormShared.checkBox(decision == 'Approved', 'APPROVED'),
                    PdfFormShared.checkBox(
                      decision == 'Approved with conditions',
                      'APPROVED WITH CONDITIONS',
                    ),
                    PdfFormShared.checkBox(decision == 'Rejected', 'REJECTED'),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                PdfFormShared.labelValue(
                  'Conditions / approved dates and times: ',
                  ap?.conditions,
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (
                6,
                PdfFormShared.labelValue(
                  'Track engineering engineer (name / sign / date): ',
                  ap != null
                      ? '${ap.name} · ${ap.date.isNotEmpty ? ap.date : PtwFormatters.fmtEpochDmy(ap.timestamp)}'
                      : '',
                ),
                null,
              ),
              (
                6,
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Copy received by Permit Manager (name / sign / date):',
                      style: OfficialFormStyles.baseText(size: 7.6),
                    ),
                    if (ap?.receivedBy != null)
                      PdfFormShared.nsdWidget(ap!.receivedBy),
                  ],
                ),
                null,
              ),
            ], height: 28),
            pw.Container(
              width: double.infinity,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(
                  color: OfficialFormStyles.cellBorder,
                  width: 0.6,
                ),
              ),
              padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
              child: pw.Text(
                'The original is kept by ENR; the Permit Manager keeps a copy with the TAP. The TAP is valid for track access only after this approval. On the day of work the PIC gets the cut-line permit from the block post (book-in).',
                style: OfficialFormStyles.smallText(bold: true),
              ),
            ),
            if (approvedPhoto != null) ...[
              pw.SizedBox(height: 6),
              pw.Text(
                'Photo of the approved copy:',
                style: OfficialFormStyles.smallText(bold: true),
              ),
              pw.SizedBox(height: 3),
              pw.Image(
                pw.MemoryImage(approvedPhoto),
                height: 150,
                fit: pw.BoxFit.contain,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
