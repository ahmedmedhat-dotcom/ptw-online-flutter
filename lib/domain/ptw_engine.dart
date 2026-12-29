import 'dart:math' as math;

import '../core/config/ptw_config.dart';
import '../core/utils/kp_parser.dart';
import '../data/models/permit_models.dart';

class RenewalStatusInfo {
  const RenewalStatusInfo({
    required this.dueMs,
    required this.overdue,
    required this.pending,
    required this.doneCount,
  });

  final int dueMs;
  final bool overdue;
  final RenewalRecord? pending;
  final int doneCount;
}

class RouteStep {
  const RouteStep({
    required this.title,
    this.signature,
    this.isDone = false,
    this.isCurrent = false,
  });

  final String title;
  final SignatureRecord? signature;
  final bool isDone;
  final bool isCurrent;
}

/// Pure domain logic mirroring `01_App/index.html` workflow, numbering,
/// clash detection, ENR rules, weekly renewals, and signature requirements.
abstract final class PtwEngine {
  static const int dayMs = 86400000;
  static const int maxPermitDays = 30;

  static const Set<String> signActs = {
    'submit',
    'approve',
    'reject',
    'resubmit',
    'enr-create',
    'enr-approve',
    'daily-enr-request',
    'daily-enr-confirm',
    'daily-handback',
    'issue',
    'go',
    'pmout',
    'renew',
    'closereq',
    'close',
    'suspend',
    'cancel-open',
  };

  static const Set<String> freshSignActs = {
    'issue',
    'close',
    'cancel-open',
  };

  static bool requiresSignature(String action) => signActs.contains(action);
  static bool requiresFreshSignature(String action) =>
      freshSignActs.contains(action);

  static String companyName(Map<String, dynamic> fields) {
    final co = (fields['company'] ?? '').toString();
    if (co == 'Subcontractor') {
      final sub = (fields['subName'] ?? '').toString().trim();
      return sub.isNotEmpty ? sub : 'Subcontractor';
    }
    return co;
  }

  /// Determines which Permit Manager handles a permit (`pmOf` in prototype):
  /// - TAP -> Executing company's PM, who also handles its ENR Notice. Once a
  ///   PM has signed (TAP issued, notice sent) it stays with that PM.
  /// - SWAP -> Host's PM
  /// - GWP -> Executing company's PM (Subcontractor uses `workFor`)
  static PtwRole _side(String? company, String? workFor) {
    if (company == 'ALSTOM' ||
        (company == 'Subcontractor' && workFor == 'ALSTOM')) {
      return PtwRole.pma;
    }
    return PtwRole.pmp;
  }

  static PtwRole pmOf(Permit p) {
    if (p.type == PermitType.enr || p.type == PermitType.tap) {
      final signed = p.signatures['pm']?.role;
      if (signed == PtwRole.pma.code) return PtwRole.pma;
      if (signed == PtwRole.pmp.code || p.type == PermitType.enr) {
        return PtwRole.pmp;
      }
    }
    if (p.type == PermitType.swap) {
      return _side(p.strField('host'), p.strField('workFor'));
    }
    return _side(p.strField('company'), p.strField('workFor'));
  }

  static bool needsEnr(Permit p) {
    final req = p.strField('enrReq');
    return p.type == PermitType.tap && req.isNotEmpty && req != 'None';
  }

  static Permit? enrOf(Permit tap, List<Permit> all) {
    for (final x in all) {
      if (x.type == PermitType.enr &&
          x.tapId == tap.id &&
          x.status != 'enr-rejected' &&
          isEnrCurrent(x, tap)) {
        return x;
      }
    }
    return null;
  }

  /// TAP fields that the ENR engineers sign for. When one of them changes, an
  /// earlier ENR Notice no longer covers the TAP. Mirrors `ENR_SCOPE_KEYS` in
  /// `supabase/functions/_shared/policy.ts`.
  static const List<String> enrScopeKeys = [
    'company', 'subName', 'workFor', 'pic', 'picPhone', 'line', 'station', 'track', 'kpFrom', 'kpTo',
    'zone', 'zone_o', 'dist', 'activity', 'activity_o', 'desc', 'enrReq',
    'dateFrom', 'dateTo', 'timeFrom', 'timeTo', 'workDays', 'excludedDates',
  ];

  /// Snapshot of [enrScopeKeys], stored on the ENR Notice as `tapScope`.
  static Map<String, String> tapScope(Map<String, dynamic> tapFields) {
    final out = <String, String>{};
    for (final k in enrScopeKeys) {
      final v = tapFields[k];
      final s = v is List
          ? ((v.map((e) => '$e').toList()..sort()).join(', '))
          : (v ?? '').toString().trim();
      if (s.isNotEmpty) out[k] = s;
    }
    return out;
  }

  /// False when the TAP was changed after [enr] was prepared: the engineers
  /// then signed for other dates, KPs, track or work. Notices made before the
  /// snapshot existed are current unless the TAP was resubmitted after them.
  static bool isEnrCurrent(Permit enr, Permit tap) {
    final snap = enr.fields['tapScope'];
    if (snap is Map) {
      final now = tapScope(tap.fields);
      return snap.length == now.length &&
          now.entries.every((e) => '${snap[e.key]}' == e.value);
    }
    final submitted = tap.signatures['req']?.timestamp;
    final prepared = enr.signatures['pm']?.timestamp;
    return submitted == null || prepared == null || submitted <= prepared;
  }

  /// TAP details to show or print on [enr]: what was signed for, not what the
  /// TAP says today.
  static Map<String, dynamic> enrTapFields(Permit enr, Permit? tap) {
    final snap = enr.fields['tapScope'];
    return {
      ...?tap?.fields,
      if (snap is Map)
        for (final k in enrScopeKeys)
          if (k != 'workDays' && k != 'excludedDates' && k != 'activity')
            k: (snap[k] ?? '').toString(),
    };
  }

