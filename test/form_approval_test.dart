import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';
import 'package:alstom_ptw_online/domain/ptw_engine.dart';
import 'package:alstom_ptw_online/pdf/form_shared.dart';
import 'package:alstom_ptw_online/pdf/ptw_pdf_service.dart';

import 'support/pdf_words.dart';

/// The forms are printed as the issued ones: approved by the PIC, EHS and the
/// Permit Manager; a Requester approval only when a separate Requester signed.
void main() {
  Permit sample(String id) => buildSamplePermits().firstWhere((p) => p.id == id);

  Permit withRequester(Permit p) => p.copyWith(signatures: {
        ...p.signatures,
        'req': const SignatureRecord(name: 'Old Requester', role: 'REQ', timestamp: 1),
      });

  List<String> labels(Permit p) =>
      [for (final (label, _) in PdfFormShared.approvalRows(p)) label];

  test('the approval table is PIC, EHS and Permit Manager', () {
    for (final id in ['s1', 's3']) {
      expect(labels(sample(id)), ['PIC', 'EHS', 'Permit Manager']);
    }
    expect(labels(sample('s1').copyWith(signatures: {})),
        ['PIC', 'EHS', 'Permit Manager']);
  });

  test('a separate Requester signature on an older permit is still printed', () {
    final rows = PdfFormShared.approvalRows(withRequester(sample('s1')));
    expect(rows.first.$1, 'Requester');
    expect(rows.first.$2?.name, 'Old Requester');
    expect(rows.length, 4);
  });

  test('the Requester line of Part 1 is filled, also when it is the PIC', () async {
    for (final id in ['s1', 's3']) {
      Future<int> words(String requester) async => pdfWords(
            await PtwPdfService.buildPermitPdfBytes(
              permit: sample(id).copyWith(
                  fields: {...sample(id).fields, 'requester': requester}),
              allPermits: const [],
              logosOverride: testPdfLogos(),
            ),
          );
      expect(await words('one two three four'), await words('one') + 3);
    }
  });

  test('form codes and revisions are those of the issued forms', () {
    String f(ProjectCode p, PermitType t) => '${formCode(p, t)} ${formRev(p, t)}';
    expect(f(ProjectCode.cl1, PermitType.tap), 'ALS-LT1-Secxx-OPC-TAP-FRM Rev B');
    expect(f(ProjectCode.cl1, PermitType.gwp), 'ALS-LT1-EISxx-OPC-GWP-FRM Rev B');
    expect(f(ProjectCode.cl1, PermitType.swap), 'ALS-LT1-EISxx-OPC-SWAP-FRM Rev B');
    expect(f(ProjectCode.cl2, PermitType.tap), 'CL2-PMG-FRM-TAP Rev B');
    expect(f(ProjectCode.cl3, PermitType.gwp), 'CL3-PMG-FRM-GWP Rev B');
    expect(f(ProjectCode.b10, PermitType.swap), 'B10-PMG-FRM-SWAP Rev A');
    // The ENR Notice is a page of the TAP form.
    expect(f(ProjectCode.cl1, PermitType.enr), f(ProjectCode.cl1, PermitType.tap));
    expect(f(ProjectCode.b10, PermitType.enr), 'B10-PMG-FRM-TAP Rev B');
  });

  test('confined space is an EHS permit of the TAP and the GWP', () {
    expect(kTapEhsPermits, containsAllInOrder(['Excavation', 'Confined space', 'Other']));
    expect(kGwpEhsPermits, containsAllInOrder(['Electrical', 'Confined space', 'Other']));
  });

  test('TAP and GWP: each EHS permit with its photo, at least one', () {
    const img = 'data:image/png;base64,AA';
    for (final type in [PermitType.tap, PermitType.gwp]) {
      String? check(Map<String, dynamic> f) => PtwEngine.validateEhsPermits(type, f);
      expect(check({'ehsP': {'Hot work': ''}, 'ehsPhotos': {'Hot work': [img]}}), isNull);
      for (final f in <Map<String, dynamic>>[
        {},
        {'ehsP': <String, String>{}},
        {'ehsP': {'Hot work': ''}},
        {'ehsP': {'Other': ''}, 'ehsPhotos': {'Other': [img]}},
        {'ehsNone': true},
      ]) {
        expect(check(f), isNotNull, reason: '$f');
      }
    }
    expect(PtwEngine.validateEhsPermits(PermitType.swap, {}), isNull);
  });

  test('excavation is an EHS permit of the GWP too', () {
    expect(kGwpEhsPermits, containsAllInOrder(['Lifting', 'Excavation', 'Electrical']));
  });

  test('TAP: request, log with closure, ENR Notice; more log pages when full', () async {
    final all = buildSamplePermits();
    Future<int> pages(int bookins, {bool enr = true}) async {
      final p = sample('s1');
      final bytes = await PtwPdfService.buildPermitPdfBytes(
        permit: p.copyWith(
            bookins: List.filled(bookins, p.bookins.first)),
        allPermits: enr ? all : const [],
        logosOverride: testPdfLogos(),
      );
      return RegExp(r'/Type\s*/Page\b(?!s)').allMatches(latin1.decode(bytes)).length;
    }

    expect(await pages(2), 3);
    expect(await pages(2, enr: false), 2);
    expect(await pages(32), 4);
  });
}
