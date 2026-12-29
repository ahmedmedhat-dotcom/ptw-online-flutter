import 'package:flutter_test/flutter_test.dart';
import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/data/seed/simulation_permits.dart';
import 'package:alstom_ptw_online/domain/ptw_engine.dart';
import 'package:alstom_ptw_online/pdf/ptw_pdf_service.dart';
import 'support/pdf_words.dart';

void main() {
  test('demo permits follow the rules of the app, whatever day it is opened', () {
    for (var i = 0; i < 7; i++) {
      final now = DateTime(2026, 12, 28 + i, 10);
      final all = buildDemoPermits(now);
      expect({for (final p in all) p.id}.length, all.length, reason: 'ids');
      final numbers = [for (final p in all) if (p.number != null) p.number!];
      expect(numbers.toSet().length, numbers.length, reason: 'numbers');
      expect(all.every((p) => p.sample), isTrue);

      for (final p in buildSimulationPermits(now).where((p) => p.type != PermitType.enr)) {
        final f = p.fields;
        expect(PtwEngine.validatePermitDateRange(f['dateFrom'], f['dateTo']), isNull, reason: p.id);
        expect(PtwEngine.validateKps(p.type, f), isNull, reason: p.id);
        expect(PtwEngine.validateDailyTime(f), isNull, reason: p.id);
        expect(PtwEngine.validateEhsPermits(p.type, f), isNull, reason: p.id);
        if (p.signatures['pm'] != null) {
          final unsigned = p.copyWith(signatures: {...p.signatures}..remove('pm'));
          expect(p.signatures['pm']!.role, PtwEngine.pmOf(unsigned).code, reason: p.id);
        }
        expect(PtwEngine.effectiveStatus(p, now), p.status, reason: p.id);
      }
      final cut = all.firstWhere((p) => p.id == 'x3');
      expect(PtwEngine.enrOf(cut, all)?.number, 'CL1-ENR-0002');
      expect(cut.dailyWindows.where((w) => w.status == 'confirmed').single.date, startsWith('20'));
    }
    final all = buildDemoPermits();
    expect({for (final p in all) p.project}, ProjectCode.values.toSet());
    expect({for (final p in all) p.type}, PermitType.values.toSet());
  });

  test('every demo permit prints', () async {
    final all = buildDemoPermits();
    for (final p in buildSimulationPermits()) {
      final b = await PtwPdfService.buildPermitPdfBytes(
          permit: p, allPermits: all, logosOverride: testPdfLogos());
      expect(b.length, greaterThan(5000), reason: p.id);
    }
  });
}