  static bool isRoutine(Permit p) =>
      p.type == PermitType.gwp || (p.type == PermitType.tap && !needsEnr(p));

  /// Adjacent opposite track when operating on one track (`UP` <-> `DOWN`).
  static String? adjacentTrack(String? track) => switch ((track ?? '').trim()) {
        'UP' => 'DOWN',
        'DOWN' => 'UP',
        _ => null,
      };

  /// True when a TAP/ENR has `Cut line` on a single track, automatically triggering `Slackness 8 km/h` on the adjacent track.
  static bool hasAutoAdjacentSlackness8(
    Map<String, dynamic> fields, {
    String? trackOverride,
  }) {
    final req = (fields['enrReq'] ?? fields['requested'] ?? '').toString();
    if (req != 'Cut line') return false;
    final tr = trackOverride ?? (fields['track'] ?? '').toString();
    return adjacentTrack(tr) != null;
  }

  /// Option chip label unifying Cut line with adjacent-track Slackness 8 km/h.
  static String enrOptionLabel(String option, {String? track}) {
    if (option == 'Cut line') {
      final tr = (track ?? '').trim();
      final adj = adjacentTrack(tr);
      if (adj != null) {
        return 'Cut line ($tr) + Slackness 8 km/h ($adj)';
      }
      if (tr == 'Both') return 'Cut line (UP & DOWN)';
      return 'Cut line + Slackness 8 km/h (adj. track)';
    }
    if (option == 'Slackness 8 km/h') {
      return 'Slackness 8 km/h (only)';
    }
    return option;
  }

  /// Human-readable ENR requirement summary showing automatic adjacent 8 km/h slackness for single-track Cut line.
  static String enrSummaryLabel(
    Map<String, dynamic> fields, {
    String? trackOverride,
  }) {
    final req = (fields['enrReq'] ?? fields['requested'] ?? '').toString();
    if (req == 'Other') {
      final other = (fields['requested_o'] ?? '').toString().trim();
      return other.isNotEmpty ? 'Other: $other' : 'Other';
    }
    if (req == 'Cut line') {
      final tr = trackOverride ?? (fields['track'] ?? '').toString();
      final adj = adjacentTrack(tr);
      if (adj != null) {
        return 'Cut line ($tr) + Slackness 8 km/h ($adj)';
      }
      if (tr == 'Both') return 'Cut line (UP & DOWN)';
    }
    return req;
  }

  /// Default handback declaration matching single-track Cut line + adjacent 8 km/h slackness.
  static String defaultHandbackNote(Permit tap) {
    final req = tap.strField('enrReq');
    if (req == 'Cut line') {
      final tr = tap.strField('track');
      final adj = adjacentTrack(tr);
      if (adj != null) {
        return 'Line handed back ($tr) & 8 km/h slackness lifted ($adj)';
      }
      return 'Line handed back ($tr)';
    }
    return 'Slackness lifted';
  }

  /// User decision #3: Weekly renewal applies to GWP and ALL TAPs (including ENR TAPs).
  static bool supportsWeeklyRenewal(Permit p) =>
      p.type == PermitType.gwp || p.type == PermitType.tap;

  /// Parses `YYYY-MM-DD` strictly in UTC midnight to avoid DST day-count drift.
  static DateTime? parseIsoUtc(String? iso) {
    if (iso == null) return null;
    final parts = iso.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    final dt = DateTime.utc(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) return null;
    return dt;
  }

  /// Exact difference in days (`dateTo - dateFrom`).
  static int? permitDurationDays(String? dateFromIso, String? dateToIso) {
    final from = parseIsoUtc(dateFromIso);
    final to = parseIsoUtc(dateToIso);
    if (from == null || to == null) return null;
    return to.difference(from).inDays;
  }

  /// Enforces the exact 30-day hard cap across all permit types.
  static String? validatePermitDateRange(
    String? dateFromIso,
    String? dateToIso,
  ) {
    final days = permitDurationDays(dateFromIso, dateToIso);
    if (days == null) return 'Select Date from and Date to';
    if (days < 0) return 'Date to is before Date from';
    if (days > maxPermitDays) {
      return 'Maximum permit duration is 1 month (30 days). Split the work into a new permit.';
    }
    return null;
  }

  /// Photos attached to a request (also checked in `policy.ts`).
  static const int maxWorkersPhotos = 6;
  static const int maxEhsPhotos = 3;

  static List<String> workersPhotos(Map<String, dynamic> fields) =>
      _photos(fields['workersPhotos']);

  /// EHS permit type -> its photos.
  static Map<String, List<String>> ehsPhotos(Map<String, dynamic> fields) {
    final raw = fields['ehsPhotos'];
    return {
      if (raw is Map)
        for (final e in raw.entries)
          if (_photos(e.value).isNotEmpty) '${e.key}': _photos(e.value),
    };
  }

  /// TAP and GWP: at least one EHS permit, each with its photo. Also checked in
  /// `policy.ts`.
  static String? validateEhsPermits(PermitType type, Map<String, dynamic> fields) {
    if (type != PermitType.tap && type != PermitType.gwp) return null;
    final raw = fields['ehsP'];
    final chosen = raw is Map ? raw : const {};
    if (chosen.isEmpty) return 'Select the EHS permits of the work';
    final photos = ehsPhotos(fields);
    for (final e in chosen.entries) {
      if (!photos.containsKey('${e.key}') ||
          (e.key == 'Other' && '${e.value ?? ''}'.trim().isEmpty)) {
        return 'Upload each selected EHS permit ("Other": also write which one)';
      }
    }
    return null;
  }

  static List<String> _photos(dynamic v) =>
      v is List ? v.whereType<String>().toList() : <String>[];

