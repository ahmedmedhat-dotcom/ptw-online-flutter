import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw hide Text, TextSpan;

import 'arabic_pdf.dart' as pw;
import '../core/i18n/tr.dart';
import '../core/config/ptw_config.dart';
import '../core/services/image_compressor.dart';
import '../core/utils/kp_parser.dart';
import '../data/models/permit_models.dart';
import '../domain/ptw_engine.dart';
import '../theme/alstom_brand_theme.dart';
import 'official_form_styles.dart';

class PdfLogoBundle {
  const PdfLogoBundle({
    required this.alstom,
    required this.rowad,
    required this.cp,
    required this.theme,
  });

  final pw.MemoryImage alstom;
  final pw.MemoryImage rowad;
  final pw.MemoryImage cp;
  final pw.ThemeData theme;

  static Future<PdfLogoBundle> loadFromAssets() async {
    Future<pw.MemoryImage> loadImg(String path) async {
      final data = await rootBundle.load(path);
      return pw.MemoryImage(data.buffer.asUint8List());
    }

    Future<pw.Font> loadFont(String path) async {
      final data = await rootBundle.load(path);
      return pw.Font.ttf(data);
    }

    final base = await loadFont('assets/fonts/Roboto-Regular.ttf');
    final bold = await loadFont('assets/fonts/Roboto-Bold.ttf');
    final italic = await loadFont('assets/fonts/Roboto-Italic.ttf');
    final boldItalic = await loadFont('assets/fonts/Roboto-BoldItalic.ttf');
    final mono = await loadFont('assets/fonts/RobotoMono-Regular.ttf');
    final arabic = await loadFont('assets/fonts/NotoNaskhArabic-Regular.ttf');

    return PdfLogoBundle(
      alstom: await loadImg(AlstomBrandAssets.alstomLogo),
      rowad: await loadImg(AlstomBrandAssets.rowadLogo),
      cp: await loadImg(AlstomBrandAssets.cpLogo),
      theme: pw.ThemeData.withFont(
        base: base,
        bold: bold,
        italic: italic,
        boldItalic: boldItalic,
        fontFallback: [mono, arabic],
      ),
    );
  }

  pw.MemoryImage? byKey(String key) => switch (key) {
        'alstom' => alstom,
        'rowad' => rowad,
        'cp' => cp,
        _ => null,
      };
}

abstract final class PdfFormShared {
  /// The content of one form page. Rows grow with long texts; if they no
  /// longer fit, the whole page is made smaller so that nothing is cut off.
  static pw.Widget sheet(List<pw.Widget> children) => pw.LayoutBuilder(
        builder: (_, box) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Expanded(
              child: pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                alignment: pw.Alignment.topCenter,
                child: pw.SizedBox(
                  width: box!.maxWidth,
                  child: pw.Column(
                    mainAxisSize: pw.MainAxisSize.min,
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ),
            footer(),
          ],
        ),
      );

