import '../../data/models/permit_models.dart';
import '../../domain/ptw_engine.dart';
import '../config/ptw_config.dart';
import 'kp_parser.dart';

/// Builds a WhatsApp-ready daily operational brief for the active project.
abstract final class SiteBriefFormatter {
  static String buildDailyBrief({
    required ProjectCode project,
    required List<Permit> permits,
    required DateTime now,
  }) {
    final proj = kProjects[project]!;
    final todayIso = PtwFormatters.isoDate(now);
    final scoped = permits
        .where((p) => p.project == project && p.type != PermitType.enr)
        .toList();

    final openPermits = scoped
        .where((p) =>
            const {'open', 'overdue', 'suspended'}
                .contains(PtwEngine.effectiveStatus(p, now)))
        .toList();

    final s8 = PtwEngine.slackActive('Slackness 8 km/h', project, permits, now);
    final s30 = PtwEngine.slackActive('Slackness 30 km/h', project, permits, now);

    final buf = StringBuffer()
      ..writeln('ALSTOM PTW Online · Daily Site Brief (${proj.prefix})')
      ..writeln('Date: ${PtwFormatters.fmtDateDmy(todayIso)}')
      ..writeln('Open permits: ${openPermits.length}')
      ..writeln('Appendix 4 Slackness active today: 8 km/h (${s8.length}/2) · 30 km/h (${s30.length}/2)');

    final tapsToday = openPermits.where((p) => p.type == PermitType.tap).toList();
    if (tapsToday.isNotEmpty) {
      buf.writeln('\nTrack Works (${tapsToday.length}):');
      for (final t in tapsToday) {
        final enrSummary = PtwEngine.needsEnr(t)
            ? PtwEngine.enrSummaryLabel(t.fields)
            : 'Routine TAP (No ENR)';
        final todayWin =
            t.dailyWindows.where((w) => w.date == todayIso).firstOrNull;
        final winNote = todayWin != null
            ? ' | ${todayWin.effectiveStart}–${todayWin.effectiveEnd} [${todayWin.status}]'
            : '';
        buf.writeln(
          '• ${t.displayLabel} · KP ${t.strField('kpFrom')}–${t.strField('kpTo')} ${t.strField('track')} · $enrSummary$winNote',
        );
      }
    }

    final overdueList = openPermits
        .where((p) => PtwEngine.overdueDailyWindow(p, now) != null)
        .toList();
    if (overdueList.isNotEmpty) {
      buf.writeln('\nOVERDUE HANDBACK ALERTS:');
      for (final p in overdueList) {
        final ov = PtwEngine.overdueDailyWindow(p, now)!;
        buf.writeln(
          '! ${p.displayLabel} · ${PtwFormatters.fmtDateDmy(ov.date)} (${ov.effectiveStart}–${ov.effectiveEnd})',
        );
      }
    }

    return buf.toString().trim();
  }
}