  /// Every attached photo with its title, in the order they are printed.
  static List<(String title, String image)> attachedPhotos(
      Map<String, dynamic> fields) {
    final groups = {
      'Workers list': workersPhotos(fields),
      for (final e in ehsPhotos(fields).entries)
        'EHS permit – ${e.key}': e.value,
    };
    return [
      for (final g in groups.entries)
        for (var i = 0; i < g.value.length; i++)
          (
            g.value.length == 1 ? g.key : '${g.key} (${i + 1} of ${g.value.length})',
            g.value[i],
          ),
    ];
  }

  /// Longest working time a day: one shift.
  static const int maxShiftHours = 12;

  /// Minutes from `timeFrom` to `timeTo`; past midnight counts into the next
  /// day, and equal times mean a full day. Null when a time is missing.
  static int? dailyMinutes(Map<String, dynamic> fields) {
    final a = _parseHm(fields['timeFrom']?.toString());
    final b = _parseHm(fields['timeTo']?.toString());
    if (a == null || b == null) return null;
    final m = (b.$1 * 60 + b.$2 - a.$1 * 60 - a.$2) % (24 * 60);
    return m == 0 ? 24 * 60 : m;
  }

  static String? validateDailyTime(Map<String, dynamic> fields) {
    final m = dailyMinutes(fields);
    if (m == null) return 'Select Time from and Time to';
    if (m > maxShiftHours * 60) {
      return 'Maximum daily working time is $maxShiftHours hours (now ${durationLabel(m)}).';
    }
    return null;
  }

  static String durationLabel(int minutes) => minutes % 60 == 0
      ? '${minutes ~/ 60} h'
      : '${minutes ~/ 60} h ${minutes % 60} min';

