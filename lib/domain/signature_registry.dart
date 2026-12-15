import '../data/models/permit_models.dart';

/// One signed act found in the register for a verification `#CODE`.
class SignatureMatch {
  const SignatureMatch({
    required this.permitLabel,
    required this.act,
    required this.name,
    required this.role,
    required this.timestamp,
  });

  final String permitLabel;
  final String act;
  final String name;
  final String role;
  final int timestamp;
}

/// Verifies a printed `#CODE` against the signatures actually recorded.
/// A code that is not in the register must be treated as forged.
abstract final class SignatureRegistry {
  static String normalize(String code) =>
      code.trim().replaceFirst('#', '').toUpperCase();

  static List<SignatureMatch> findByCode(List<Permit> permits, String code) {
    final wanted = normalize(code);
    if (wanted.length < 6) return const [];
    final out = <SignatureMatch>[];

    void add(Permit p, String act, String? v, String name, String role, int ts) {
      if (v != null && v.toUpperCase() == wanted) {
        out.add(SignatureMatch(
          permitLabel: p.displayLabel,
          act: act,
          name: name,
          role: role,
          timestamp: ts,
        ));
      }
    }

    void sig(Permit p, String act, SignatureRecord? s) {
      if (s != null) add(p, act, s.verificationCode, s.name, s.role, s.timestamp);
    }

    for (final p in permits) {
      p.signatures.forEach((k, s) => sig(p, 'Signature ($k)', s));
      for (final r in p.renewals) {
        sig(p, 'Weekly renewal · PIC', r.pic);
        sig(p, 'Weekly renewal · EHS', r.ehs);
        sig(p, 'Weekly renewal · PM', r.pm);
      }
      for (final b in p.bookins) {
        sig(p, 'Go-ahead', b.go);
        sig(p, 'PM book-out', b.pmOut);
      }
      for (final w in p.dailyWindows) {
        sig(p, 'Daily ENR request', w.requestedBy);
        sig(p, 'Daily ENR confirmation', w.confirmedBy);
        sig(p, 'Daily ENR handback · PIC', w.handbackPic);
        sig(p, 'Daily ENR handback · PM', w.handbackPm);
      }
      final e = p.endorse;
      if (e != null) add(p, 'ENR endorsement', e.verificationCode, e.name, 'ENR', e.timestamp);
      final a = p.approval;
      if (a != null) {
        add(p, 'ENR approval', a.verificationCode, a.name, 'ENR', a.timestamp);
        sig(p, 'ENR response received', a.receivedBy);
      }
      final c = p.closure;
      if (c != null) add(p, 'Closure', c.verificationCode, c.name, c.role, c.timestamp);
      final rj = p.rejection;
      if (rj != null) add(p, 'Return', rj.verificationCode, rj.name, rj.role, rj.timestamp);
      final su = p.suspension;
      if (su != null) add(p, 'Suspension', su.verificationCode, su.name, su.role, su.timestamp);
    }
    return out;
  }
}
