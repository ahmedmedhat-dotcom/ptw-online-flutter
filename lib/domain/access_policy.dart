import '../core/config/ptw_config.dart';
import '../data/models/permit_models.dart';
import 'ptw_engine.dart';

/// Thrown when an action is attempted by a role that may not perform it.
class PtwAccessDenied implements Exception {
  const PtwAccessDenied(this.action, this.role);
  final String action;
  final PtwRole role;

  @override
  String toString() => 'PtwAccessDenied: ${role.code} may not "$action"';
}

/// The role is right, but the permit's state does not allow the action. The
/// message is shown to the user.
class PtwActionBlocked implements Exception {
  const PtwActionBlocked(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Who may perform each workflow action. Mirrors `PtwEngine.todoForRole` and
/// the detail screen panels, and is enforced inside `PtwController` so hiding a
/// button is never the only protection.
///
/// NOTE: while roles are chosen on the device, this is defence-in-depth only.
/// The same rules must be enforced server-side (security rules / functions)
/// once a backend exists.
abstract final class PtwAccessPolicy {
  static bool canSubmit(PtwRole role) => role == PtwRole.pic;

  static bool canApprove(PtwRole role, Permit p) =>
      (p.status == 'pic' && role == PtwRole.pic) ||
      (p.status == 'ehs' && role == PtwRole.ehs) ||
      (p.status == 'host' && role == PtwRole.host);

  static bool canReject(PtwRole role, Permit p) =>
      canApprove(role, p) || (p.status == 'pm' && role == PtwEngine.pmOf(p));

  static bool isPm(PtwRole role, Permit p) => role == PtwEngine.pmOf(p);

  static bool canIssue(PtwRole role, Permit p, List<Permit> all) {
    if (p.status != 'pm' || !isPm(role, p)) return false;
    if (PtwEngine.needsEnr(p)) {
      final enr = PtwEngine.enrOf(p, all);
      if (enr == null || enr.status != 'approved') return false;
    }
    return true;
  }

  static bool canPicOrPm(PtwRole role, Permit p) =>
      role == PtwRole.pic || isPm(role, p);

  static bool canSuspend(PtwRole role, Permit p) =>
      role == PtwRole.ehs || role == PtwRole.host || isPm(role, p);

  static bool canCancelOpen(PtwRole role, Permit p) =>
      role == PtwRole.pic ||
      role == PtwRole.ehs ||
      role == PtwRole.host ||
      isPm(role, p);

  static bool canConfirmClose(PtwRole role, Permit p) {
    final closer = p.type == PermitType.swap ? PtwRole.host : PtwEngine.pmOf(p);
    return role == closer;
  }

  /// Weekly renewal order: PIC -> EHS -> PM.
  static bool canSignRenewal(PtwRole role, Permit p) {
    final pending = p.renewals.where((r) => r.pm == null).firstOrNull;
    if (pending == null || pending.pic == null) return role == PtwRole.pic;
    if (pending.ehs == null) return role == PtwRole.ehs;
    return isPm(role, p);
  }
}
