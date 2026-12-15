import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';
import 'package:alstom_ptw_online/pdf/form_shared.dart';
import 'package:alstom_ptw_online/pdf/ptw_pdf_service.dart';

// 1x1 transparent PNG
const String _tinyPngDataUrl =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

void main() {
  late PdfLogoBundle testLogos;

  setUpAll(() async {
    final pngBytes = Uint8List.fromList(
      base64Decode(_tinyPngDataUrl.split(',').last),
    );
    final memImg = pw.MemoryImage(pngBytes);

    Future<pw.Font> loadDiskFont(String relPath) async {
      final bytes = await File(relPath).readAsBytes();
      return pw.Font.ttf(ByteData.sublistView(bytes));
    }

    final base = await loadDiskFont('assets/fonts/Roboto-Regular.ttf');
    final bold = await loadDiskFont('assets/fonts/Roboto-Bold.ttf');
    final italic = await loadDiskFont('assets/fonts/Roboto-Italic.ttf');
    final boldItalic = await loadDiskFont('assets/fonts/Roboto-BoldItalic.ttf');

    testLogos = PdfLogoBundle(
      alstom: memImg,
      rowad: memImg,
      cp: memImg,
      theme: pw.ThemeData.withFont(
        base: base,
        bold: bold,
        italic: italic,
        boldItalic: boldItalic,
      ),
    );
  });

  test('Generates valid A4 PDFs for TAP (2 & 3 pages), GWP, SWAP, and ENR', () async {
    final permits = buildSamplePermits();

    // 1. Standard 2-page TAP with hand signature, EHS notes + weekly renewal hand signature
    final tap = permits.firstWhere((p) => p.id == 's1').copyWith(
      fields: {
        ...permits.firstWhere((p) => p.id == 's1').fields,
        'enrReq': 'Cut line',
        'track': 'UP',
      },
      ehsNotes: 'Ensure continuous banksman supervision and insulated tools.',
      signatures: {
        ...permits.firstWhere((p) => p.id == 's1').signatures,
        'req': const SignatureRecord(
          name: 'K. Fathy',
          role: 'REQ',
          timestamp: 1700000000000,
          imageBase64: _tinyPngDataUrl,
          isHandDrawn: true,
          verificationCode: 'A1B2C3',
        ),
      },
      renewals: const [
        RenewalRecord(
          pic: SignatureRecord(
            name: 'A. Samir',
            role: 'PIC',
            timestamp: 1700100000000,
            imageBase64: _tinyPngDataUrl,
            isHandDrawn: true,
            verificationCode: 'D4E5F6',
          ),
          workers: '12',
        ),
      ],
    );
    final tapBytes = await PtwPdfService.buildPermitPdfBytes(
      permit: tap,
      allPermits: permits,
      logosOverride: testLogos,
    );
    expect(String.fromCharCodes(tapBytes.take(4)), '%PDF');

    // 2. 3-page TAP (> 4 book-ins triggers Daily Book-in / Book-out Log page)
    final tapManyBookins = tap.copyWith(
      bookins: [
        for (var i = 0; i < 6; i++)
          BookInRecord(
            id: 'bi_$i',
            date: '2026-12-0${i + 1}',
            blockPost: 'Block 12',
            blockNo: 'BP-$i',
            blockStart: '08:00',
            blockEnd: '14:00',
            workers: '10',
            pic: 'A. Samir',
            state: 'done',
            clear: true,
          ),
      ],
    );
    final tap3Bytes = await PtwPdfService.buildPermitPdfBytes(
      permit: tapManyBookins,
      allPermits: permits,
      logosOverride: testLogos,
    );
    expect(String.fromCharCodes(tap3Bytes.take(4)), '%PDF');
    expect(tap3Bytes.length, greaterThan(tapBytes.length));

    // 3. GWP (with EHS notes)
    final gwp = permits
        .firstWhere((p) => p.id == 's3')
        .copyWith(ehsNotes: 'Verify LOTO tags before energizing panels.');
    final gwpBytes = await PtwPdfService.buildPermitPdfBytes(
      permit: gwp,
      allPermits: permits,
      logosOverride: testLogos,
    );
    expect(String.fromCharCodes(gwpBytes.take(4)), '%PDF');

    // 4. SWAP (also test B10 3-logo configuration + EHS notes)
    final swap = permits.firstWhere((p) => p.id == 's5');
    final b10Swap = Permit(
      id: 'b10_swap',
      project: ProjectCode.b10,
      type: PermitType.swap,
      ref: 'RB10',
      status: 'host',
      updated: 0,
      ehsNotes: 'Wear dielectric gloves inside HV room.',
      fields: swap.fields,
      signatures: swap.signatures,
    );
    final swapBytes = await PtwPdfService.buildPermitPdfBytes(
      permit: b10Swap,
      allPermits: permits,
      logosOverride: testLogos,
    );
    expect(String.fromCharCodes(swapBytes.take(4)), '%PDF');

    // 5. ENR Notice (Cut line on UP -> auto adjacent Slackness 8 km/h + QR portal signatures)
    final enr = permits.firstWhere((p) => p.id == 's2').copyWith(
      fields: {
        ...permits.firstWhere((p) => p.id == 's2').fields,
        'requested': 'Cut line',
        'track': 'UP',
        'stage1Token': 'tok1',
        'stage2Token': 'tok2',
      },
      endorse: const EnrEndorsement(
        name: 'Eng. S. Mahmoud',
        date: '08/12/2026',
        timestamp: 1700000000000,
        signatureBase64: _tinyPngDataUrl,
        verificationCode: 'ABC123',
        channel: 'qr-portal',
      ),
      approval: const EnrApproval(
        name: 'Eng. T. Hassan',
        date: '08/12/2026',
        timestamp: 1700000500000,
        decision: 'Approved with conditions',
        conditions: '08:00-14:00 only',
        enrRefNo: 'ENR-2026-88',
        signatureBase64: _tinyPngDataUrl,
        verificationCode: 'DEF456',
        channel: 'qr-portal',
      ),
    );
    final enrBytes = await PtwPdfService.buildPermitPdfBytes(
      permit: enr,
      allPermits: permits,
      logosOverride: testLogos,
    );
    expect(String.fromCharCodes(enrBytes.take(4)), '%PDF');
  });

  test('TAP PDF carries its ENR Notice as the last page', () async {
    final permits = buildSamplePermits();
    final tap = permits.firstWhere((p) => p.id == 's1');
    final enr = permits.firstWhere((p) => p.id == 's2');
    expect(enr.tapId, tap.id);

    int pageCount(Uint8List bytes) => RegExp(r'/Type\s*/Page(?![a-zA-Z])')
        .allMatches(latin1.decode(bytes))
        .length;

    final withEnr = await PtwPdfService.buildPermitPdfBytes(
      permit: tap,
      allPermits: permits,
      logosOverride: testLogos,
    );
    final withoutEnr = await PtwPdfService.buildPermitPdfBytes(
      permit: tap,
      allPermits: permits.where((p) => p.id != enr.id).toList(),
      logosOverride: testLogos,
    );
    expect(pageCount(withoutEnr), 2);
    expect(pageCount(withEnr), 3);
  });
}
