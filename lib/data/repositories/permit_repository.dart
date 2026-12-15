import '../../core/config/ptw_config.dart';
import '../models/permit_models.dart';

/// Storage abstraction so local SharedPreferences can later be swapped for
/// ALSTOM-approved backend storage (Dataverse / Azure API + Offline Queue).
abstract interface class PermitRepository {
  Future<List<Permit>> loadPermits();
  Future<void> savePermits(List<Permit> permits);

  Future<Map<String, String>> loadRoleNames();
  Future<void> saveRoleNames(Map<String, String> names);

  Future<Map<String, StoredSignatureProfile>> loadSignatures();
  Future<void> saveSignatures(Map<String, StoredSignatureProfile> signs);

  /// Restores sample data. Implementations must keep a backup of the
  /// current data first.
  Future<List<Permit>> resetToSample();

  /// Full JSON backup of permits and role names (no PIN hashes).
  Future<String> exportBackup();

  /// Validates [json] completely, backs up the current data, then replaces it.
  /// Throws [FormatException] on invalid input without touching stored data.
  Future<List<Permit>> importBackup(String json);
}

/// Stored permit data could not be read. The raw data was preserved under a
/// backup key and nothing was overwritten.
class PermitStoreCorrupt implements Exception {
  const PermitStoreCorrupt(this.backupKey, this.cause);
  final String backupKey;
  final Object cause;

  @override
  String toString() => 'PermitStoreCorrupt(backup: $backupKey, cause: $cause)';
}

/// The device refused to store the permits (browser storage full). Nothing
/// new was written; the previous saved copy is still intact.
class PermitStoreFull implements Exception {
  const PermitStoreFull(this.chars, this.cause);

  /// Size of the data that did not fit, in characters.
  final int chars;
  final Object? cause;

  @override
  String toString() => 'PermitStoreFull($chars chars, cause: $cause)';
}

/// Auth abstraction so the demo role-switcher can later be replaced by
/// Microsoft Entra ID (MSAL) login and project-scoped RBAC.
abstract interface class AuthService {
  PtwRole get activeRole;
  String get activeUserName;
  bool get isDemoMode;
}

class DemoRoleAuthService implements AuthService {
  const DemoRoleAuthService({
    required this.activeRole,
    required this.activeUserName,
  });

  @override
  final PtwRole activeRole;

  @override
  final String activeUserName;

  @override
  bool get isDemoMode => true;
}
