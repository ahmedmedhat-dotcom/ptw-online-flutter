import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw hide Text, TextSpan;

import 'arabic_pdf.dart' as pw;
import '../core/config/ptw_config.dart';
import '../core/utils/kp_parser.dart';
import '../data/models/permit_models.dart';
import '../domain/ptw_engine.dart';
import 'form_shared.dart';
import 'official_form_styles.dart';

abstract final class GwpPdfBuilder {
  static void build(
    pw.Document doc, {
    required Permit permit,
    required PdfLogoBundle logos,
    int extraPages = 0,
  }) {
    final proj = kProjects[permit.project]!;
    final f = permit.fields;
    final roomOwner = (f['roomOwner'] ?? '').toString();
    final shift = (f['shift'] ?? '').toString();
    final loto = (f['loto'] ?? '').toString();
    final swapYN = (f['swapYN'] ?? '').toString();
    final swapNo = (f['swap'] ?? '').toString();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: OfficialFormStyles.pageMargin,
        build: (_) => PdfFormShared.sheet([
            ...PdfFormShared.sheetHeader(
              permit: permit,
              logos: logos,
              pageNumber: 1,
              totalPages: 1 + extraPages,
            ),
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
                8,
                PdfFormShared.labelValue(
                  'Requester (name / mobile): ',
                  f['requester']?.toString() ?? permit.signatures['req']?.name,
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
            PdfFormShared.gridRow([
              (
                8,
                PdfFormShared.labelValue(
                  'PIC (name / mobile): ',
                  PtwEngine.picLabel(f),
                ),
                null,
              ),
              (
                4,
                PdfFormShared.labelValue(
                  'No. of workers: ',
                  f['workers']?.toString(),
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (
                4,
                PdfFormShared.labelValue('Building: ', f['building']?.toString()),
                null,
              ),
              (
                4,
                PdfFormShared.labelValue('Level: ', f['level']?.toString()),
                null,
              ),
              (
                4,
                PdfFormShared.labelValue('Room name / No.: ', f['room']?.toString()),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (3, pw.Text('Room owner:', style: OfficialFormStyles.baseText(size: 7.8)), null),
              (
                9,
                pw.Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  children: [
                    PdfFormShared.checkBox(roomOwner == 'ALSTOM', 'ALSTOM'),
                    PdfFormShared.checkBox(roomOwner == proj.partner, proj.partner),
                    PdfFormShared.checkBox(
                      roomOwner == 'Other',
                      'Other: ${PdfFormShared.blankText(roomOwner == 'Other' ? f['roomOwner_o']?.toString() : null)}',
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
              (10, PdfFormShared.ehsPermitsWrap(f, kGwpEhsPermits), null),
            ]),
            PdfFormShared.gridRow([
              (3, pw.Text('Isolation / LOTO:', style: OfficialFormStyles.baseText(size: 7.8, bold: true)), null),
              (
                9,
                pw.Wrap(
                  spacing: 10,
                  children: [
                    PdfFormShared.checkBox(loto == 'Not required', 'Not required'),
                    PdfFormShared.checkBox(
                      loto == 'Required',
                      'Required – LOTO No. ${PdfFormShared.blankText(f['lotoNo']?.toString(), 5)}',
                    ),
                  ],
                ),
                null,
              ),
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
            pw.SizedBox(height: 3.5 * PdfPageFormat.mm),
            PdfFormShared.weeklyRenewalTable(
              permit,
              4,
              'routine works only – max 1 month',
            ),
            pw.SizedBox(height: 3.5 * PdfPageFormat.mm),
            PdfFormShared.closureTable(
              permit,
              5,
              'tools and materials removed, area clean and safe, SWAP handed back (if any).',
            ),
        ]),
      ),
    );
  }
}
