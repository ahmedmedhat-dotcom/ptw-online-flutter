import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw hide Text, TextSpan;

import 'arabic_pdf.dart' as pw;
import '../core/config/ptw_config.dart';
import '../core/services/image_compressor.dart';
import '../core/utils/kp_parser.dart';
import '../data/models/permit_models.dart';
import '../domain/ptw_engine.dart';
import 'form_shared.dart';
import 'official_form_styles.dart';

abstract final class SwapPdfBuilder {
  static void build(
    pw.Document doc, {
    required Permit permit,
    required PdfLogoBundle logos,
    int extraPages = 0,
  }) {
    final proj = kProjects[permit.project]!;
    final f = permit.fields;
    final hostOwner = (f['host'] ?? '').toString();
    final hazards = permit.listField('hazards');
    final condItems = permit.conditionItems();
    final isHostRejected =
        permit.rejection?.role == 'HOST' && permit.status == 'rejected';
    final damageStr = permit.closure?.damage ?? '';

    pw.Widget photoThumb(String? dataUrl) {
      final bytes = PtwImageHelper.decodeDataUrl(dataUrl);
      if (bytes == null) return pw.SizedBox.shrink();
      return pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2),
        child: pw.Image(pw.MemoryImage(bytes), height: 48, fit: pw.BoxFit.contain),
      );
    }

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
            PdfFormShared.gridRow([
              (8, PdfFormShared.labelValue('TAP / GWP No.: ', f['link']?.toString()), null),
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
                6,
                pw.Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    pw.Text('HOST (owner):', style: OfficialFormStyles.baseText(size: 7.6)),
                    PdfFormShared.checkBox(hostOwner == 'ALSTOM', 'ALSTOM'),
                    PdfFormShared.checkBox(hostOwner == proj.partner, proj.partner),
                    PdfFormShared.checkBox(
                      hostOwner == 'Other',
                      'Other: ${PdfFormShared.blankText(hostOwner == 'Other' ? f['host_o']?.toString() : null, 6)}',
                    ),
                  ],
                ),
                null,
              ),
              (6, PdfFormShared.companyCheckRow('GUEST', f, proj), null),
            ]),
            PdfFormShared.fullWidthBar('PART 1 · GUEST REQUEST', color: OfficialFormStyles.swapBar),
            PdfFormShared.gridRow([
              (6, PdfFormShared.labelValue('Building / location: ', f['building']?.toString()), null),
              (6, PdfFormShared.labelValue('Room name / No. (or KP): ', f['room']?.toString()), null),
            ]),
            PdfFormShared.gridRow([
              (4, PdfFormShared.labelValue('Guest PIC (name / mobile): ', PtwEngine.picLabel(f)), null),
              (4, PdfFormShared.labelValue('No. of workers: ', f['workers']?.toString()), null),
              (4, PdfFormShared.labelValue('Emergency phone: ', f['emergency']?.toString()), null),
            ]),
            PdfFormShared.gridRow([
              (
                12,
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Description of the work (tools and method):', style: OfficialFormStyles.baseText(size: 7.8)),
                    pw.SizedBox(height: 2),
                    pw.Text(f['desc']?.toString() ?? '', style: OfficialFormStyles.valueText(size: 7.8)),
                  ],
                ),
                null,
              ),
            ], height: 32),
            PdfFormShared.dateRowBox(f),
            PdfFormShared.fullWidthBar('Hazards', light: true),
            PdfFormShared.gridRow([
              (
                12,
                pw.Wrap(
                  spacing: 7,
                  runSpacing: 2,
                  children: [
                    for (final h in kSwapHazards)
                      PdfFormShared.checkBox(
                        hazards.contains(h),
                        h == 'Other'
                            ? 'Other: ${PdfFormShared.blankText(hazards.contains('Other') ? f['hazards_o']?.toString() : null)}'
                            : h,
                      ),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              if (PdfFormShared.hasSeparateRequester(permit))
                (4, pw.Text('Guest Requester', style: OfficialFormStyles.baseText(size: 7.6, bold: true)), OfficialFormStyles.greyHeader),
              (4, pw.Text('Guest PIC', style: OfficialFormStyles.baseText(size: 7.6, bold: true)), OfficialFormStyles.greyHeader),
              (4, pw.Text('Guest EHS', style: OfficialFormStyles.baseText(size: 7.6, bold: true)), OfficialFormStyles.greyHeader),
            ]),
            PdfFormShared.gridRow([
              if (PdfFormShared.hasSeparateRequester(permit))
                (4, PdfFormShared.nsdWidget(permit.signatures['req']), null),
              (4, PdfFormShared.nsdWidget(permit.signatures['pic']), null),
              (4, PdfFormShared.nsdWidget(permit.signatures['ehs']), null),
            ], height: 24),
            PdfFormShared.fullWidthBar('PART 2 · HOST APPROVAL', color: OfficialFormStyles.swapBar),
            PdfFormShared.gridRow([
              (
                6,
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    PdfFormShared.labelValue('Approved by: ', permit.signatures['host']?.name),
                    pw.SizedBox(height: 2),
                    PdfFormShared.labelValue(
                      'Date: ',
                      permit.signatures['host'] != null
                          ? PtwFormatters.fmtEpochDmy(permit.signatures['host']!.timestamp)
                          : '',
                    ),
                    pw.SizedBox(height: 3),
                    pw.Row(
                      children: [
                        pw.Text('Keys handed over: ', style: OfficialFormStyles.baseText(size: 7.6)),
                        PdfFormShared.checkBox(permit.host?.keysHandedOver == true, 'Yes'),
                        pw.SizedBox(width: 6),
                        PdfFormShared.checkBox(permit.host?.keysHandedOver == false, 'No'),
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
                    pw.Text('Instructions to the Guest:', style: OfficialFormStyles.baseText(size: 7.6, bold: true)),
                    pw.Text('• Show this SWAP to security on request.', style: OfficialFormStyles.smallText()),
                    pw.Text('• EHS supervisor for the Guest present during the work.', style: OfficialFormStyles.smallText()),
                    pw.Text('• Protect existing equipment (plastic & wood).', style: OfficialFormStyles.smallText()),
                    pw.Text('• Clean the area after work and return the keys.', style: OfficialFormStyles.smallText()),
                    pw.RichText(
                      text: pw.TextSpan(
                        style: OfficialFormStyles.smallText(),
                        children: [
                          pw.TextSpan(text: '• Other: '),
                          PdfFormShared.valSpan(
                            permit.host?.otherInstructions,
                            fallback: '_' * 22,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (4, pw.Text('Host Permit Manager', style: OfficialFormStyles.baseText(size: 7.6, bold: true)), OfficialFormStyles.greyHeader),
              (4, pw.Text('Host Area Manager', style: OfficialFormStyles.baseText(size: 7.6, bold: true)), OfficialFormStyles.greyHeader),
              (4, pw.Text('Host EHS', style: OfficialFormStyles.baseText(size: 7.6, bold: true)), OfficialFormStyles.greyHeader),
            ]),
            PdfFormShared.gridRow([
              (4, PdfFormShared.nsdWidget(permit.signatures['pm']), null),
              (4, PdfFormShared.nsdWidget(permit.signatures['host']), null),
              (
                4,
                pw.Text(
                  permit.host?.hostEhs ?? '',
                  style: OfficialFormStyles.valueText(size: 7.6),
                ),
                null,
              ),
            ], height: 24),
            PdfFormShared.gridRow([
              (
                12,
                pw.Wrap(
                  spacing: 16,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    PdfFormShared.checkBox(permit.signatures['host'] != null, 'APPROVED'),
                    PdfFormShared.checkBox(
                      isHostRejected,
                      'REJECTED – reason: ${PdfFormShared.blankText(isHostRejected ? permit.rejection?.why : null, 28)}',
                    ),
                  ],
                ),
                null,
              ),
            ]),
            if ((permit.ehsNotes ?? '').trim().isNotEmpty)
              PdfFormShared.gridRow([
                (
                  12,
                  PdfFormShared.labelValue(
                    'EHS additional instructions: ',
                    permit.ehsNotes,
                  ),
                  null,
                ),
              ]),
            pw.SizedBox(height: 2.5 * PdfPageFormat.mm),
            PdfFormShared.fullWidthBar('PART 3 · AREA CONDITION (with photos)', color: OfficialFormStyles.swapBar),
            pw.Table(
              border: pw.TableBorder.all(
                color: OfficialFormStyles.cellBorder,
                width: 0.6,
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(5),
                1: pw.FlexColumnWidth(25),
                2: pw.FlexColumnWidth(35),
                3: pw.FlexColumnWidth(35),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: OfficialFormStyles.greyHeader),
                  children: [
                    for (final h in const ['#', 'Item', 'BEFORE the work', 'AFTER the work'])
                      PdfFormShared.cell(
                        pw.Text(h, style: OfficialFormStyles.baseText(size: 7.5, bold: true)),
                      ),
                  ],
                ),
                for (var i = 0; i < 3; i++)
                  () {
                    final r = i < condItems.length ? condItems[i] : null;
                    return pw.TableRow(
                      children: [
                        PdfFormShared.cell(
                          pw.Text('${i + 1}', style: OfficialFormStyles.baseText(size: 7.5)),
                        ),
                        PdfFormShared.cell(
                          pw.Text(r?.item ?? '', style: OfficialFormStyles.valueText(size: 7.5)),
                        ),
                        PdfFormShared.cell(
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(r?.before ?? '', style: OfficialFormStyles.valueText(size: 7.5)),
                              photoThumb(r?.beforePhotoBase64),
                            ],
                          ),
                        ),
                        PdfFormShared.cell(
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(r?.after ?? '', style: OfficialFormStyles.valueText(size: 7.5)),
                              photoThumb(r?.afterPhotoBase64),
                            ],
                          ),
                        ),
                      ],
                    );
                  }(),
              ],
            ),
            pw.SizedBox(height: 2.5 * PdfPageFormat.mm),
            PdfFormShared.fullWidthBar('PART 4 · HANDBACK', color: OfficialFormStyles.swapBar),
            PdfFormShared.gridRow([
              (
                12,
                pw.Wrap(
                  spacing: 12,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    PdfFormShared.checkBox(
                      permit.status == 'closed',
                      'Area handed back clean, keys returned.',
                    ),
                    pw.Text('Damage:', style: OfficialFormStyles.baseText(size: 7.8)),
                    PdfFormShared.checkBox(damageStr == 'No', 'No'),
                    PdfFormShared.checkBox(damageStr.startsWith('Yes'), 'Yes (see Part 3)'),
                  ],
                ),
                null,
              ),
            ]),
            PdfFormShared.gridRow([
              (4, pw.Text('Host Permit Manager', style: OfficialFormStyles.baseText(size: 7.6, bold: true)), OfficialFormStyles.greyHeader),
              (4, pw.Text('Host Area Manager', style: OfficialFormStyles.baseText(size: 7.6, bold: true)), OfficialFormStyles.greyHeader),
              (4, pw.Text('Guest PIC', style: OfficialFormStyles.baseText(size: 7.6, bold: true)), OfficialFormStyles.greyHeader),
            ]),
            PdfFormShared.gridRow([
              (
                4,
                (permit.signatures['closed'] != null &&
                        permit.signatures['closed']!.role != 'HOST')
                    ? PdfFormShared.nsdWidget(permit.signatures['closed'])
                    : pw.SizedBox.shrink(),
                null,
              ),
              (
                4,
                (permit.signatures['closed'] != null &&
                        permit.signatures['closed']!.role == 'HOST')
                    ? PdfFormShared.nsdWidget(permit.signatures['closed'])
                    : pw.SizedBox.shrink(),
                null,
              ),
              (
                4,
                permit.closure != null
                    ? PdfFormShared.nsdWidget(permit.closure!.toSignatureRecord())
                    : pw.SizedBox.shrink(),
                null,
              ),
            ], height: 24),
        ]),
      ),
    );
  }
}
