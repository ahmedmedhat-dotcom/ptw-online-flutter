import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../core/config/ptw_config.dart';
import '../../data/models/permit_models.dart';
import '../../pdf/ptw_pdf_service.dart';
import '../../theme/alstom_brand_theme.dart';

class PdfPreviewScreen extends StatelessWidget {
  const PdfPreviewScreen({
    super.key,
    required this.permit,
    required this.allPermits,
  });

  final Permit permit;
  final List<Permit> allPermits;

  @override
  Widget build(BuildContext context) {
    final proj = kProjects[permit.project]!;
    final title =
        '${permit.displayLabel} · ${proj.prefix}-PMG-FRM-${permit.type.code} Rev A';
    final fileName =
        '${(permit.number ?? permit.ref ?? permit.id).replaceAll(' ', '_')}.pdf';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AlstomColors.primaryNavy,
        foregroundColor: AlstomColors.white,
        title: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AlstomColors.white,
              ),
        ),
      ),
      body: PdfPreview(
        pdfFileName: fileName,
        initialPageFormat: PdfPageFormat.a4,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        build: (_) => PtwPdfService.buildPermitPdfBytes(
          permit: permit,
          allPermits: allPermits,
        ),
      ),
    );
  }
}