  static bool isPhone(String text) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final t = text.trim().split('').map((c) {
      final i = arabic.indexOf(c);
      return i < 0 ? c : '$i';
    }).join();
    final digits = t.replaceAll(RegExp(r'\D'), '').length;
    return RegExp(r'^\+?[\d ()-]+$').hasMatch(t) && digits >= 8 && digits <= 15;
  }

  /// PIC name and phone. Older permits keep both in `pic`.
  static (String, String) splitPic(Map<String, dynamic> fields) {
    final name = (fields['pic'] ?? '').toString().trim();
    final phone = (fields['picPhone'] ?? '').toString().trim();
    final cut = name.lastIndexOf('/');
    if (phone.isEmpty && cut > 0 && isPhone(name.substring(cut + 1))) {
      return (name.substring(0, cut).trim(), name.substring(cut + 1).trim());
    }
    return (name, phone);
  }

  /// `name / phone`, as printed on the forms.
  static String picLabel(Map<String, dynamic> fields) {
    final (name, phone) = splitPic(fields);
    return phone.isEmpty ? name : '$name / $phone';
  }

  static int? _endOfIsoDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final parsed = DateTime.tryParse('${iso.trim()}T23:59:59');
    return parsed?.millisecondsSinceEpoch;
  }

  static int? validUntil(Permit p, [DateTime? now]) {
    if (p.openedAt == null) return null;
    final dateTo = p.strField('dateTo').isNotEmpty
        ? p.strField('dateTo')
        : PtwFormatters.isoDate(now);
    final cap = p.openedAt! + maxPermitDays * dayMs;
    final e = _endOfIsoDate(dateTo) ?? cap;
    return cap < e ? cap : e;
  }

  static RenewalStatusInfo? renewalStatus(Permit p, DateTime now) {
    if (!supportsWeeklyRenewal(p) || p.openedAt == null) return null;
    final done = p.renewals.where((r) => r.pm != null).toList();
    final base = done.isNotEmpty ? done.last.pm!.timestamp : p.openedAt!;
    final dueMs = base + 7 * dayMs;
    RenewalRecord? pending;
    for (final r in p.renewals) {
      if (r.pm == null) {
        pending = r;
        break;
      }
    }
    return RenewalStatusInfo(
      dueMs: dueMs,
      overdue: now.millisecondsSinceEpoch > dueMs,
      pending: pending,
      doneCount: done.length,
    );
  }

  static String effectiveStatus(Permit p, DateTime now) {
    if (p.status == 'open') {
      final v = validUntil(p, now);
      if (v != null && now.millisecondsSinceEpoch > v) {
        return 'expired';
      }
      final rn = renewalStatus(p, now);
      if (rn != null && rn.overdue) {
        return 'overdue';
      }
    }
    return p.status;
  }

  /// Workers are inside: the PM gave the go-ahead and the PIC has not booked
  /// out, whatever happened to the permit meanwhile.
  static bool peopleOnTrack(Permit p) => p.bookins.any((b) => b.state == 'in');

  static BookInRecord? activeBookIn(Permit p) {
    for (final b in p.bookins) {
      if (b.state != 'done') return b;
    }
    return null;
  }

  static (int, int)? _parseHm(String? hm) {
    final s = (hm ?? '').trim();
    final parts = s.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return (h, m);
  }

  /// Local start DateTime for an execution window anchored to [isoDate].
  static DateTime? windowStartDateTime(String isoDate, String hm) {
    final u = parseIsoUtc(isoDate);
    if (u == null) return null;
    final parsed = _parseHm(hm) ?? (8, 0);
    return DateTime(u.year, u.month, u.day, parsed.$1, parsed.$2);
  }

  /// Local end DateTime anchored to [isoDate]; adds +1 day for overnight windows (e.g. 23:00-02:00).
  static DateTime? windowEndDateTime(
    String isoDate,
    String startHm,
    String endHm,
  ) {
    final u = parseIsoUtc(isoDate);
    if (u == null) return null;
    final start = _parseHm(startHm) ?? (8, 0);
    final end = _parseHm(endHm) ?? (14, 0);
    final startMin = start.$1 * 60 + start.$2;
    final endMin = end.$1 * 60 + end.$2;
    final baseEnd = DateTime(u.year, u.month, u.day, end.$1, end.$2);
    if (endMin <= startMin) {
      return baseEnd.add(const Duration(days: 1));
    }
    return baseEnd;
  }

  /// Computes scheduled working dates in `[dateFromIso..dateToIso]` matching [workDays] and excluding [excludedDates].
  static List<String> computeScheduledWorkDates(
    String dateFromIso,
    String dateToIso,
    List<int> workDays,
    List<String> excludedDates,
  ) {
    final from = parseIsoUtc(dateFromIso);
    final to = parseIsoUtc(dateToIso);
    if (from == null || to == null || to.isBefore(from)) return const [];
    final allowed = workDays.isEmpty
        ? const {6, 7, 1, 2, 3, 4}
        : workDays.toSet();
    final excluded = excludedDates.toSet();
    final total = to.difference(from).inDays;
    final limit = total > maxPermitDays ? maxPermitDays : total;
    final out = <String>[];
    for (var i = 0; i <= limit; i++) {
      final d = from.add(Duration(days: i));
      final iso =
          '${d.year}-${PtwFormatters.pad2(d.month)}-${PtwFormatters.pad2(d.day)}';
      if (allowed.contains(d.weekday) && !excluded.contains(iso)) {
        out.add(iso);
      }
    }
    return out;
  }

  /// Generates planned Daily ENR Windows for an issued ENR TAP.
  static List<DailyEnrWindow> generateDailyWindows(
    Permit tap,
    Permit? masterEnr,
  ) {
    if (!needsEnr(tap)) return const [];
    final df = (masterEnr?.strField('dateFrom').isNotEmpty ?? false)
        ? masterEnr!.strField('dateFrom')
        : tap.strField('dateFrom');
    final dt = (masterEnr?.strField('dateTo').isNotEmpty ?? false)
        ? masterEnr!.strField('dateTo')
        : tap.strField('dateTo');
    final tfRaw = (masterEnr?.strField('timeFrom').isNotEmpty ?? false)
        ? masterEnr!.strField('timeFrom')
        : tap.strField('timeFrom');
    final ttRaw = (masterEnr?.strField('timeTo').isNotEmpty ?? false)
        ? masterEnr!.strField('timeTo')
        : tap.strField('timeTo');
    final tf = tfRaw.isNotEmpty ? tfRaw : '08:00';
    final tt = ttRaw.isNotEmpty ? ttRaw : '14:00';
    final reqType = enrSummaryLabel(
      masterEnr?.fields ?? tap.fields,
      trackOverride: tap.strField('track'),
    );

    // The ENR dates count only inside the permit's own dates.
    final tapFrom = tap.strField('dateFrom');
    final tapTo = tap.strField('dateTo');
    final dates = computeScheduledWorkDates(
      df.compareTo(tapFrom) < 0 ? tapFrom : df,
      tapTo.isNotEmpty && dt.compareTo(tapTo) > 0 ? tapTo : dt,
      tap.workingDays(),
      tap.excludedDates(),
    );
    return [
      for (var i = 0; i < dates.length; i++)
        DailyEnrWindow(
          id: 'dw_${tap.id}_${i + 1}',
          date: dates[i],
          plannedStart: tf,
          plannedEnd: tt,
          requestType: reqType,
          status: 'planned',
        ),
    ];
  }

  /// D-1 rule (24h before window start): surfaces task to PIC to request tomorrow's daily window.
  static bool isWindowPicD1Requestable(DailyEnrWindow w, DateTime now) {
    if (w.status != 'planned') return false;
    final start = windowStartDateTime(w.date, w.effectiveStart);
    final end = windowEndDateTime(w.date, w.effectiveStart, w.effectiveEnd);
    if (start == null || end == null) return false;
    final d1Trigger = start.subtract(const Duration(hours: 24));
    return !now.isBefore(d1Trigger) && !now.isAfter(end);
  }

  static bool isWindowOverdueHandback(DailyEnrWindow w, DateTime now) {
    if (w.status != 'active') return false;
    final end = windowEndDateTime(w.date, w.effectiveStart, w.effectiveEnd);
    if (end == null) return false;
    return now.isAfter(end);
  }

  static DailyEnrWindow? overdueDailyWindow(Permit tap, DateTime now) {
    for (final w in tap.dailyWindows) {
      if (isWindowOverdueHandback(w, now)) return w;
    }
    return null;
  }

  static DailyEnrWindow? nextPicRequestableDailyWindow(Permit tap, DateTime now) {
    for (final w in tap.dailyWindows) {
      if (isWindowPicD1Requestable(w, now)) return w;
    }
    return null;
  }

  /// Surfaces to Permit Manager as soon as PIC marks the daily window `'requested'`.
  static DailyEnrWindow? nextPmConfirmableDailyWindow(Permit tap, DateTime now) {
    for (final w in tap.dailyWindows) {
      if (w.status != 'requested') continue;
      final end = windowEndDateTime(w.date, w.effectiveStart, w.effectiveEnd);
      if (end == null || !now.isAfter(end)) return w;
    }
    return null;
  }

  static DailyEnrWindow? currentConfirmedDailyWindow(Permit tap, DateTime now) {
    final todayStr = PtwFormatters.isoDate(now);
    final yesterdayStr =
        PtwFormatters.isoDate(now.subtract(const Duration(days: 1)));
    for (final w in tap.dailyWindows) {
      if (w.status != 'confirmed') continue;
      if (w.date != todayStr && w.date != yesterdayStr) continue;
      final end = windowEndDateTime(w.date, w.effectiveStart, w.effectiveEnd);
      if (end == null) continue;
      if (!now.isAfter(end)) return w;
    }
    return null;
  }

  static String? bookInBlockReason(Permit tap, DateTime now) {
    if (!needsEnr(tap) || tap.dailyWindows.isEmpty) return null;
    final ov = overdueDailyWindow(tap, now);
    if (ov != null) {
      return 'Previous daily window (${PtwFormatters.fmtDateDmy(ov.date)}) has no line handback recorded. Close it before opening a new shift.';
    }
    final activeConfirmed = currentConfirmedDailyWindow(tap, now);
    if (activeConfirmed == null) {
      return 'No confirmed Daily ENR Window for today. Permit Manager must confirm the daily window first.';
    }
    final start = windowStartDateTime(
      activeConfirmed.date,
      activeConfirmed.effectiveStart,
    );
    if (start != null &&
        now.isBefore(start.subtract(const Duration(minutes: 30)))) {
      return 'Daily ENR Window (${activeConfirmed.effectiveStart}–${activeConfirmed.effectiveEnd}) has not started yet (book-in opens 30 min before start).';
    }
    return null;
  }

  /// Date of the shift a book-in at [now] belongs to: after midnight, a block
  /// such as 23:00-02:00 still belongs to the evening before.
  static String shiftDate(DateTime now, String startHm, String endHm) {
    final yesterday = PtwFormatters.isoDate(
        DateTime(now.year, now.month, now.day - 1));
    if (_parseHm(startHm) != null && _parseHm(endHm) != null) {
      final end = windowEndDateTime(yesterday, startHm, endHm);
      if (end != null && now.isBefore(end)) return yesterday;
    }
    return PtwFormatters.isoDate(now);
  }

  static String? closureBlockReason(Permit tap, DateTime now) {
    if (peopleOnTrack(tap)) {
      return 'Workers are still booked in. Book out before closing the permit.';
    }
    if (tap.bookins.any((b) => b.state == 'out')) {
      return 'The Permit Manager must record the book-out before closing the permit.';
    }
    for (final w in tap.dailyWindows) {
      if (w.status == 'active') {
        return 'Record line handback / lift slackness for active daily window (${PtwFormatters.fmtDateDmy(w.date)}) before closing the permit.';
      }
    }
    return null;
  }

  static List<Permit> slackActive(
    String enrReq,
    ProjectCode project,
    List<Permit> all,
    DateTime now,
  ) {
    final todayStr = PtwFormatters.isoDate(now);
    return all.where((p) {
      if (p.project != project || p.type != PermitType.tap) return false;
      final req = p.strField('enrReq');
      final matchesDirect = req == enrReq;
      final matchesAutoAdj8 =
          enrReq == 'Slackness 8 km/h' && hasAutoAdjacentSlackness8(p.fields);
      if (!matchesDirect && !matchesAutoAdj8) return false;
      final eff = effectiveStatus(p, now);
      if (!const {'open', 'overdue', 'suspended'}.contains(eff)) return false;
      final df = p.strField('dateFrom');
      final dt = p.strField('dateTo');
      if (df.compareTo(todayStr) > 0 || dt.compareTo(todayStr) < 0) {
        return false;
      }
      if (p.dailyWindows.isNotEmpty) {
        final todayWin = p.dailyWindows.where((w) => w.date == todayStr).firstOrNull;
        if (todayWin == null ||
            todayWin.status == 'cancelled-enr' ||
            todayWin.status == 'not-used') {
          return false;
        }
      }
      return true;
    }).toList();
  }

  /// Other TAPs that already use slackness [enrReq] on a date [p] also works,
  /// on the date with the most of them (Appendix 4 allows two at a time).
  static List<Permit> slackOnSameDates(
    String enrReq,
    Permit p,
    List<Permit> all,
    DateTime now,
  ) {
    final others = all.where((x) {
      if (x.id == p.id ||
          x.project != p.project ||
          x.type != PermitType.tap) {
        return false;
      }
      final uses = x.strField('enrReq') == enrReq ||
          (enrReq == 'Slackness 8 km/h' && hasAutoAdjacentSlackness8(x.fields));
      return uses &&
          const {'open', 'overdue', 'suspended'}
              .contains(effectiveStatus(x, now));
    }).toList();
    final dates = {for (final x in others) x.id: _effectiveActiveDates(x)};
    var worst = const <Permit>[];
    for (final d in _effectiveActiveDates(p)) {
      final onDay = others.where((x) => dates[x.id]!.contains(d)).toList();
      if (onDay.length > worst.length) worst = onDay;
    }
    return worst;
  }

  /// Minutes of [date] this TAP may use the track: (start, end), end over
  /// 1440 for work that passes midnight. Null when no hours are given.
  static (int, int)? _hoursOn(Permit p, String date) {
    final w = p.dailyWindows.where((w) => w.date == date).firstOrNull;
    final s = _parseHm(w?.effectiveStart ?? p.strField('timeFrom'));
    final e = _parseHm(w?.effectiveEnd ?? p.strField('timeTo'));
    if (s == null || e == null) return null;
    final start = s.$1 * 60 + s.$2;
    final end = e.$1 * 60 + e.$2;
    return (start, end <= start ? end + 1440 : end);
  }

  /// True when work of [a] that starts on one of [aDates] runs past midnight
  /// into work of [b] on the next day.
  static bool _runsInto(
      Permit a, Set<String> aDates, Permit b, Set<String> bDates) {
    for (final d in aDates) {
      final end = _hoursOn(a, d)?.$2 ?? 0;
      if (end <= 1440) continue;
      final u = parseIsoUtc(d);
      if (u == null) continue;
      final next = PtwFormatters.isoDate(u.add(const Duration(days: 1)));
      if (bDates.contains(next) &&
          (_hoursOn(b, next)?.$1 ?? 0) < end - 1440) {
        return true;
      }
    }
    return false;
  }

  static Set<String> _effectiveActiveDates(Permit tap) {
    if (tap.dailyWindows.isNotEmpty) {
      return tap.dailyWindows
          .where((w) => w.status != 'cancelled-enr' && w.status != 'not-used')
          .map((w) => w.date)
          .toSet();
    }
    return computeScheduledWorkDates(
      tap.strField('dateFrom'),
      tap.strField('dateTo'),
      tap.workingDays(),
      tap.excludedDates(),
    ).toSet();
  }

  static List<Permit> findClashes(
    Permit p,
    List<Permit> all,
    DateTime now,
  ) {
    final pFrom = p.strField('dateFrom');
    final pTo = p.strField('dateTo');
    final today = PtwFormatters.isoDate(now);
    final dayBefore = _shiftIso(pFrom, -1);
    final dayAfter = _shiftIso(pTo, 1);
    bool running(Permit x) => const {'open', 'overdue', 'suspended'}
        .contains(effectiveStatus(x, now));

    final candidates = all.where((x) {
      if (x.project != p.project || x.id == p.id || x.number == null) {
        return false;
      }
      // Workers still inside occupy the place today, even when the permit is
      // expired, closing or cancelled.
      if (peopleOnTrack(x) &&
          pFrom.compareTo(today) <= 0 &&
          pTo.compareTo(today) >= 0) {
        return true;
      }
      if (!running(x)) return false;
      final xFrom = x.strField('dateFrom');
      final xTo = x.strField('dateTo');
      // One day either side: a night shift can run into the next day.
      final (lo, hi) =
          p.type == PermitType.tap ? (dayBefore, dayAfter) : (pFrom, pTo);
      return xFrom.compareTo(hi) <= 0 && xTo.compareTo(lo) >= 0;
    });

    if (p.type == PermitType.tap) {
      final pTrack = p.strField('track');
      final pKp = _kpRange(p);
      final pDates = _effectiveActiveDates(p);

      return candidates.where((x) {
        if (x.type != PermitType.tap) return false;
        final xTrack = x.strField('track');
        final affectsAdjacent = hasAutoAdjacentSlackness8(p.fields) ||
            hasAutoAdjacentSlackness8(x.fields);
        final trackOverlap = affectsAdjacent ||
            xTrack == pTrack ||
            xTrack == 'Both' ||
            pTrack == 'Both';
        if (!trackOverlap) return false;
        // A KP that cannot be read may be anywhere: warn rather than miss it.
        final xKp = _kpRange(x);
        if (pKp != null &&
            xKp != null &&
            !(xKp.$1 <= pKp.$2 && xKp.$2 >= pKp.$1)) {
          return false;
        }
        final xDates = running(x) ? _effectiveActiveDates(x) : <String>{};
        if (peopleOnTrack(x)) xDates.add(today);
        if (pDates.isEmpty || xDates.isEmpty) return true;
        return pDates.intersection(xDates).isNotEmpty ||
            _runsInto(x, xDates, p, pDates) ||
            _runsInto(p, pDates, x, xDates);
      }).toList();
    }

    String norm(String s) => s.trim().toLowerCase();
    final bldg = norm(p.strField('building'));
    final room = norm(p.strField('room'));
    return candidates.where((x) {
      if (x.type == PermitType.tap) return false;
      return norm(x.strField('building')) == bldg &&
          norm(x.strField('room')) == room;
    }).toList();
  }

  static String _shiftIso(String iso, int days) {
    final d = parseIsoUtc(iso);
    return d == null
        ? iso
        : PtwFormatters.isoDate(d.add(Duration(days: days)));
  }

  static (double, double)? _kpRange(Permit p) {
    final a = PtwFormatters.parseKpMetersOrNull(p.strField('kpFrom'));
    final b = PtwFormatters.parseKpMetersOrNull(p.strField('kpTo'));
    if (a == null || b == null) return null;
    return a <= b ? (a, b) : (b, a);
  }

  /// Refuses a TAP whose KPs cannot be read: its clashes would be missed.
  static String? validateKps(PermitType type, Map<String, dynamic> fields) {
    if (type != PermitType.tap) return null;
    for (final k in const ['kpFrom', 'kpTo']) {
      if (PtwFormatters.parseKpMetersOrNull(fields[k]?.toString()) == null) {
        return 'KP not understood: "${fields[k] ?? ''}". Write it like 12+300 or 12.3.';
      }
    }
    return null;
  }

  /// User-approved Appendix 4 check: moveable 30 km/h slackness is limited
  /// to 500 m for each side of track (one UP, one DOWN).
  static String? slackness30LengthWarning(Map<String, dynamic> fields) {
    if ((fields['enrReq'] ?? '').toString() != 'Slackness 30 km/h') {
      return null;
    }
    final explicitLen = double.tryParse((fields['length'] ?? '').toString());
    final kpA = PtwFormatters.parseKpMetersOrNull(fields['kpFrom']?.toString());
    final kpB = PtwFormatters.parseKpMetersOrNull(fields['kpTo']?.toString());
    final computedLen =
        (kpA != null && kpB != null) ? (kpB - kpA).abs() : 0.0;
    final length = explicitLen ?? computedLen;
    if (length > 500) {
      return 'Appendix 4 warning: Moveable 30 km/h slackness is limited to 500 m per track side (current length: ${length.round()} m).';
    }
    return null;
  }

  /// Warns when another 30 km/h TAP already occupies the same track side on
  /// one of the same dates.
  static String? slackness30SideWarning(
    Permit p,
    List<Permit> all,
    DateTime now,
  ) {
    if (p.type != PermitType.tap || p.strField('enrReq') != 'Slackness 30 km/h') {
      return null;
    }
    final pTrack = p.strField('track');
    for (final x in all.where((x) => x.id != p.id)) {
      final xt = x.strField('track');
      if ((xt == pTrack || xt == 'Both' || pTrack == 'Both') &&
          slackOnSameDates('Slackness 30 km/h', p, [x], now).isNotEmpty) {
        return 'Appendix 4 warning: ${x.number ?? x.displayLabel} already has 30 km/h slackness on $xt on the same dates (limit is one UP and one DOWN, max 500 m each).';
      }
    }
    return null;
  }

  /// LOT 1 permit numbers name the sector (TAP) or the building (GWP, SWAP),
  /// see section 13 of its procedure. The PIC gives it as `numCode`.
  static bool asksNumberCode(ProjectCode project, PermitType type) =>
      project == ProjectCode.cl1 && type != PermitType.enr;

  /// `sec 1` -> `Sec01`, `eis1` -> `EIS01`, `l-3` -> `L003`; null when it is
  /// not a code for this permit type. Mirrors `NUM_CODE` in `policy.ts`.
  static String? numberCode(PermitType type, String raw) {
    final m = RegExp(
      type == PermitType.tap
          ? r'^(sec)[\s-]*(\d{1,2})$'
          : r'^(?:(eis|ser)[\s-]*(\d{1,2})|(l)[\s-]*(\d{1,3}))$',
      caseSensitive: false,
    ).firstMatch(raw.trim());
    if (m == null) return null;
    if (type == PermitType.tap) return 'Sec${m[2]!.padLeft(2, '0')}';
    return m[3] != null
        ? 'L${m[4]!.padLeft(3, '0')}'
        : '${m[1]!.toUpperCase()}${m[2]!.padLeft(2, '0')}';
  }

  /// A permit number without its last four digits. [blankCode] is for the
  /// empty number box of a form whose code is not known.
  static String numberPrefix(
    ProjectCode project,
    PermitType type,
    Map<String, dynamic> fields, {
    bool blankCode = false,
  }) {
    if (asksNumberCode(project, type)) {
      final code = numberCode(type, (fields['numCode'] ?? '').toString()) ??
          (blankCode ? (type == PermitType.tap ? 'Secxx' : 'EISxx') : null);
      if (code != null) return 'ALS-LT1-$code-OPC-${type.code}-FRM-';
    }
    return '${kProjects[project]!.prefix}-${type.code}-';
  }

  static final _chrono = RegExp(r'-(\d+)$');

  /// The running number at the end of a permit number (0 without one).
  static int chronoOf(String? number) =>
      int.tryParse(_chrono.firstMatch(number ?? '')?.group(1) ?? '') ?? 0;

  /// One running number per project and type, whatever the sector or building.
  /// On the server the number comes from `next_permit_number` instead.
  static String nextPermitNumber(
    ProjectCode project,
    PermitType type,
    List<Permit> all, {
    Map<String, dynamic> fields = const {},
  }) {
    var maxNum = 0;
    for (final p in all) {
      if (p.project != project || p.type != type) continue;
      maxNum = math.max(maxNum, chronoOf(p.number));
    }
    return '${numberPrefix(project, type, fields)}${(maxNum + 1).toString().padLeft(4, '0')}';
  }

  /// `todoForRole` for many permits at once. Indexes the ENR Notices by TAP
  /// a single time, so a list of n permits costs O(n) instead of O(n²).
  /// Returns permit id -> todo text, only for permits that have one.
  static Map<String, String> todosForRole(
    Iterable<Permit> permits,
    PtwRole role,
    List<Permit> all,
    DateTime now, {
    String? userName,
  }) {
    final enrsByTap = <String, List<Permit>>{};
    for (final x in all) {
      final tap = x.tapId;
      if (x.type == PermitType.enr && tap != null) {
        (enrsByTap[tap] ??= <Permit>[]).add(x);
      }
    }
    final out = <String, String>{};
    for (final p in permits) {
      final t = todoForRole(p, role, enrsByTap[p.id] ?? const <Permit>[], now,
          userName: userName);
      if (t != null) out[p.id] = t;
    }
    return out;
  }

  /// Why [userName] may not book in or [out] on [p]: only the PIC who
  /// requested the permit does. Whoever booked in may also book out (book-ins
  /// made before this rule).
  static String? bookOwnerBlock(Permit p, String userName, {bool out = false}) {
    final owner = (p.signatures['pic']?.name ?? '').trim();
    final me = userName.trim();
    if (owner.isEmpty || owner == me) return null;
    if (out && activeBookIn(p)?.pic.trim() == me) return null;
    return 'Only the PIC who requested this permit ($owner) can book ${out ? 'out' : 'in'}.';
  }

  /// With [userName], tasks only that person may do are left out for others.
  static String? todoForRole(
    Permit p,
    PtwRole role,
    List<Permit> all,
    DateTime now, {
    String? userName,
  }) {
    final s = effectiveStatus(p, now);
    final pm = pmOf(p);
    final booksOut = role == PtwRole.pic &&
        (userName == null || bookOwnerBlock(p, userName, out: true) == null);

    if (p.type == PermitType.enr) {
      if (role == pm &&
          const {'enr-sent', 'enr-endorsed'}.contains(p.status)) {
        return 'Record ENR response';
      }
      return null;
    }
    if (s == 'pic') return role == PtwRole.pic ? 'Check the request' : null;
    if (s == 'ehs') return role == PtwRole.ehs ? 'Validate' : null;
    if (s == 'host') {
      return role == PtwRole.host ? 'Approve use of the area' : null;
    }
    if (s == 'pm' && role == pm) {
      if (needsEnr(p)) {
        final enr = enrOf(p, all);
        if (enr == null) return 'Prepare ENR Notice';
        if (enr.status == 'returned') return 'ENR returned · revise';
        if (enr.status != 'approved') return null;
      }
      return 'Issue permit';
    }
    if (s == 'rejected') {
      return role == PtwRole.pic ? 'Revise and resubmit' : null;
    }
    // Whatever happened to the permit, people on the track come first.
    if (const {'suspended', 'closing', 'cancelled'}.contains(s)) {
      final b = activeBookIn(p);
      if (b?.state == 'in' && booksOut) return 'Book out now';
      if (b?.state == 'out' && role == pm) return 'Record book-out';
      if (s == 'cancelled') return null;
    }
    if (s == 'suspended') {
      return role == pm ? 'Decide restart' : null;
    }
    if (s == 'closing') {
      final closer = p.type == PermitType.swap ? PtwRole.host : pm;
      return role == closer ? 'Confirm closure' : null;
    }

    if (p.type == PermitType.tap &&
        needsEnr(p) &&
        (s == 'open' || s == 'overdue')) {
      final ov = overdueDailyWindow(p, now);
      if (ov != null) {
        if (booksOut && activeBookIn(p)?.state != 'out') {
          return 'OVERDUE: Hand back line (${PtwFormatters.fmtDateDmy(ov.date)})';
        }
        if (role == pm) {
          return 'OVERDUE: Daily window unclosed (${PtwFormatters.fmtDateDmy(ov.date)})';
        }
      }
    }

    final bi = activeBookIn(p);
    if (bi != null) {
      if (bi.state == 'requested') {
        return role == pm && (s == 'open' || s == 'overdue')
            ? 'Give go-ahead'
            : null;
      }
      if (bi.state == 'in') {
        return booksOut
            ? 'Book out before ${bi.blockEnd.isNotEmpty ? bi.blockEnd : 'end of work'}'
            : null;
      }
      if (bi.state == 'out') {
        return role == pm ? 'Record book-out' : null;
      }
    }

    if (p.type == PermitType.tap &&
        needsEnr(p) &&
        (s == 'open' || s == 'overdue')) {
      if (role == pm) {
        final dw = nextPmConfirmableDailyWindow(p, now);
        if (dw != null) {
          return 'Confirm daily ENR (${PtwFormatters.fmtDateDmy(dw.date)} ${dw.effectiveStart}–${dw.effectiveEnd})';
        }
      }
      if (role == PtwRole.pic && bi == null) {
        final cw = currentConfirmedDailyWindow(p, now);
        if (cw != null) {
          if (userName != null && bookOwnerBlock(p, userName) != null) {
            return null;
          }
          return 'Book in · window ${cw.effectiveStart}–${cw.effectiveEnd}';
        }
        final reqDw = nextPicRequestableDailyWindow(p, now);
        if (reqDw != null) {
          return 'Request daily ENR (${PtwFormatters.fmtDateDmy(reqDw.date)} ${reqDw.plannedStart}–${reqDw.plannedEnd})';
        }
      }
    }

    if (s == 'open' || s == 'overdue') {
      final rn = renewalStatus(p, now);
      if (rn != null &&
          (rn.overdue ||
              (rn.dueMs - now.millisecondsSinceEpoch) < dayMs ||
              rn.pending != null)) {
        final pe = rn.pending;
        final next = pe == null
            ? PtwRole.pic
            : (pe.ehs == null ? PtwRole.ehs : pm);
        if (role == next) return 'Sign weekly renewal';
      }
    }

    return null;
  }

  static List<RouteStep> routeSteps(Permit p, List<Permit> all) {
    final raw = <(String, SignatureRecord?)>[];
    if (p.type == PermitType.enr) {
      raw.add(('Prepared · PM', p.signatures['pm']));
      raw.add((
        'Resident engineer',
        p.endorse == null
            ? null
            : SignatureRecord(
                name: p.endorse!.name,
                role: 'ENR',
                timestamp: p.endorse!.timestamp,
              ),
      ));
      raw.add((
        'Track engineering',
        p.approval == null
            ? null
            : SignatureRecord(
                name: p.approval!.name,
                role: 'ENR',
                timestamp: p.approval!.timestamp,
              ),
      ));
    } else {
      final req = p.signatures['req'];
      if (p.status != 'pic' && (req == null || req.role == PtwRole.pic.code)) {
        raw.add(('Request · PIC', req ?? p.signatures['pic']));
      } else {
        // Sent before the PIC became the requester.
        raw.add(('Request', req));
        raw.add(('Check · PIC', p.signatures['pic']));
      }
      raw.add(('Validate · EHS', p.signatures['ehs']));
      if (p.type == PermitType.swap) {
        raw.add(('Host approval', p.signatures['host']));
      }
      if (needsEnr(p)) {
        final e = enrOf(p, all);
        raw.add((
          'ENR Notice',
          (e != null && e.approval != null && e.status == 'approved')
              ? SignatureRecord(
                  name: e.number ?? 'ENR',
                  role: 'ENR',
                  timestamp: e.approval!.timestamp,
                )
              : null,
        ));
      }
      raw.add(('Issued · PM', p.signatures['pm']));
      raw.add(('Closed', p.signatures['closed']));
    }

    var currentIndex = raw.indexWhere((e) => e.$2 == null);
    if (const {'closed', 'cancelled'}.contains(p.status)) {
      currentIndex = -1;
    }

    return [
      for (var i = 0; i < raw.length; i++)
        RouteStep(
          title: raw[i].$1,
          signature: raw[i].$2,
          isDone: raw[i].$2 != null,
          isCurrent: raw[i].$2 == null && i == currentIndex,
        ),
    ];
  }

  /// Auto-sets ENR requirement from Distance `d` (Contract Agreement Appendix 4).
  static String enrRequirementForDistance(String dist) {
    return switch (dist) {
      '0 – 2 m' => 'Slackness 8 km/h',
      '2 – 3 m' => 'Slackness 30 km/h',
      '> 3 m' => 'None',
      _ => 'None',
    };
  }
}
