import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/config/ptw_config.dart';
import '../core/utils/kp_parser.dart';
import '../data/models/permit_models.dart';
import '../domain/ptw_engine.dart';
import 'enr_pdf_builder.dart';
import 'form_shared.dart';
import 'official_form_styles.dart';

abstract final class TapPdfBuilder {
  static void build(
    pw.Document doc, {
    required Permit permit,
    required List<Permit> allPermits,
    required PdfLogoBundle logos,
  }) {
    final proj = kProjects[permit.project]!;
    final f = permit.fields;
    final enr = PtwEngine.enrOf(permit, allPermits);
    final bi = permit.bookins;
    final hasExtraLogPage = bi.length > 4;
    final tapPages = hasExtraLogPage ? 3 : 2;
    // The ENR Notice is part of the TAP: it is printed as its last page.
    final totalPages = tapPages + (enr != null ? 1 : 0);

    final kpA = PtwFormatters.parseKpMetersOrNull(f['kpFrom']?.toString());
    final kpB = PtwFormatters.parseKpMetersOrNull(f['kpTo']?.toString());
    final computedLen =
        (kpA != null && kpB != null) ? '${(kpB - kpA).abs().round()}' : '';
    final len = (f['length'] ?? '').toString().trim().isNotEmpty
        ? f['length'].toString()
        : computedLen;

    final kind = (f['kind'] ?? '').toString();
    final track = (f['track'] ?? '').toString();
    final zone = (f['zone'] ?? '').toString();
    final dist = (f['dist'] ?? '').toString();
    final acts = permit.listField('activity');
    final shift = (f['shift'] ?? '').toString();
    final enrReq = (f['enrReq'] ?? '').toString();
    final hasAutoAdj8 = PtwEngine.hasAutoAdjacentSlackness8(f);
    final adjTrack = PtwEngine.adjacentTrack(track);
    final swapYN = (f['swapYN'] ?? '').toString();
    final swapNo = (f['swap'] ?? '').toString();

    // -------------------------------------------------------------------------
    // PAGE 1: Header + Title Block + PART 1 + PART 2 + PART 3
    // -------------------------------------------------------------------------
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
              totalPages: totalPages,
            ),
            PdfFormShared.gridRow([
              (
                8,
                pw.Wrap(
                  spacing: 10,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    PdfFormShared.checkBox(
                      kind != 'Permit to Resume' && kind.isNotEmpty,
                      'New permit',
                    ),
                    PdfFormShared.checkBox(
                      kind == 'Permit to Resume',
                      'Permit to Resume (previous No.: ${PdfFormShared.blankText(f['prevNo']?.toString())})',
                    ),
                  ],
                ),
                null,
              ),
              (
                4,
                PdfFormShared.labelValue(
                  'Date: ',
                  PtwFormatters.fmtDateDmy(f['reqDate']?.toString(), fallback: ''),
                ),
                null,
              ),
            ]),
            PdfFormShared.fullWidthBar('PART 1 · REQUEST'),
            PdfFormShared.gridRow([
              (8, PdfFormShared.companyCheckRow('Company', f, proj), null),
              (
                4,
                PdfFormShared.labelValue(
                  'Discipline: ',
                  f['discipline']?.toString(),
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                PdfFormShared.labelValue(
                  'Requester (name / mobile): ',
                  f['requester']?.toString() ?? permit.signatures['req']?.name,
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (
                6,
                PdfFormShared.labelValue(
                  'PIC (name / mobile): ',
                  f['pic']?.toString(),
                ),
                null,
              ),
              (
                3,
                PdfFormShared.labelValue(
                  'No. of workers: ',
                  f['workers']?.toString(),
                ),
                null,
              ),
              (
                3,
                PdfFormShared.labelValue(
                  'No. of lookouts: ',
                  f['lookouts']?.toString(),
                ),
                null,
              ),
            ]),
            PdfFormShared.fullWidthBar('Location', light: true),
            PdfFormShared.gridRow([
              (
                4,
                PdfFormShared.labelValue(
                  'Line / section: ',
                  f['line']?.toString(),
                ),
                null,
              ),
              (
                4,
                PdfFormShared.labelValue(
                  'Station: ',
                  f['station']?.toString(),
                ),
                null,
              ),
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
              (2, pw.Text(f['kpFrom']?.toString() ?? '', style: OfficialFormStyles.valueText(size: 7.8)), null),
              (2, pw.Text('To KP:', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (2, pw.Text(f['kpTo']?.toString() ?? '', style: OfficialFormStyles.valueText(size: 7.8)), null),
              (2, pw.Text('Length (m):', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (2, pw.Text(len, style: OfficialFormStyles.valueText(size: 7.8)), null),
            ]),
            PdfFormShared.gridRow([
              (2, pw.Text('Zone:', style: OfficialFormStyles.baseText(size: 7.8, bold: true)), null),
              (
                10,
                pw.Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    for (final z in const ['Control Zone', 'Automatic Zone', 'LX Zone'])
                      PdfFormShared.checkBox(zone == z, z),
                    PdfFormShared.checkBox(
                      zone == 'Other',
                      'Other: ${PdfFormShared.blankText(zone == 'Other' ? f['zone_o']?.toString() : null)}',
                    ),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (3, pw.Text('Distance d from the track:', style: OfficialFormStyles.baseText(size: 7.8, bold: true)), null),
              (
                9,
                pw.Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    for (final entry in kDistanceLabels.entries)
                      PdfFormShared.checkBox(dist == entry.key, entry.value),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.fullWidthBar('Work', light: true),
            PdfFormShared.gridRow([
              (2, pw.Text('Activity:', style: OfficialFormStyles.baseText(size: 7.8, bold: true)), null),
              (
                10,
                pw.Wrap(
                  spacing: 7,
                  runSpacing: 2,
                  children: [
                    for (final a in kTapActivities)
                      PdfFormShared.checkBox(
                        acts.contains(a),
                        a == 'Other'
                            ? 'Other: ${PdfFormShared.blankText(acts.contains('Other') ? f['activity_o']?.toString() : null)}'
                            : a,
                      ),
                  ],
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
                    pw.Text('Description of the work:', style: OfficialFormStyles.baseText(size: 7.8)),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      f['desc']?.toString() ?? '',
                      style: OfficialFormStyles.valueText(size: 7.8),
                    ),
                  ],
                ),
                null,
              ),
            ], height: 34),
            PdfFormShared.gridRow([
              (
                12,
                PdfFormShared.labelValue(
                  'Equipment & tools: ',
                  f['equip']?.toString(),
                ),
                null,
              ),
            ]),
            PdfFormShared.dateRowBox(f),
            PdfFormShared.gridRow([
              (
                12,
                pw.Wrap(
                  spacing: 10,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    pw.Text('Shift:', style: OfficialFormStyles.baseText(size: 7.8)),
                    PdfFormShared.checkBox(shift == 'Day', 'Day'),
                    PdfFormShared.checkBox(shift == 'Night', 'Night'),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.fullWidthBar('ENR requirement according to distance d', light: true),
            PdfFormShared.gridRow([
              (2, PdfFormShared.checkBox(enrReq == 'None', 'None'), null),
              (3, PdfFormShared.checkBox(enrReq == 'Cut line', 'Cut line'), null),
              (
                4,
                PdfFormShared.checkBox(
                  enrReq == 'Slackness 8 km/h' || hasAutoAdj8,
                  hasAutoAdj8 && adjTrack != null
                      ? 'Slackness 8 km/h ($adjTrack)'
                      : 'Slackness 8 km/h',
                ),
                null,
              ),
              (3, PdfFormShared.checkBox(enrReq == 'Slackness 30 km/h', 'Slackness 30 km/h'), null),
            ]),
            PdfFormShared.gridRow([
              (
                6,
                PdfFormShared.labelValue(
                  'ENR Notice No.: ',
                  enr?.number ?? '${proj.prefix}-ENR-______',
                ),
                null,
              ),
              (
                6,
                PdfFormShared.labelValue(
                  'Endorsed by ENR track engineering on: ',
                  (enr?.approval != null && enr?.status == 'approved')
                      ? (enr!.approval!.date.isNotEmpty
                          ? enr.approval!.date
                          : PtwFormatters.fmtEpochDmy(enr.approval!.timestamp))
                      : '   /   /',
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                pw.Text(
                  kAppendix4TapNote,
                  style: OfficialFormStyles.smallText(italic: true),
                ),
                OfficialFormStyles.noteYellow,
              ),
            ]),
            PdfFormShared.fullWidthBar(
              'PART 2 · REFERENCED DOCUMENTS AND PERMITS (MS & RA already approved – document No. only, not attached)',
            ),
            PdfFormShared.gridRow([
              (
                8,
                PdfFormShared.labelValue(
                  'Approved MS – doc. No. / title / rev.: ',
                  f['ms']?.toString(),
                ),
                null,
              ),
              (
                4,
                pw.Row(
                  children: [
                    pw.Text('Workers list: ', style: OfficialFormStyles.baseText(size: 7.8)),
                    PdfFormShared.checkBox(f['workersList'] == true, 'attached'),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                PdfFormShared.labelValue(
                  'Approved RA – doc. No. / title / rev.: ',
                  f['ra']?.toString(),
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (2, pw.Text('EHS permits:', style: OfficialFormStyles.baseText(size: 7.8, bold: true)), null),
              (10, PdfFormShared.ehsPermitsWrap(f, kTapEhsPermits), null),
            ]),
            PdfFormShared.gridRow([
              (
                6,
                pw.Wrap(
                  spacing: 8,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    pw.Text('SWAP:', style: OfficialFormStyles.baseText(size: 7.8)),
                    PdfFormShared.checkBox(swapYN == 'No', 'No'),
                    PdfFormShared.checkBox(
                      swapYN == 'Yes' || swapNo.isNotEmpty,
                      'Yes – No.: ${PdfFormShared.blankText(swapNo)}',
                    ),
                  ],
                ),
                null,
              ),
              (
                6,
                PdfFormShared.labelValue(
                  'Emergency contact: ',
                  f['emergency']?.toString(),
                ),
                null,
              ),
            ]),
            pw.SizedBox(height: 3.5 * PdfPageFormat.mm),
            PdfFormShared.approvalTable(permit),
          ],
        ),
      ),
    );

    // -------------------------------------------------------------------------
    // PAGE 2: Header + PART 4 (4 rows) + PART 5 Weekly Renewal + PART 6 Closure
    // -------------------------------------------------------------------------
    final firstFour = [
      for (var i = 0; i < 4; i++) i < bi.length ? bi[i] : null,
    ];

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
              pageNumber: 2,
              totalPages: totalPages,
              onlyTopHeader: true,
            ),
            PdfFormShared.bookInTable(
              firstFour,
              'PART 4 · BOOK-IN / BOOK-OUT – photo of the block permit sent to the Permit Manager; book-out BEFORE the block end time – continued on the Daily Book-in / Book-out Log',
            ),
            pw.SizedBox(height: 4 * PdfPageFormat.mm),
            PdfFormShared.weeklyRenewalTable(
              permit,
              5,
              'routine works without cut line / slackness only – max 1 month',
            ),
            pw.SizedBox(height: 4 * PdfPageFormat.mm),
            PdfFormShared.closureTable(
              permit,
              6,
              'people, equipment and materials removed; track clear and safe.',
              footNote:
                  'This permit is not valid without the EHS permits and the approved ENR Notice written above. Keep it on site.',
            ),
          ],
        ),
      ),
    );

    // -------------------------------------------------------------------------
    // PAGE 3 (Optional): Daily Book-in / Book-out Log when > 4 book-ins
    // -------------------------------------------------------------------------
    if (hasExtraLogPage) {
      final remaining = bi.sublist(4);
      final count = remaining.length > 31 ? remaining.length : 31;
      final padded = [
        for (var i = 0; i < count; i++) i < remaining.length ? remaining[i] : null,
      ];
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
                pageNumber: 3,
                totalPages: totalPages,
              ),
              PdfFormShared.bookInTable(
                padded,
                'PART 4 (continued) · DAILY BOOK-IN / BOOK-OUT LOG – one line per day; TAP No. as above',
              ),
            ],
          ),
        ),
      );
    }

    // LAST PAGE: the ENR Notice (Ifada) that belongs to this TAP.
    if (enr != null) {
      EnrPdfBuilder.build(
        doc,
        permit: enr,
        allPermits: allPermits,
        logos: logos,
        pageNumber: totalPages,
        totalPages: totalPages,
      );
    }
  }
}
