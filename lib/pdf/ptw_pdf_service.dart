import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw hide Text, TextSpan;

import 'arabic_pdf.dart' as pw;
import '../core/config/ptw_config.dart';
import '../core/logging/error_log.dart';
import '../core/services/image_compressor.dart';
import '../data/models/permit_models.dart';
import '../domain/ptw_engine.dart';
import 'enr_pdf_builder.dart';
import 'form_shared.dart';
import 'gwp_pdf_builder.dart';
import 'official_form_styles.dart';
import 'swap_pdf_builder.dart';
import 'tap_pdf_builder.dart';

abstract final class PtwPdfService {
  static Future<Uint8List> buildPermitPdfBytes({
    required Permit permit,
    required List<Permit> allPermits,
    PdfLogoBundle? logosOverride,
  }) async {
    final logos = logosOverride ?? await PdfLogoBundle.loadFromAssets();
    final doc = pw.Document(
      theme: logos.theme,
      title: '${permit.displayLabel} · ${formCode(permit.project, permit.type)} ${formRev(permit.project, permit.type)}',
      author: 'ALSTOM PTW Online',
    );

    // Attached photos follow the form, one per page.
    final photos = PtwEngine.attachedPhotos(permit.fields);
    final extra = photos.length;
    final int formPages;
    switch (permit.type) {
      case PermitType.tap:
        formPages = TapPdfBuilder.build(
          doc,
          permit: permit,
          allPermits: allPermits,
          logos: logos,
          extraPages: extra,
        );
      case PermitType.gwp:
        GwpPdfBuilder.build(doc, permit: permit, logos: logos, extraPages: extra);
        formPages = 1;
      case PermitType.swap:
        SwapPdfBuilder.build(doc, permit: permit, logos: logos, extraPages: extra);
        formPages = 1;
      case PermitType.enr:
        EnrPdfBuilder.build(
          doc,
          permit: permit,
          allPermits: allPermits,
          logos: logos,
          totalPages: 1 + extra,
        );
        formPages = 1;
    }

    for (var i = 0; i < photos.length; i++) {
      final (title, image) = photos[i];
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
                pageNumber: formPages + i + 1,
                totalPages: formPages + extra,
                onlyTopHeader: true,
              ),
              PdfFormShared.fullWidthBar(
                'ATTACHMENT · $title · ${permit.displayLabel}',
              ),
              pw.SizedBox(height: 6),
              pw.Expanded(child: pw.Center(child: _photo(image))),
              PdfFormShared.footer(),
            ],
          ),
        ),
      );
    }

    return doc.save();
  }

  static pw.Widget _photo(String dataUrl) {
    try {
      final bytes = PtwImageHelper.decodeDataUrl(dataUrl);
      if (bytes != null) {
        return pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.contain);
      }
    } catch (e, st) {
      ErrorLog.record('pdf.attachment', e, st);
    }
    return pw.Text(
      'This photo could not be read. Open it in the app.',
      style: OfficialFormStyles.baseText(size: 9),
    );
  }
}
