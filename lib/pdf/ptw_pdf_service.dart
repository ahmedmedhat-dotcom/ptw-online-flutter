import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../core/config/ptw_config.dart';
import '../data/models/permit_models.dart';
import 'enr_pdf_builder.dart';
import 'form_shared.dart';
import 'gwp_pdf_builder.dart';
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
      title: '${permit.displayLabel} · ${kProjects[permit.project]!.prefix}-PMG-FRM-${permit.type.code} Rev A',
      author: 'ALSTOM PTW Online',
    );

    switch (permit.type) {
      case PermitType.tap:
        TapPdfBuilder.build(
          doc,
          permit: permit,
          allPermits: allPermits,
          logos: logos,
        );
      case PermitType.gwp:
        GwpPdfBuilder.build(doc, permit: permit, logos: logos);
      case PermitType.swap:
        SwapPdfBuilder.build(doc, permit: permit, logos: logos);
      case PermitType.enr:
        EnrPdfBuilder.build(
          doc,
          permit: permit,
          allPermits: allPermits,
          logos: logos,
        );
    }

    return doc.save();
  }
}
