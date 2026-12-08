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

  Future<List<Permit>> resetToSample();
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
