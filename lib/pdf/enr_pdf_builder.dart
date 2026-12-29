import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw hide Text, TextSpan;

import 'arabic_pdf.dart' as pw;
import '../core/config/ptw_config.dart';
import '../core/services/image_compressor.dart';
import '../core/utils/kp_parser.dart';
import '../data/models/permit_models.dart';
import '../domain/ptw_engine.dart';
import '../ui/widgets/alstom_qr_widget.dart';
import 'form_shared.dart';
import 'official_form_styles.dart';

abstract final class EnrPdfBuilder {
  static void build(
    pw.Document doc, {
    required Permit permit,
    required List<Permit> allPermits,
    required PdfLogoBundle logos,
    // When the notice is printed as the last page of its TAP, the header
    // carries the TAP's page count.
    int pageNumber = 1,
    int totalPages = 1,
  }) {
    final f = permit.fields;
    final linkedTap = permit.tapId != null
        ? allPermits.where((x) => x.id == permit.tapId).firstOrNull
        : null;
    // What the engineers signed for, even if the TAP changed afterwards.
    final tf = PtwEngine.enrTapFields(permit, linkedTap);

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
    final track = (tf['track'] ?? f['track'] ?? '').toString();
    final hasAutoAdj8 = requested == 'Cut line' &&
        PtwEngine.adjacentTrack(track) != null;
    final adjTrack = PtwEngine.adjacentTrack(track);
    final approvedPhoto = PtwImageHelper.decodeDataUrl(ap?.photoBase64);
    final resSigImg = PtwImageHelper.decodeDataUrl(en?.signatureBase64);
    final trackSigImg = PtwImageHelper.decodeDataUrl(ap?.signatureBase64);
    final portalUrl = buildEnrPortalUrl(permit);

    const dayNames = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    final workDays = permit.workingDays();
    final dayLabel = workDays.isNotEmpty
        ? ' (${workDays.map((d) => dayNames[d] ?? '').where((s) => s.isNotEmpty).join(', ')})'
        : '';

    final linkedTapText = linkedTap?.number ??
        (linkedTap?.ref != null
            ? 'Request ${linkedTap!.ref}'
            : '${PtwEngine.numberPrefix(permit.project, PermitType.tap, linkedTap?.fields ?? const {}, blankCode: true)}____');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: OfficialFormStyles.pageMargin,
        build: (_) => PdfFormShared.sheet([
            ...PdfFormShared.sheetHeader(
              permit: permit,
              logos: logos,
              pageNumber: pageNumber,
              totalPages: totalPages,
              onlyTopHeader: true,
            ),
            pw.Container(
              color: OfficialFormStyles.navyBar,
              padding: const pw.EdgeInsets.symmetric(vertical: 5),
              child: pw.Text(
                'ENR NOTICE (IFADA)',
                textAlign: pw.TextAlign.center,
                style: OfficialFormStyles.baseText(
                  size: 10.5,
                  bold: true,
                  color: OfficialFormStyles.white,
                ),
              ),
            ),
            pw.SizedBox(height: 3 * PdfPageFormat.mm),
            PdfFormShared.gridRow([
              (
                8,
                PdfFormShared.labelValue(
                  'TAP No. (Parts 1 and 2 completed): ',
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
              'A · REQUEST (prepared by the Permit Manager)',
              color: OfficialFormStyles.enrBar,
            ),
            PdfFormShared.gridRow([
              (
                9,
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'To: Mr. ENR Resident Engineer',
                      style: OfficialFormStyles.baseText(size: 7.8),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Scan QR to review and sign via External ENR Portal (no account needed).',
                      style: OfficialFormStyles.smallText(italic: true),
                    ),
                  ],
                ),
                null,
              ),
              (
                3,
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'ENR Portal QR',
                          style: OfficialFormStyles.smallText(bold: true),
                        ),
                      ],
                    ),
                    pw.SizedBox(width: 4),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: portalUrl,
                      width: 34,
                      height: 34,
                      drawText: false,
                    ),
                  ],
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
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Wrap(
                      spacing: 10,
                      runSpacing: 2,
                      children: [
                        PdfFormShared.checkBox(requested == 'Cut line', 'Cut line'),
                        PdfFormShared.checkBox(
                          requested == 'Slackness 8 km/h' || hasAutoAdj8,
                          'Slackness 8 km/h',
                        ),
                        PdfFormShared.checkBox(
                          requested == 'Slackness 30 km/h',
                          'Slackness 30 km/h',
                        ),
                        PdfFormShared.checkBox(
                          requested == 'Other',
                          'Other: ${PdfFormShared.blankText(requested == 'Other' ? f['requested_o']?.toString() : null, 12)}',
                        ),
                      ],
                    ),
                    if (hasAutoAdj8 && adjTrack != null) ...[
                      pw.SizedBox(height: 1.5),
                      pw.Text(
                        '(Cut line on $track + adjacent $adjTrack: Slackness 8 km/h)',
                        style: OfficialFormStyles.valueText(size: 7.2),
                      ),
                    ],
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (2, pw.Text('Date(s):', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (
                5,
                pw.Text(
                  '${(f['dates'] ?? '').toString().isNotEmpty ? f['dates'].toString() : '${PtwFormatters.fmtDateDmy(f['dateFrom']?.toString())} – ${PtwFormatters.fmtDateDmy(f['dateTo']?.toString())}'}$dayLabel',
                  style: OfficialFormStyles.valueText(size: 7.5),
                ),
                null,
              ),
              (2, pw.Text('Time from – to:', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (3, pw.Text(f['times']?.toString() ?? '', style: OfficialFormStyles.valueText(size: 7.8)), null),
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
                  '${(f['company'] ?? PtwEngine.companyName(tf)).toString()} / ${f['pic'] ?? PtwEngine.picLabel(tf)}',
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
            PdfFormShared.fullWidthBar(
              'B · ENDORSEMENT OF THE ENR RESIDENT ENGINEER',
              color: OfficialFormStyles.enrBar,
            ),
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
                pw.Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    pw.Text(
                      'ENR resident engineer (name / sign / date): ',
                      style: OfficialFormStyles.baseText(size: 7.8),
                    ),
                    if (en != null) ...[
                      pw.Text(
                        '${en.name} · ${en.date.isNotEmpty ? en.date : PtwFormatters.fmtEpochDmy(en.timestamp)}',
                        style: OfficialFormStyles.valueText(size: 7.8),
                      ),
                      if (resSigImg != null) ...[
                        pw.Image(pw.MemoryImage(resSigImg), height: 14),
                        if ((en.verificationCode ?? '').isNotEmpty)
                          pw.Text(
                            '#${en.verificationCode}',
                            style: OfficialFormStyles.verifyText(),
                          ),
                        pw.Text(
                          '(signed via ENR portal)',
                          style: OfficialFormStyles.smallText(italic: true),
                        ),
                      ] else
                        pw.Text(
                          '(signed on paper, recorded in the app)',
                          style: OfficialFormStyles.smallText(italic: true),
                        ),
                    ],
                  ],
                ),
                null,
              ),
            ]),
            pw.SizedBox(height: 3.5 * PdfPageFormat.mm),
            PdfFormShared.fullWidthBar(
              'C · APPROVAL OF THE ENR TRACK ENGINEERING ENGINEER',
              color: OfficialFormStyles.enrBar,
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
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Track engineering engineer (name / sign / date):',
                      style: OfficialFormStyles.baseText(size: 7.6),
                    ),
                    if (ap != null)
                      pw.Wrap(
                        spacing: 4,
                        runSpacing: 2,
                        crossAxisAlignment: pw.WrapCrossAlignment.center,
                        children: [
                          pw.Text(
                            '${ap.name} · ${ap.date.isNotEmpty ? ap.date : PtwFormatters.fmtEpochDmy(ap.timestamp)}'
                            '${(ap.enrRefNo ?? '').isNotEmpty ? ' · Ref ${ap.enrRefNo}' : ''}',
                            style: OfficialFormStyles.valueText(size: 7.4),
                          ),
                          if (trackSigImg != null) ...[
                            pw.Image(pw.MemoryImage(trackSigImg), height: 14),
                            if ((ap.verificationCode ?? '').isNotEmpty)
                              pw.Text(
                                '#${ap.verificationCode}',
                                style: OfficialFormStyles.verifyText(),
                              ),
                          ],
                        ],
                      ),
                  ],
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
                      PdfFormShared.nsdWidget(ap!.receivedBy)
                    else if (ap != null && ap.channel == 'qr-portal')
                      pw.Text(
                        'Verified digitally via ENR Portal',
                        style: OfficialFormStyles.smallText(italic: true),
                      ),
                  ],
                ),
                null,
              ),
            ], height: 30),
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
        ]),
      ),
    );
  }
}