  /// Printed at the bottom of every page.
  static pw.Widget footer() => pw.Container(
        margin: const pw.EdgeInsets.only(top: 4),
        padding: const pw.EdgeInsets.only(top: 3),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: OfficialFormStyles.hdrBorder, width: 0.5),
          ),
        ),
        child: pw.Text(
          'This document and its contents are the property of ALSTOM and its consortium partners. Uncontrolled when printed.',
          textAlign: pw.TextAlign.center,
          style: OfficialFormStyles.baseText(size: 6.6),
        ),
      );

  /// Requester line of Part 1: the PIC, unless someone else requested.
  static String requesterLabel(Permit p) {
    final typed = (p.fields['requester'] ?? '').toString().trim();
    if (typed.isNotEmpty) return typed;
    if (hasSeparateRequester(p)) return p.signatures['req']!.name;
    return PtwEngine.picLabel(p.fields);
  }

  static pw.Widget checkBox(bool checked, [String? label]) {
    final box = pw.Container(
      width: 7.5,
      height: 7.5,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(
          color: checked ? OfficialFormStyles.dataBlue : OfficialFormStyles.black,
          width: 0.75,
        ),
      ),
      child: checked
          ? pw.CustomPaint(
              size: const PdfPoint(7.5, 7.5),
              painter: (canvas, size) {
                canvas
                  ..setStrokeColor(OfficialFormStyles.dataBlue)
                  ..setLineWidth(0.9)
                  ..moveTo(1.2, 1.2)
                  ..lineTo(size.x - 1.2, size.y - 1.2)
                  ..moveTo(size.x - 1.2, 1.2)
                  ..lineTo(1.2, size.y - 1.2)
                  ..strokePath();
              },
            )
          : null,
    );

    if (label == null || label.isEmpty) return box;
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        box,
        pw.SizedBox(width: 2.5),
        if (hasArabic(label) && label.contains(': '))
          pw.Row(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 7.8 * 0.14, right: 2),
                child: pw.Text(label.substring(0, label.indexOf(': ') + 1),
                    style: OfficialFormStyles.baseText(size: 7.8)),
              ),
              pw.Text(label.substring(label.indexOf(': ') + 2),
                  style: OfficialFormStyles.baseText(size: 7.8)),
            ],
          )
        else
          pw.Text(label, style: OfficialFormStyles.baseText(size: 7.8)),
      ],
    );
  }

  static pw.Widget checkBoxRich(
    bool checked,
    String boldPrefix,
    String suffix,
  ) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 1),
          child: checkBox(checked),
        ),
        pw.SizedBox(width: 3),
        pw.Expanded(
          child: pw.RichText(
            text: pw.TextSpan(
              style: OfficialFormStyles.baseText(size: 7.8),
              children: [
                pw.TextSpan(
                  text: boldPrefix,
                  style: OfficialFormStyles.baseText(size: 7.8, bold: true),
                ),
                pw.TextSpan(text: suffix),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String blankText(String? val, [int dashes = 8]) {
    final s = (val ?? '').trim();
    return s.isNotEmpty ? s : '_' * dashes;
  }

  static pw.InlineSpan valSpan(String? val, {String fallback = ''}) {
    final s = (val ?? '').trim();
    if (s.isEmpty && fallback.isEmpty) return pw.TextSpan(text: '');
    if (s.isEmpty) {
      return pw.TextSpan(
        text: fallback,
        style: OfficialFormStyles.baseText(size: 7.8),
      );
    }
    return pw.TextSpan(
      text: s,
      style: OfficialFormStyles.valueText(size: 7.8),
    );
  }

  static pw.Widget labelValue(String label, String? val, {double size = 7.8}) {
    if (hasArabic(val ?? '')) {
      // On its own, so that a long Arabic value wraps in the right order.
      return pw.Wrap(
        children: [
          pw.Padding(
            padding: pw.EdgeInsets.only(top: size * 0.14),
            child: pw.Text(label, style: OfficialFormStyles.baseText(size: size)),
          ),
          pw.Text(val!.trim(), style: OfficialFormStyles.valueText(size: size)),
        ],
      );
    }
    return pw.RichText(
      text: pw.TextSpan(
        style: OfficialFormStyles.baseText(size: size),
        children: [
          pw.TextSpan(text: label),
          valSpan(val),
        ],
      ),
    );
  }

  static pw.Widget cell(
    pw.Widget child, {
    PdfColor? bg,
    pw.EdgeInsets? padding,
    double? height,
    pw.Alignment alignment = pw.Alignment.topLeft,
  }) {
    return pw.Container(
      // At least [height]: a long text makes the row taller. With a fixed
      // height the library leaves out the whole text when it does not fit.
      constraints:
          height == null ? null : pw.BoxConstraints(minHeight: height),
      color: bg,
      alignment: alignment,
      padding:
          padding ?? const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
      child: child,
    );
  }

  static pw.TableRow navyBarRow(String title, int colSpan) {
    return pw.TableRow(
      children: [
        pw.Container(
          color: OfficialFormStyles.navyBar,
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
          child: pw.Text(
            title,
            style: OfficialFormStyles.baseText(
              size: 8.0,
              bold: true,
              color: OfficialFormStyles.white,
            ),
          ),
        ),
        for (var i = 1; i < colSpan; i++) pw.SizedBox.shrink(),
      ],
    );
  }

  static pw.Widget fullWidthBar(
    String title, {
    bool light = false,
    PdfColor color = OfficialFormStyles.navyBar,
  }) {
    return pw.Container(
      width: double.infinity,
      decoration: pw.BoxDecoration(
        color: light ? OfficialFormStyles.lightBlue : color,
        border: pw.Border.all(color: OfficialFormStyles.cellBorder, width: 0.6),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
      child: pw.Text(
        title,
        style: OfficialFormStyles.baseText(
          size: 8.0,
          bold: true,
          color: light ? OfficialFormStyles.black : OfficialFormStyles.white,
        ),
      ),
    );
  }

  /// Header + optional Title block with dynamic `Page X of Y`.
  static List<pw.Widget> sheetHeader({
    required Permit permit,
    required PdfLogoBundle logos,
    required int pageNumber,
    required int totalPages,
    bool onlyTopHeader = false,
    bool continued = false,
  }) {
    final proj = kProjects[permit.project]!;
    // The ENR Notice is a page of the TAP form.
    final t = permit.type == PermitType.enr ? PermitType.tap : permit.type;

    final logoWidgets = <pw.Widget>[
      pw.Image(logos.alstom, height: 22),
      for (final lk in proj.logoKeys)
        if (logos.byKey(lk) != null) ...[
          pw.SizedBox(width: 6),
          pw.Image(logos.byKey(lk)!, height: 22),
        ],
    ];

    final hdrTable = pw.Table(
      border: pw.TableBorder.all(
        color: OfficialFormStyles.hdrBorder,
        width: 0.7,
      ),
      columnWidths: const {
        0: pw.FlexColumnWidth(34),
        1: pw.FlexColumnWidth(40),
        2: pw.FlexColumnWidth(26),
      },
      children: [
        pw.TableRow(
          children: [
            pw.Container(
              height: 44,
              padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
              alignment: pw.Alignment.centerLeft,
              child: pw.Wrap(
                spacing: 4,
                runSpacing: 2,
                crossAxisAlignment: pw.WrapCrossAlignment.center,
                children: logoWidgets,
              ),
            ),
            pw.Container(
              height: 44,
              padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              alignment: pw.Alignment.center,
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Text(
                    t.formHeaderTitle,
                    textAlign: pw.TextAlign.center,
                    style: OfficialFormStyles.baseText(
                      size: 9.8,
                      bold: true,
                      color: OfficialFormStyles.navyBar,
                    ),
                  ),
                  pw.SizedBox(height: 1.5),
                  pw.Text(
                    '${proj.name} · ALSTOM – ${proj.partner}',
                    textAlign: pw.TextAlign.center,
                    style: OfficialFormStyles.baseText(size: 7.8),
                  ),
                ],
              ),
            ),
            pw.Container(
              height: 44,
              padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    formCode(permit.project, t),
                    style: OfficialFormStyles.baseText(size: 7.8),
                  ),
                  pw.SizedBox(height: 1.5),
                  pw.Text(
                    '${formRev(permit.project, t)} · Page $pageNumber of $totalPages',
                    style: OfficialFormStyles.baseText(size: 7.8),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );

    if (onlyTopHeader) {
      return [hdrTable, pw.SizedBox(height: 3.5 * PdfPageFormat.mm)];
    }

    final titleBlock = pw.Table(
      border: pw.TableBorder.all(
        color: OfficialFormStyles.navyBar,
        width: 1.2,
      ),
      columnWidths: const {
        0: pw.FlexColumnWidth(27),
        1: pw.FlexColumnWidth(46),
        2: pw.FlexColumnWidth(27),
      },
      children: [
        pw.TableRow(
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(4),
              child: pw.Text(
                'ALSTOM – ${proj.partner}\n${proj.name}',
                style: OfficialFormStyles.baseText(size: 8.2, bold: true),
              ),
            ),
            pw.Container(
              color: OfficialFormStyles.navyBar,
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              alignment: pw.Alignment.center,
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Text(
                    t.code,
                    style: OfficialFormStyles.baseText(
                      size: 11,
                      bold: true,
                      color: OfficialFormStyles.white,
                    ),
                  ),
                  pw.Text(
                    '${t.formTitleUpper}${continued ? ' (continued)' : ''}',
                    textAlign: pw.TextAlign.center,
                    style: OfficialFormStyles.baseText(
                      size: 10.5,
                      bold: true,
                      color: OfficialFormStyles.white,
                    ),
                  ),
                ],
              ),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(4),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Text('No.:', style: OfficialFormStyles.baseText(size: 7.8)),
                  // On one line: a LOT 1 number is long.
                  pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    alignment: pw.Alignment.centerLeft,
                    child: pw.Text(
                      permit.number ?? '${PtwEngine.numberPrefix(permit.project, t, permit.fields, blankCode: true)}____',
                      style: permit.number != null
                          ? OfficialFormStyles.valueText(size: 8.5)
                          : OfficialFormStyles.baseText(size: 8.2),
                    ),
                  ),
                  if (permit.number == null && permit.ref != null)
                    pw.Text(
                      'Request ${permit.ref} · not issued yet',
                      style: OfficialFormStyles.valueText(size: 6.8, bold: false),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );

    return [
      hdrTable,
      pw.SizedBox(height: 2.5 * PdfPageFormat.mm),
      titleBlock,
      pw.SizedBox(height: 3.0 * PdfPageFormat.mm),
    ];
  }

  static pw.Widget _vectorCheckmark() {
    return pw.CustomPaint(
      size: const PdfPoint(7, 7),
      painter: (canvas, size) {
        canvas
          ..setStrokeColor(OfficialFormStyles.dataBlue)
          ..setLineWidth(1.0)
          ..moveTo(1.0, size.y * 0.45)
          ..lineTo(size.x * 0.40, size.y * 0.15)
          ..lineTo(size.x - 0.8, size.y - 1.0)
          ..strokePath();
      },
    );
  }

  static pw.Widget signatureVisual(
    SignatureRecord? sig, {
    bool compact = false,
    bool inlineName = false,
  }) {
    if (sig == null) return pw.SizedBox.shrink();
    final bytes = PtwImageHelper.decodeDataUrl(sig.imageBase64);
    final imgHeight = compact ? 14.0 : 22.0;

    final sigContent = bytes != null
        ? pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Image(pw.MemoryImage(bytes), height: imgHeight),
              pw.Text(
                '#${sig.verificationCode ?? ''} · ${PtwFormatters.fmtHm(sig.timestamp)}',
                style: OfficialFormStyles.verifyText(),
              ),
            ],
          )
        : pw.Row(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              _vectorCheckmark(),
              pw.SizedBox(width: 2.5),
              pw.Text(
                'e-signed ${PtwFormatters.fmtHm(sig.timestamp)}',
                style: OfficialFormStyles.valueText(
                  size: compact ? 6.8 : 7.4,
                  bold: false,
                ),
              ),
            ],
          );

    if (!inlineName) return sigContent;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(sig.name, style: OfficialFormStyles.valueText(size: 7.6)),
        pw.SizedBox(height: 1),
        sigContent,
      ],
    );
  }

  /// Name + signature + date lockup (`NSD` in prototype).
  static pw.Widget nsdWidget(SignatureRecord? sig) {
    if (sig == null) return pw.SizedBox.shrink();
    final bytes = PtwImageHelper.decodeDataUrl(sig.imageBase64);
    return pw.Wrap(
      spacing: 4,
      runSpacing: 2,
      crossAxisAlignment: pw.WrapCrossAlignment.center,
      children: [
        pw.Text('${sig.name} ·', style: OfficialFormStyles.valueText(size: 7.4)),
        if (bytes != null) ...[
          pw.Image(pw.MemoryImage(bytes), height: 15),
          pw.Text(
            '#${sig.verificationCode ?? ''}',
            style: OfficialFormStyles.verifyText(),
          ),
        ] else
          pw.Row(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              _vectorCheckmark(),
              pw.SizedBox(width: 2.5),
              pw.Text(
                'e-signed',
                style: OfficialFormStyles.valueText(size: 7.0, bold: false),
              ),
            ],
          ),
        pw.Text(
          '· ${PtwFormatters.fmtEpochDmy(sig.timestamp)}',
          style: OfficialFormStyles.valueText(size: 7.4),
        ),
      ],
    );
  }

  /// The PIC requests the permit. True only for older permits that a separate
  /// Requester signed: their form keeps the Requester's name and signature.
  static bool hasSeparateRequester(Permit p) {
    final req = p.signatures['req'];
    return req != null && req.role != 'PIC';
  }

  /// Who approves the form: PIC, EHS and the Permit Manager.
  static List<(String, SignatureRecord?)> approvalRows(Permit p) => [
      if (hasSeparateRequester(p)) ('Requester', p.signatures['req']),
      ('PIC', p.signatures['pic']),
      ('EHS', p.signatures['ehs']),
      ('Permit Manager', p.signatures['pm']),
    ];

  /// `PART 3 · APPROVAL` table shared by TAP and GWP.
  static pw.Widget approvalTable(Permit p) {
    final rows = approvalRows(p);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        fullWidthBar('PART 3 · APPROVAL'),
        pw.Table(
          border: pw.TableBorder.all(
            color: OfficialFormStyles.cellBorder,
            width: 0.6,
          ),
          columnWidths: const {
            0: pw.FlexColumnWidth(22),
            1: pw.FlexColumnWidth(28),
            2: pw.FlexColumnWidth(32),
            3: pw.FlexColumnWidth(18),
          },
          children: [
            pw.TableRow(
              decoration:
                  const pw.BoxDecoration(color: OfficialFormStyles.greyHeader),
              children: [
                for (final h in const ['Role', 'Name', 'Signature', 'Date'])
                  cell(
                    pw.Text(
                      h,
                      style: OfficialFormStyles.baseText(size: 7.8, bold: true),
                    ),
                  ),
              ],
            ),
            for (final r in rows)
              pw.TableRow(
                children: [
                  cell(
                    pw.Text(r.$1, style: OfficialFormStyles.baseText(size: 7.8)),
                    height: 28,
                  ),
                  cell(
                    r.$2 != null
                        ? pw.Text(
                            r.$2!.name,
                            style: OfficialFormStyles.valueText(size: 7.8),
                          )
                        : pw.SizedBox.shrink(),
                    height: 28,
                  ),
                  cell(signatureVisual(r.$2), height: 28),
                  cell(
                    r.$2 != null
                        ? pw.Text(
                            PtwFormatters.fmtEpochDmy(r.$2!.timestamp),
                            style: OfficialFormStyles.valueText(size: 7.8),
                          )
                        : pw.SizedBox.shrink(),
                    height: 28,
                  ),
                ],
              ),
          ],
        ),
        if ((p.ehsNotes ?? '').trim().isNotEmpty)
          pw.Container(
            width: double.infinity,
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                left: pw.BorderSide(color: OfficialFormStyles.cellBorder, width: 0.6),
                right: pw.BorderSide(color: OfficialFormStyles.cellBorder, width: 0.6),
                bottom: pw.BorderSide(color: OfficialFormStyles.cellBorder, width: 0.6),
              ),
            ),
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
            child: labelValue('EHS additional instructions: ', p.ehsNotes),
          ),
      ],
    );
  }

  /// Book-in / Book-out table (TAP `PART 5` Daily Log).
  static pw.Widget bookInTable(
    List<BookInRecord?> rows,
    String title,
  ) {
    const headers = [
      'Date',
      'Block post',
      'Block permit No.',
      'Block start – end',
      'Book-in',
      'Workers',
      'Book-out',
      'Track clear',
      'PIC',
    ];
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        fullWidthBar(title),
        pw.Table(
          border: pw.TableBorder.all(
            color: OfficialFormStyles.cellBorder,
            width: 0.6,
          ),
          columnWidths: const {
            0: pw.FlexColumnWidth(10),
            1: pw.FlexColumnWidth(12),
            2: pw.FlexColumnWidth(13),
            3: pw.FlexColumnWidth(13),
            4: pw.FlexColumnWidth(8),
            5: pw.FlexColumnWidth(9),
            6: pw.FlexColumnWidth(9),
            7: pw.FlexColumnWidth(9),
            8: pw.FlexColumnWidth(17),
          },
          children: [
            pw.TableRow(
              decoration:
                  const pw.BoxDecoration(color: OfficialFormStyles.greyHeader),
              children: [
                for (final h in headers)
                  cell(
                    pw.Text(
                      h,
                      style: OfficialFormStyles.baseText(size: 7.4, bold: true),
                    ),
                  ),
              ],
            ),
            for (final b in rows)
              pw.TableRow(
                children: b == null
                    ? [
                        for (var i = 0; i < 9; i++)
                          cell(
                            i == 3
                                ? pw.Text(
                                    '–',
                                    style: OfficialFormStyles.baseText(size: 7.4),
                                  )
                                : (i == 7
                                    ? checkBox(false)
                                    : pw.SizedBox.shrink()),
                            height: 18,
                          ),
                      ]
                    : [
                        cell(
                          pw.Text(
                            PtwFormatters.fmtDateDmy(b.date, fallback: ''),
                            style: OfficialFormStyles.valueText(size: 7.4),
                          ),
                          height: 18,
                        ),
                        cell(
                          pw.Text(
                            b.blockPost,
                            style: OfficialFormStyles.valueText(size: 7.4),
                          ),
                          height: 18,
                        ),
                        cell(
                          pw.Text(
                            b.blockNo,
                            style: OfficialFormStyles.valueText(size: 7.4),
                          ),
                          height: 18,
                        ),
                        cell(
                          pw.Text(
                            '${b.blockStart} – ${b.blockEnd}',
                            style: OfficialFormStyles.valueText(size: 7.4),
                          ),
                          height: 18,
                        ),
                        cell(
                          pw.Text(
                            PtwFormatters.fmtHm(b.inAt),
                            style: OfficialFormStyles.valueText(size: 7.4),
                          ),
                          height: 18,
                        ),
                        cell(
                          pw.Text(
                            b.workers,
                            style: OfficialFormStyles.valueText(size: 7.4),
                          ),
                          height: 18,
                        ),
                        cell(
                          pw.Text(
                            PtwFormatters.fmtHm(b.outAt),
                            style: OfficialFormStyles.valueText(size: 7.4),
                          ),
                          height: 18,
                        ),
                        cell(checkBox(b.clear), height: 18),
                        cell(
                          pw.Text(
                            b.pic,
                            style: OfficialFormStyles.valueText(size: 7.4),
                          ),
                          height: 18,
                        ),
                      ],
              ),
          ],
        ),
      ],
    );
  }

  /// Weekly Renewal table (TAP Part 4, GWP Part 4).
  /// User decision: prints miniature drawn signature image + `#CODE`.
  static pw.Widget weeklyRenewalTable(
    Permit p,
    int partNumber,
    String subtitle,
  ) {
    final rs = p.renewals;
    const headers = [
      '#',
      'Renewal date',
      'PIC (name / sign)',
      'No. of workers',
      'EHS (name / sign)',
      'Permit Manager (name / sign)',
    ];

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        fullWidthBar('PART $partNumber · WEEKLY RENEWAL ($subtitle)'),
        pw.Table(
          border: pw.TableBorder.all(
            color: OfficialFormStyles.cellBorder,
            width: 0.6,
          ),
          columnWidths: const {
            0: pw.FlexColumnWidth(5),
            1: pw.FlexColumnWidth(14),
            2: pw.FlexColumnWidth(22),
            3: pw.FlexColumnWidth(14),
            4: pw.FlexColumnWidth(22),
            5: pw.FlexColumnWidth(23),
          },
          children: [
            pw.TableRow(
              decoration:
                  const pw.BoxDecoration(color: OfficialFormStyles.greyHeader),
              children: [
                for (final h in headers)
                  cell(
                    pw.Text(
                      h,
                      style: OfficialFormStyles.baseText(size: 7.4, bold: true),
                    ),
                  ),
              ],
            ),
            for (var i = 0; i < 4; i++)
              () {
                final r = i < rs.length ? rs[i] : null;
                return pw.TableRow(
                  children: [
                    cell(
                      pw.Text(
                        '${i + 1}',
                        style: OfficialFormStyles.baseText(size: 7.4),
                      ),
                      height: 24,
                    ),
                    cell(
                      r?.pic != null
                          ? pw.Text(
                              PtwFormatters.fmtEpochDmy(r!.pic!.timestamp),
                              style: OfficialFormStyles.valueText(size: 7.4),
                            )
                          : pw.SizedBox.shrink(),
                      height: 24,
                    ),
                    cell(
                      signatureVisual(r?.pic, compact: true, inlineName: true),
                      height: 24,
                    ),
                    cell(
                      r?.workers != null
                          ? pw.Text(
                              r!.workers!,
                              style: OfficialFormStyles.valueText(size: 7.4),
                            )
                          : pw.SizedBox.shrink(),
                      height: 24,
                    ),
                    cell(
                      signatureVisual(r?.ehs, compact: true, inlineName: true),
                      height: 24,
                    ),
                    cell(
                      signatureVisual(r?.pm, compact: true, inlineName: true),
                      height: 24,
                    ),
                  ],
                );
              }(),
          ],
        ),
        pw.Container(
          width: double.infinity,
          decoration: pw.BoxDecoration(
            color: OfficialFormStyles.noteYellow,
            border: pw.Border.all(
              color: OfficialFormStyles.cellBorder,
              width: 0.6,
            ),
          ),
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
          child: pw.Text(
            kWeeklyRenewalNote,
            style: OfficialFormStyles.smallText(
              italic: true,
              color: OfficialFormStyles.noteText,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget closureTable(
    Permit p,
    int partNumber,
    String doneText, {
    String? footNote,
  }) {
    final c = p.closure;
    final completed = c != null && c.result == 'Completed';
    final notCompleted = c != null && c.result != 'Completed';
    final picClosure = (c != null && c.role == 'PIC')
        ? c.toSignatureRecord()
        : null;

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        fullWidthBar('PART $partNumber · CLOSURE'),
        pw.Container(
          width: double.infinity,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(
              color: OfficialFormStyles.cellBorder,
              width: 0.6,
            ),
          ),
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
          child: checkBoxRich(completed, 'COMPLETED', ' – $doneText'),
        ),
        pw.Container(
          width: double.infinity,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(
              color: OfficialFormStyles.cellBorder,
              width: 0.6,
            ),
          ),
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
          child: checkBoxRich(
            notCompleted,
            'NOT COMPLETED / CANCELLED',
            ' – reason: ${blankText(notCompleted ? c.why : null, 30)}',
          ),
        ),
        pw.Table(
          border: pw.TableBorder.all(
            color: OfficialFormStyles.cellBorder,
            width: 0.6,
          ),
          columnWidths: const {
            0: pw.FlexColumnWidth(50),
            1: pw.FlexColumnWidth(50),
          },
          children: [
            pw.TableRow(
              children: [
                cell(
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'PIC (name / sign / date):',
                        style: OfficialFormStyles.baseText(size: 7.6),
                      ),
                      if (picClosure != null) nsdWidget(picClosure),
                    ],
                  ),
                  height: 28,
                ),
                cell(
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Permit Manager – CLOSED (name / sign / date):',
                        style: OfficialFormStyles.baseText(size: 7.6),
                      ),
                      if (p.signatures['closed'] != null)
                        nsdWidget(p.signatures['closed']),
                    ],
                  ),
                  height: 28,
                ),
              ],
            ),
          ],
        ),
        if (footNote != null)
          pw.Container(
            width: double.infinity,
            decoration: pw.BoxDecoration(
              color: OfficialFormStyles.noteYellow,
              border: pw.Border.all(
                color: OfficialFormStyles.cellBorder,
                width: 0.6,
              ),
            ),
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
            child: pw.Text(
              footNote,
              style: OfficialFormStyles.smallText(
                italic: true,
                color: OfficialFormStyles.noteText,
              ),
            ),
          ),
      ],
    );
  }

  static pw.Widget dateRowBox(Map<String, dynamic> f) {
    final tf = (f['timeFrom'] ?? '').toString();
    final tt = (f['timeTo'] ?? '').toString();
    final timeStr = (tf.isNotEmpty || tt.isNotEmpty) ? '$tf – $tt' : '';
    return pw.Table(
      border: pw.TableBorder.all(
        color: OfficialFormStyles.cellBorder,
        width: 0.6,
      ),
      columnWidths: const {
        0: pw.FlexColumnWidth(16),
        1: pw.FlexColumnWidth(17),
        2: pw.FlexColumnWidth(16),
        3: pw.FlexColumnWidth(17),
        4: pw.FlexColumnWidth(17),
        5: pw.FlexColumnWidth(17),
      },
      children: [
        pw.TableRow(
          children: [
            cell(pw.Text('Date from:', style: OfficialFormStyles.baseText(size: 7.6))),
            cell(pw.Text(PtwFormatters.fmtDateDmy(f['dateFrom']?.toString(), fallback: ''), style: OfficialFormStyles.valueText(size: 7.6))),
            cell(pw.Text('Date to:', style: OfficialFormStyles.baseText(size: 7.6))),
            cell(pw.Text(PtwFormatters.fmtDateDmy(f['dateTo']?.toString(), fallback: ''), style: OfficialFormStyles.valueText(size: 7.6))),
            cell(pw.Text('Time from – to:', style: OfficialFormStyles.baseText(size: 7.6))),
            cell(pw.Text(timeStr, style: OfficialFormStyles.valueText(size: 7.6))),
          ],
        ),
      ],
    );
  }

  static pw.Widget companyCheckRow(
    String label,
    Map<String, dynamic> f,
    ProjectConfig proj,
  ) {
    final co = (f['company'] ?? '').toString();
    final sub = co == 'Subcontractor' ? (f['subName'] ?? '').toString() : '';
    return pw.Wrap(
      spacing: 8,
      runSpacing: 2,
      crossAxisAlignment: pw.WrapCrossAlignment.center,
      children: [
        pw.Text('$label:', style: OfficialFormStyles.baseText(size: 7.8)),
        checkBox(co == 'ALSTOM', 'ALSTOM'),
        checkBox(co == proj.partner, proj.partner),
        checkBox(
          co == 'Subcontractor',
          'Subcontractor: ${blankText(sub)}',
        ),
      ],
    );
  }

  /// What is printed beside an EHS permit: its number (older permits), or
  /// that its photo is attached after the form.
  static String ehsPermitLabel(Map<String, dynamic> f, String type) {
    final raw = f['ehsP'];
    final value = raw is Map ? (raw[type] ?? '').toString().trim() : '';
    if (type == 'Other') return 'Other: ${blankText(value, 5)}';
    final attached =
        value.isEmpty && PtwEngine.ehsPhotos(f).containsKey(type);
    return '$type No. ${attached ? '(attached)' : blankText(value, 5)}';
  }

  static pw.Widget ehsPermitsWrap(
    Map<String, dynamic> f,
    List<String> options,
  ) {
    final raw = f['ehsP'];
    return pw.Wrap(
      spacing: 8,
      runSpacing: 2,
      crossAxisAlignment: pw.WrapCrossAlignment.center,
      children: [
        for (final x in options)
          checkBox(raw is Map && raw.containsKey(x), ehsPermitLabel(f, x)),
      ],
    );
  }

  static pw.Widget gridRow(List<(int flex, pw.Widget child, PdfColor? bg)> cols,
      {double? height}) {
    return pw.Table(
      border: pw.TableBorder.all(
        color: OfficialFormStyles.cellBorder,
        width: 0.6,
      ),
      columnWidths: {
        for (var i = 0; i < cols.length; i++)
          i: pw.FlexColumnWidth(cols[i].$1.toDouble()),
      },
      children: [
        pw.TableRow(
          children: [
            for (final c in cols) cell(c.$2, bg: c.$3, height: height),
          ],
        ),
      ],
    );
  }
}
