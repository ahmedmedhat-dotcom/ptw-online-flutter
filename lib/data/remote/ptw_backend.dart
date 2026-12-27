import '../../core/config/ptw_config.dart';
import '../models/permit_models.dart';

/// A permit as stored on the server, with its optimistic-lock version.
class RemotePermit {
  const RemotePermit(this.permit, this.version, {this.updatedAt});
  final Permit permit;
  final int version;

  /// Server time of the last change (cursor for refreshes).
  final DateTime? updatedAt;
}

/// The signed-in account: name and company come from the admin-managed
/// profile; roles per project from memberships. Never chosen on the device.
class BackendAccount {
  const BackendAccount({
    required this.userId,
    required this.email,
    required this.fullName,
    required this.company,
    required this.isAdmin,
    required this.roles,
  });

  final String userId;
  final String email;
  final String fullName;
  final String company;
  final bool isAdmin;
  final Map<ProjectCode, Set<PtwRole>> roles;

  Set<PtwRole> rolesFor(ProjectCode p) => roles[p] ?? const {};
  List<ProjectCode> get projects =>
      ProjectCode.values.where((p) => rolesFor(p).isNotEmpty).toList();
}

/// Current external link for an ENR stage (PM only).
class EnrLinkGrant {
  const EnrLinkGrant({
    required this.token,
    required this.expiresAt,
    this.updated,
  });
  final String token;
  final int expiresAt;

  /// Present when the link was re-issued (the permit changed on the server).
  final RemotePermit? updated;
}

/// What an external engineer sees through an ENR link.
class ExternalEnrView {
  const ExternalEnrView({
    required this.state,
    required this.stage,
    required this.permit,
    this.tap,
    this.code,
  });

  /// `valid` (can act) or `completed` (read-only).
  final String state;
  final int stage;
  final Permit permit;

  /// The linked TAP, limited to the location the engineer signs for.
  final Permit? tap;

  /// Server #CODE of the signature just recorded.
  final String? code;
}

/// The server refused a request. [status] follows HTTP (401 sign in again,
/// 403 not allowed, 409 changed by someone else, 410 link expired/replaced,
/// 429 too many attempts).
class BackendRejected implements Exception {
  const BackendRejected(this.status, this.message);
  final int status;
  final String message;

  bool get isConflict => status == 409;

  @override
  String toString() => message;
}

/// Server API used by the app in remote mode.
abstract interface class PtwBackend {
  bool get isSignedIn;
  String? get userEmail;

  /// Emits whenever the session starts or ends.
  Stream<bool> get sessionChanges;

  Future<void> signIn({required String email, required String password});
  Future<void> signOut();
  Future<void> changePassword(String newPassword);

  /// Null when not signed in or the profile is missing/inactive.
  Future<BackendAccount?> loadAccount();

  /// All permits the account may read (RLS limits this to its projects).
  Future<List<RemotePermit>> fetchPermits();

  /// Permits changed at or after [since] (server time).
  Future<List<RemotePermit>> fetchPermitsChangedSince(DateTime since);

  /// Photos / signature drawings of [project] by SHA-256 (permits hold
  /// `ptwimg:<hash>`). Hashes the account may not read are left out.
  Future<Map<String, String>> fetchImages(String project, Set<String> hashes);

  Future<List<RemotePermit>> commit({
    required ProjectCode project,
    required PtwRole role,
    required List<(Permit, int?)> items,
  });

  Future<EnrLinkGrant> enrLink({
    required ProjectCode project,
    required PtwRole role,
    required String permitId,
    required int stage,
    bool reissue = false,
  });

  /// Public (no account): opens an ENR link.
  Future<ExternalEnrView> openExternalEnr({
    required String number,
    required int stage,
    required String token,
  });

  /// Public: signatures carrying a server `#CODE` (8 hex characters).
  Future<List<Map<String, dynamic>>> verifyCode(String code);

  /// Public (no account): records the external engineer's response.
  Future<ExternalEnrView> submitExternalEnr(Map<String, dynamic> body);
}
