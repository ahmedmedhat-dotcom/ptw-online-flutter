import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/ptw_engine.dart';
import '../core/i18n/tr.dart';
import '../core/config/ptw_config.dart';
import '../core/logging/error_log.dart';
import '../core/security/pin_hasher.dart';
import '../core/security/signing_key.dart';
import '../core/utils/hash_utils.dart';
import '../domain/access_policy.dart';
import '../domain/enr_link_policy.dart';
import '../domain/signature_registry.dart';
import '../core/utils/kp_parser.dart';
import '../../data/models/permit_models.dart';
import '../../data/repositories/local_permit_repository.dart';
import '../../data/repositories/permit_repository.dart';
import '../../data/repositories/remote_permit_repository.dart';
import '../core/config/backend_config.dart';
import '../data/remote/offline_outbox.dart';
import '../data/remote/ptw_backend.dart';
import '../data/remote/supabase_ptw_backend.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

enum PtwTab { tasks, permits, newRequest, register }

class HandSignResult {
  const HandSignResult({
    required this.imageBase64,
    required this.isHandDrawn,
    required this.pin,
    this.saveProfile = false,
  });

  final String imageBase64;
  final bool isHandDrawn;
  final String pin;
  final bool saveProfile;
}

class PtwState {
  const PtwState({
    this.loading = true,
    this.project = ProjectCode.cl1,
    this.role = PtwRole.pic,
    this.activeTab = PtwTab.tasks,
    this.selectedPermitId,
    this.editingPermitId,
    this.draftTemplateType,
    this.draftTemplateFields,
    this.draftTemplateKey,
    this.newType = PermitType.tap,
    this.searchQuery = '',
    this.typeFilter,
    this.isDarkMode = false,
    this.isArabic = false,
    this.permits = const [],
    this.roleNames = const {},
    this.signatures = const {},
    this.storageError,
    this.account,
    this.remote = false,
    this.outbox = const [],
    this.storageNearlyFull = false,
  });

  final bool loading;
  final ProjectCode project;
  final PtwRole role;
  final PtwTab activeTab;
  final String? selectedPermitId;
  final String? editingPermitId;
  final PermitType? draftTemplateType;
  final Map<String, dynamic>? draftTemplateFields;
  final String? draftTemplateKey;
  final PermitType newType;
  final String searchQuery;
  final PermitType? typeFilter;
  final bool isDarkMode;

  /// Language of the screens; data and forms stay in English.
  final bool isArabic;
  final List<Permit> permits;
  final Map<String, String> roleNames;
  final Map<String, StoredSignatureProfile> signatures;

  /// Set when stored permits could not be read (raw data was preserved).
  final String? storageError;

  /// Signed-in server account (remote mode only).
  final BackendAccount? account;

  /// True when permits live on the server (see [BackendConfig]).
  final bool remote;

  /// Book-in/out changes saved on this device, waiting for a connection
  /// (or refused by the server, with the reason).
  final List<OutboxEntry> outbox;

  /// Local mode: device storage is close to the browser limit.
  final bool storageNearlyFull;

  int get pendingSyncCount => outbox.where((e) => e.refusal == null).length;
  List<OutboxEntry> get refusedSync =>
      outbox.where((e) => e.refusal != null).toList();

  /// Remote mode without a usable account: show the sign-in screen.
  bool get needsSignIn => remote && account == null;

  String get currentUserName =>
      (remote ? (account?.fullName ?? '') : (roleNames[role.code] ?? ''))
          .trim();

  /// Roles this user may act as in the current project. Local demo mode
  /// allows every role (picked on the device).
  List<PtwRole> get availableRoles => remote
      ? PtwRole.active
          .where((r) => account?.rolesFor(project).contains(r) ?? false)
          .toList()
      : PtwRole.active;

  List<ProjectCode> get availableProjects =>
      remote ? (account?.projects ?? const []) : ProjectCode.values;

  List<Permit> get projectPermits =>
      permits.where((p) => p.project == project).toList();

  Permit? get selectedPermit {
    if (selectedPermitId == null) return null;
    for (final p in permits) {
      if (p.id == selectedPermitId) return p;
    }
    return null;
  }

  Permit? get editingPermit {
    if (editingPermitId == null) return null;
    for (final p in permits) {
      if (p.id == editingPermitId) return p;
    }
    return null;
  }

  PtwState copyWith({
    bool? loading,
    ProjectCode? project,
    PtwRole? role,
    PtwTab? activeTab,
    String? selectedPermitId,
    bool clearSelected = false,
    String? editingPermitId,
    bool clearEditing = false,
    PermitType? draftTemplateType,
    Map<String, dynamic>? draftTemplateFields,
    String? draftTemplateKey,
    bool clearDraftTemplate = false,
    PermitType? newType,
    String? searchQuery,
    PermitType? typeFilter,
    bool clearTypeFilter = false,
    bool? isDarkMode,
    bool? isArabic,
    List<Permit>? permits,
    Map<String, String>? roleNames,
    Map<String, StoredSignatureProfile>? signatures,
    String? storageError,
    bool clearStorageError = false,
    BackendAccount? account,
    bool clearAccount = false,
    bool? remote,
    List<OutboxEntry>? outbox,
    bool? storageNearlyFull,
  }) {
    return PtwState(
      loading: loading ?? this.loading,
      project: project ?? this.project,
      role: role ?? this.role,
      activeTab: activeTab ?? this.activeTab,
      selectedPermitId:
          clearSelected ? null : (selectedPermitId ?? this.selectedPermitId),
      editingPermitId:
          clearEditing ? null : (editingPermitId ?? this.editingPermitId),
      draftTemplateType: clearDraftTemplate
          ? null
          : (draftTemplateType ?? this.draftTemplateType),
      draftTemplateFields: clearDraftTemplate
          ? null
          : (draftTemplateFields ?? this.draftTemplateFields),
      draftTemplateKey: clearDraftTemplate
          ? null
          : (draftTemplateKey ?? this.draftTemplateKey),
      newType: newType ?? this.newType,
      searchQuery: searchQuery ?? this.searchQuery,
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      isDarkMode: isDarkMode ?? this.isDarkMode,
      isArabic: isArabic ?? this.isArabic,
      permits: permits ?? this.permits,
      roleNames: roleNames ?? this.roleNames,
      signatures: signatures ?? this.signatures,
      storageError:
          clearStorageError ? null : (storageError ?? this.storageError),
      account: clearAccount ? null : (account ?? this.account),
      remote: remote ?? this.remote,
      outbox: outbox ?? this.outbox,
      storageNearlyFull: storageNearlyFull ?? this.storageNearlyFull,
    );
  }
}

final permitRepositoryProvider = Provider<PermitRepository>((ref) {
  if (BackendConfig.isRemote) {
    return RemotePermitRepository(SupabasePtwBackend(Supabase.instance.client));
  }
  return LocalPermitRepository();
});

final ptwControllerProvider =
    StateNotifierProvider<PtwController, PtwState>((ref) {
  return PtwController(ref.read(permitRepositoryProvider))..init();
});

class PtwController extends StateNotifier<PtwState> {
  PtwController(this._repo) : super(const PtwState());

  final PermitRepository _repo;

  RemotePermitRepository? get _remote =>
      _repo is RemotePermitRepository ? _repo : null;

  final OfflineOutbox _outbox = OfflineOutbox();
  Timer? _syncTimer;
  bool _syncing = false;

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  /// Device key for keyed `#CODE`s (see `SigningKeyStore`).
  String _signingKey = '';

  String _verificationCode({
    required Map<String, dynamic> formFields,
    required String signerName,
    required String signerRole,
    required int timestampMs,
  }) =>
      _signingKey.isEmpty
          ? PtwHashUtils.verificationCode(
              formFields: formFields,
              signerName: signerName,
              signerRole: signerRole,
              timestampMs: timestampMs,
            )
          : PtwHashUtils.keyedVerificationCode(
              key: _signingKey,
              formFields: formFields,
              signerName: signerName,
              signerRole: signerRole,
              timestampMs: timestampMs,
            );

  Future<void> init() async {
    await _loadLanguage();
    _signingKey = await SigningKeyStore.loadOrCreate();
    if (_remote != null) {
      await _initRemote();
      return;
    }
    List<Permit> permits;
    String? storageError;
    try {
      permits = await _repo.loadPermits();
    } on PermitStoreCorrupt catch (e) {
      permits = const [];
      storageError =
          'Saved permits could not be read. Nothing was deleted: the original '
          'data was preserved on this device (${e.backupKey}). Import a JSON '
          'backup or contact support before creating new permits.';
    }
    final names = await _repo.loadRoleNames();
    final signs = await _repo.loadSignatures();
    state = state.copyWith(
      loading: false,
      permits: permits,
      roleNames: names,
      signatures: signs,
      storageError: storageError,
      storageNearlyFull: _localStorageNearlyFull(),
    );
    _syncErrorActor();
  }

  Future<void> _initRemote() async {
    final remote = _remote!;
    final signs = await _repo.loadSignatures();
    BackendAccount? account;
    var permits = const <Permit>[];
    String? error;
    try {
      account = await remote.backend.loadAccount();
      if (account != null) permits = await remote.loadPermits();
      if (account != null && account.projects.isEmpty) {
        account = null;
        await remote.backend.signOut();
        error =
            'Your account has no project roles yet. Ask the PTW admin to add them, then sign in again.';
      } else if (remote.backend.isSignedIn && account == null) {
        await remote.backend.signOut();
        error =
            'Your account is not active yet. Ask the PTW admin to add your profile and roles.';
      }
    } catch (e, st) {
      ErrorLog.record('remote.init', e, st);
      error =
          'Could not reach the PTW server. Check the connection and try again.';
    }
    final project = account?.projects.firstOrNull ?? state.project;
    final roles = account?.rolesFor(project) ?? const <PtwRole>{};
    state = state.copyWith(
      loading: false,
      remote: true,
      account: account,
      clearAccount: account == null,
      project: project,
      role: roles.isEmpty
          ? state.role
          : PtwRole.firstOf(roles),
      permits: permits,
      signatures: signs,
      storageError: error,
      clearStorageError: error == null,
    );
    _syncErrorActor();
    if (account != null) {
      final queued = await _outbox.load();
      state = state.copyWith(outbox: queued);
      _overlayQueued();
      _syncTimer?.cancel();
      _syncTimer = Timer.periodic(const Duration(seconds: 45), (_) => _tick());
      unawaited(syncOutbox());
    }
  }

  /// Shows queued (not yet sent) book-in/out changes on top of server data.
  void _overlayQueued() {
    final uid = state.account?.userId;
    final mine = [
      for (final e in state.outbox)
        if (e.refusal == null && e.userId == uid) e.permit,
    ];
    if (mine.isNotEmpty) _mergeLocal(mine);
  }

  /// Sends queued book-in/out changes. Stops at the first connection failure;
  /// a change the server refuses is kept with the reason and the permit is
  /// reloaded, so the screen shows what the server really has.
  Future<void> syncOutbox() async {
    final remote = _remote;
    final uid = state.account?.userId;
    if (remote == null || uid == null || _syncing) return;
    if (!state.outbox.any((e) => e.refusal == null && e.userId == uid)) return;
    _syncing = true;
    var refusedAny = false;
    try {
      final tried = <String>{};
      while (true) {
        // Read again each time: the user may add changes while one is sent.
        final e = (await _outbox.load())
            .where((e) =>
                e.refusal == null &&
                e.userId == uid &&
                !tried.contains(_entryKey(e)))
            .firstOrNull;
        if (e == null) break;
        tried.add(_entryKey(e));
        try {
          final saved = await remote.commit(
            [e.permit],
            project: e.permit.project,
            role: e.role,
            baseVersions: {e.permit.id: e.baseVersion},
          );
          await _settleQueued(e, savedVersion: remote.versionOf(e.permit.id));
          _mergeLocal(saved);
          _overlayQueued();
        } on BackendRejected catch (err) {
          if (err.status == 0) break; // still offline
          ErrorLog.record('outbox.sync', err);
          await _settleQueued(e,
              refusal: err.message.isEmpty ? 'refused' : err.message);
          refusedAny = true;
        }
      }
      if (refusedAny) await refreshFromServer();
    } finally {
      _syncing = false;
    }
  }

  static String _entryKey(OutboxEntry e) => jsonEncode(e.toJson());

  Future<void> _outboxTail = Future<void>.value();

  /// Changes the stored queue, one change at a time and always from its
  /// latest content, so an entry added meanwhile is never overwritten.
  Future<void> _updateOutbox(
      void Function(List<OutboxEntry> entries) change) {
    final run = _outboxTail.then((_) async {
      final entries = List<OutboxEntry>.from(await _outbox.load());
      change(entries);
      await _outbox.save(entries);
      state = state.copyWith(outbox: entries);
    });
    _outboxTail = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  /// Records the server's answer to [sent]. When the user changed the same
  /// permit again meanwhile, that newer snapshot builds on [sent]: it follows
  /// the new server version, or is refused with it.
  Future<void> _settleQueued(OutboxEntry sent,
          {int? savedVersion, String? refusal}) =>
      _updateOutbox((entries) {
        final i = entries.indexWhere((e) =>
            e.refusal == null &&
            e.userId == sent.userId &&
            e.permit.id == sent.permit.id);
        if (i < 0) return;
        if (refusal != null) {
          entries[i] = entries[i].refused(refusal);
        } else if (_entryKey(entries[i]) == _entryKey(sent)) {
          entries.removeAt(i);
        } else {
          entries[i] = OutboxEntry(
            permit: entries[i].permit,
            baseVersion: savedVersion,
            role: entries[i].role,
            userId: entries[i].userId,
            savedAt: entries[i].savedAt,
          );
        }
      });

  /// Removes refused offline changes after the user has seen them.
  Future<void> dismissRefusedSync() async {
    await _updateOutbox(
        (entries) => entries.removeWhere((e) => e.refusal != null));
  }

  Future<void> _enqueue(Permit permit, BackendRejected cause) async {
    final uid = state.account?.userId;
    if (uid == null) throw cause;
    final role = state.role;
    final version = _remote!.versionOf(permit.id);
    final now = DateTime.now().millisecondsSinceEpoch;
    await _updateOutbox((entries) {
      final idx = entries.indexWhere((e) =>
          e.permit.id == permit.id && e.refusal == null && e.userId == uid);
      // One snapshot per permit, all by the same role (the server checks every
      // new signature against the sender).
      if (idx >= 0 && entries[idx].role != role) throw cause;
      final entry = OutboxEntry(
        permit: permit,
        baseVersion: idx >= 0 ? entries[idx].baseVersion : version,
        role: role,
        userId: uid,
        savedAt: now,
      );
      if (idx >= 0) {
        entries[idx] = entry;
      } else {
        entries.add(entry);
      }
    });
    _mergeLocal([permit]);
  }

  /// Remote mode: email + password sign-in, then load account and permits.
  Future<void> signIn({required String email, required String password}) async {
    final remote = _remote;
    if (remote == null) return;
    await remote.backend.signIn(email: email, password: password);
    state = state.copyWith(loading: true);
    await _initRemote();
  }

  Future<void> signOut() async {
    final remote = _remote;
    if (remote == null) return;
    await remote.backend.signOut();
    _syncTimer?.cancel();
    state = state.copyWith(
      clearAccount: true,
      permits: const [],
      clearSelected: true,
      clearEditing: true,
    );
    _syncErrorActor();
  }

  Future<void> changePassword(String newPassword) async {
    await _remote?.backend.changePassword(newPassword);
  }

  /// Checks a printed `#CODE`. Server mode asks the server (8-character
  /// server codes, also for permits this user cannot read); local mode and
  /// older 6-character codes are checked against the permits on this device.
  Future<List<SignatureMatch>> verifyCode(String input) async {
    final code = SignatureRegistry.normalize(input);
    final remote = _remote;
    if (remote != null && RegExp(r'^[0-9A-F]{8}$').hasMatch(code)) {
      final rows = await remote.backend.verifyCode(code);
      return [
        for (final r in rows)
          SignatureMatch(
            permitLabel: '${r['number'] ?? r['type'] ?? ''}',
            act: '${r['act'] ?? ''}',
            name: '${r['signer_name'] ?? ''}',
            role: '${r['signer_role'] ?? ''}',
            timestamp: DateTime.tryParse('${r['signed_at']}')
                    ?.millisecondsSinceEpoch ??
                0,
          ),
      ];
    }
    return SignatureRegistry.findByCode(state.permits, code);
  }

  bool _pulling = false;

  /// Every 45 s: send queued offline changes, then show what others changed.
  Future<void> _tick() async {
    await syncOutbox();
    await pullChanges();
  }

  /// Fetches only the permits changed on the server since the last look
  /// (photos already on this device are not downloaded again). Skipped while
  /// a save is in flight; a failure (offline) is retried on the next tick.
  Future<void> pullChanges() async {
    final remote = _remote;
    if (remote == null || state.account == null || _syncing || _pulling) {
      return;
    }
    _pulling = true;
    try {
      final before = state.permits;
      final changes = await remote.fetchChanges();
      if (changes == null) {
        await refreshFromServer();
        return;
      }
      // A local save changed the list meanwhile: its result is newer; the
      // next tick fetches again from the same cursor.
      if (!identical(state.permits, before)) return;
      remote.acceptChanges(changes.fresh, changes.cursor);
      if (changes.fresh.isNotEmpty) {
        _mergeLocal([for (final r in changes.fresh) r.permit]);
        _overlayQueued();
      }
    } on BackendRejected catch (e) {
      if (e.status != 0) ErrorLog.record('remote.refresh', e);
    } catch (e, st) {
      ErrorLog.record('remote.refresh', e, st);
    } finally {
      _pulling = false;
    }
  }

  /// Reloads permits from the server (remote mode).
  Future<void> refreshFromServer() async {
    final remote = _remote;
    if (remote == null || state.account == null) return;
    final permits = await remote.loadPermits();
    state = state.copyWith(permits: permits);
    _overlayQueued();
  }

  void _syncErrorActor() {
    ErrorLog.actor = '${state.role.code} · ${state.currentUserName}';
  }

  Future<String> exportBackup() => _repo.exportBackup();

  /// Replaces all permits with a validated backup (current data is kept as a
  /// device backup first). Throws [FormatException] on invalid input.
  Future<int> importBackup(String json) async {
    final permits = await _repo.importBackup(json);
    final names = await _repo.loadRoleNames();
    state = state.copyWith(
      permits: permits,
      roleNames: names,
      clearSelected: true,
      clearEditing: true,
      clearStorageError: true,
    );
    return permits.length;
  }

  void setProject(ProjectCode project) {
    var role = state.role;
    if (state.remote) {
      final allowed = state.account?.rolesFor(project) ?? const <PtwRole>{};
      if (allowed.isEmpty) return;
      if (!allowed.contains(role)) {
        role = PtwRole.firstOf(allowed);
      }
    }
    state = state.copyWith(
      project: project,
      role: role,
      clearSelected: true,
      clearEditing: true,
      clearDraftTemplate: true,
    );
  }

  void setRole(PtwRole role) {
    if (!state.availableRoles.contains(role)) return;
    state = state.copyWith(role: role);
    _syncErrorActor();
  }

  Future<void> setCurrentUserName(String name) async {
    if (state.remote) return; // name comes from the server profile
    final updated = Map<String, String>.from(state.roleNames);
    updated[state.role.code] = name;
    state = state.copyWith(roleNames: updated);
    _syncErrorActor();
    await _repo.saveRoleNames(updated);
  }

  void setTab(PtwTab tab) {
    state = state.copyWith(
      activeTab: tab,
      clearSelected: true,
      clearEditing: tab != PtwTab.newRequest,
      clearDraftTemplate: tab != PtwTab.newRequest,
    );
  }

  void selectPermit(String? permitId, {bool switchToPermitsIfNeeded = false}) {
    var nextTab = state.activeTab;
    if (switchToPermitsIfNeeded &&
        nextTab != PtwTab.tasks &&
        nextTab != PtwTab.permits) {
      nextTab = PtwTab.permits;
    }
    state = state.copyWith(
      selectedPermitId: permitId,
      clearSelected: permitId == null,
      activeTab: nextTab,
    );
  }

  void setNewType(PermitType type) {
    if (type == PermitType.enr) return;
    state = state.copyWith(
      newType: type,
      clearDraftTemplate: true,
    );
  }

  void setSearchQuery(String q) {
    state = state.copyWith(searchQuery: q);
  }

  void setTypeFilter(PermitType? type) {
    state = state.copyWith(
      typeFilter: type,
      clearTypeFilter: type == null,
    );
  }

  void toggleDarkMode() {
    state = state.copyWith(isDarkMode: !state.isDarkMode);
  }

  static const _langKey = 'ptw.lang';

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    AppLang.isArabic = prefs.getString(_langKey) == 'ar';
    state = state.copyWith(isArabic: AppLang.isArabic);
  }

  Future<void> setArabic(bool on) async {
    AppLang.isArabic = on;
    state = state.copyWith(isArabic: on);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, on ? 'ar' : 'en');
  }

  void startEditReturnedPermit(Permit permit) {
    state = state.copyWith(
      editingPermitId: permit.id,
      clearDraftTemplate: true,
      newType: permit.type,
      activeTab: PtwTab.newRequest,
    );
  }

  /// Copies scope/location/MS/RA/ENR fields from [source] starting after its end date (clamped to 30 days).
  void startContinueAsNewPermit(Permit source) {
    final nowDate = DateTime.now();
    final todayUtc = DateTime.utc(nowDate.year, nowDate.month, nowDate.day);
    final oldFrom = PtwEngine.parseIsoUtc(source.strField('dateFrom'));
    final oldTo = PtwEngine.parseIsoUtc(source.strField('dateTo'));
    var span = (oldFrom != null && oldTo != null)
        ? oldTo.difference(oldFrom).inDays
        : 7;
    if (span < 0) span = 7;
    if (span > PtwEngine.maxPermitDays) span = PtwEngine.maxPermitDays;

    var nextFrom =
        oldTo != null ? oldTo.add(const Duration(days: 1)) : todayUtc;
    if (nextFrom.isBefore(todayUtc)) {
      nextFrom = todayUtc;
    }
    final nextTo = nextFrom.add(Duration(days: span));

    final copied = Map<String, dynamic>.from(source.fields)
      ..['kind'] = 'New permit'
      ..remove('prevNo')
      ..remove('ehsPhotos') // a new period needs its own EHS permits
      ..['reqDate'] = PtwFormatters.isoDate(nowDate)
      ..['dateFrom'] = PtwFormatters.isoDate(nextFrom)
      ..['dateTo'] = PtwFormatters.isoDate(nextTo)
      ..['continuedFrom'] = source.number ?? source.displayLabel;

    state = state.copyWith(
      clearEditing: true,
      draftTemplateType: source.type,
      draftTemplateFields: copied,
      draftTemplateKey: '${source.id}_${DateTime.now().millisecondsSinceEpoch}',
      newType: source.type,
      activeTab: PtwTab.newRequest,
    );
  }

  Future<void> resetDemoData() async {
    final seed = await _repo.resetToSample();
    state = state.copyWith(
      permits: seed,
      clearSelected: true,
      clearEditing: true,
      clearStorageError: true,
    );
  }

  Future<void> saveSignatureProfile({
    required String name,
    required String imageBase64,
    required String pin,
    bool overwritePinIfExists = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final current = Map<String, StoredSignatureProfile>.from(state.signatures);
    final existing = current[trimmed];
    final pinHash = (existing != null && !overwritePinIfExists)
        ? existing.pinHash
        : PinHasher.hash(pin);
    current[trimmed] = StoredSignatureProfile(
      imageBase64: imageBase64,
      pinHash: pinHash,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    state = state.copyWith(signatures: current);
    await _repo.saveSignatures(current);
  }

  SignatureRecord _buildStampedSig({
    required Map<String, dynamic> formFields,
    required HandSignResult sign,
    required int timestamp,
  }) {
    final name = state.currentUserName;
    final role = state.role.code;
    final v = _verificationCode(
      formFields: formFields,
      signerName: name,
      signerRole: role,
      timestampMs: timestamp,
    );
    return SignatureRecord(
      name: name,
      role: role,
      timestamp: timestamp,
      imageBase64: sign.imageBase64,
      isHandDrawn: sign.isHandDrawn,
      verificationCode: v,
    );
  }

  void _ensure(bool allowed, String action) {
    if (!allowed) {
      final err = PtwAccessDenied(action, state.role);
      ErrorLog.record('access', err);
      throw err;
    }
  }

  /// Refuses an action the permit's state does not allow.
  void _block(String? reason) {
    if (reason == null) return;
    final err = PtwActionBlocked(reason);
    ErrorLog.record('blocked', err);
    throw err;
  }

  void _checkForm(PermitType type, Map<String, dynamic> fields) {
    _block(PtwEngine.validatePermitDateRange(
        fields['dateFrom']?.toString(), fields['dateTo']?.toString()));
    _block(PtwEngine.validateKps(type, fields));
    _block(PtwEngine.validateDailyTime(fields));
    _block(PtwEngine.validateEhsPermits(type, fields));
  }

  /// External-portal actions carry no role: the link token is the credential.
  void _ensureLink(Permit enr, int stage, String token, String action) {
    final current = state.permits.where((p) => p.id == enr.id).firstOrNull;
    final result = EnrLinkPolicy.check(
      enr: current,
      stage: stage,
      token: token,
      now: DateTime.now(),
    );
    if (result != EnrLinkCheck.valid) {
      final err = StateError('ENR link rejected for "$action": ${result.name}');
      ErrorLog.record('enr-link', err);
      throw err;
    }
  }

  LogEntry _logEntry(int timestamp, String what) => LogEntry(
        timestamp: timestamp,
        role: state.role.code,
        name: state.currentUserName,
        what: what,
      );

  Future<void> _upsertPermits(
    List<Permit> changed, {
    bool queueWhenOffline = false,
  }) async {
    final remote = _remote;
    if (remote != null) {
      // Queued changes go first, so later changes build on what the server has.
      if (state.pendingSyncCount > 0) await syncOutbox();
      final queuedHere = changed.length == 1 &&
          state.outbox.any(
              (e) => e.refusal == null && e.permit.id == changed.single.id);
      if (queuedHere) {
        // Still offline for this permit: only book-in/out may join the queue.
        if (!queueWhenOffline) {
          throw const BackendRejected(0, 'No connection to the PTW server.');
        }
        await _enqueue(changed.single, const BackendRejected(0, 'offline'));
        return;
      }
      try {
        final saved = await remote.commit(
          changed,
          project: changed.first.project,
          role: state.role,
        );
        _mergeLocal(saved);
      } on BackendRejected catch (e) {
        if (e.status == 0 && queueWhenOffline && changed.length == 1) {
          await _enqueue(changed.single, e);
          return;
        }
        ErrorLog.record('remote.commit', e);
        if (e.isConflict) await refreshFromServer();
        rethrow;
      }
      return;
    }
    final list = List<Permit>.from(state.permits);
    for (final p in changed) {
      final idx = list.indexWhere((x) => x.id == p.id);
      if (idx < 0) {
        list.add(p);
      } else {
        list[idx] = p;
      }
    }
    final before = state.permits;
    state = state.copyWith(permits: list);
    try {
      await _repo.savePermits(list);
    } catch (_) {
      // Never show a change that is not stored: it would vanish on reload.
      state = state.copyWith(permits: before);
      rethrow;
    }
    state = state.copyWith(storageNearlyFull: _localStorageNearlyFull());
  }

  bool _localStorageNearlyFull() {
    final repo = _repo;
    return repo is LocalPermitRepository &&
        repo.storedChars >= LocalPermitRepository.warnChars;
  }

  /// Replaces/adds permits in memory only (server copies, injected tokens).
  void _mergeLocal(List<Permit> permits) {
    final list = List<Permit>.from(state.permits);
    for (final p in permits) {
      final idx = list.indexWhere((x) => x.id == p.id);
      if (idx < 0) {
        list.add(p);
      } else {
        list[idx] = _keepLinkTokens(list[idx], p);
      }
    }
    state = state.copyWith(permits: list);
  }

  /// Server copies carry no link tokens; keep the ones this device fetched.
  Permit _keepLinkTokens(Permit old, Permit fresh) {
    final extra = <String, dynamic>{};
    for (final s in const [1, 2]) {
      final k = 'stage${s}Token';
      final t = old.strField(k);
      if (t.isNotEmpty && fresh.strField(k).isEmpty) extra[k] = t;
    }
    if (extra.isEmpty) return fresh;
    return fresh.copyWith(fields: {...fresh.fields, ...extra});
  }

  Permit _withLinkToken(Permit enr, int stage, String token, int expiresAt) =>
      enr.copyWith(fields: {
        ...enr.fields,
        'stage${stage}Token': token,
        'stage${stage}ExpiresAt': expiresAt,
        if (stage == 1) 'portalToken': token,
      });

  /// Remote mode: fetches the current link token for the ENR's open stage so
  /// the PM can share it. No-op in local mode (tokens live on the permit).
  Future<void> loadEnrLink(Permit enr, {bool reissue = false}) async {
    final remote = _remote;
    if (remote == null) return;
    final stage = switch (enr.status) {
      'enr-sent' => 1,
      'enr-endorsed' => 2,
      _ => 0,
    };
    _ensure(
        PtwAccessPolicy.isPm(state.role, enr) && stage != 0, 'share ENR link');
    final grant = await remote.enrLink(enr,
        role: state.role, stage: stage, reissue: reissue);
    final base = grant.updated?.permit ??
        state.permits.firstWhere((p) => p.id == enr.id, orElse: () => enr);
    _mergeLocal([_withLinkToken(base, stage, grant.token, grant.expiresAt)]);
  }

  /// Remote mode, external engineer (no account): opens an ENR link and keeps
  /// the notice in memory for the portal screen. Returns the link state.
  Future<String> openExternalEnr({
    required String number,
    required int stage,
    required String token,
  }) async {
    final remote = _remote;
    if (remote == null) return 'local';
    final view = await remote.backend
        .openExternalEnr(number: number, stage: stage, token: token);
    _mergeExternal(view, token);
    return view.state;
  }

  /// The link's TAP carries only its location: it never replaces the full
  /// permit on the device of a signed-in user who opens the link.
  void _mergeExternal(ExternalEnrView view, String token) {
    final tap = view.tap;
    _mergeLocal([
      _externalCopy(view, token),
      if (tap != null && !state.permits.any((p) => p.id == tap.id)) tap,
    ]);
  }

  Permit _externalCopy(ExternalEnrView view, String token) {
    final now = DateTime.now().millisecondsSinceEpoch;
    // The server already checked the link; these local fields only let the
    // portal screen show it as open (valid) or read-only (completed).
    return view.permit.copyWith(fields: {
      ...view.permit.fields,
      'stage${view.stage}Token': token,
      'stage${view.stage}ExpiresAt': now + EnrLinkPolicy.linkTtl.inMilliseconds,
      if (view.state != 'valid') 'stage${view.stage}UsedAt': now,
    });
  }

  Future<Permit> submitNew({
    required PermitType type,
    required Map<String, dynamic> fields,
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.canSubmit(state.role), 'submit');
    _checkForm(type, fields);
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: fields, sign: sign, timestamp: now);
    final p = Permit(
      id: PtwFormatters.generateUid(),
      project: state.project,
      type: type,
      ref: PtwFormatters.generateRequestRef(),
      status: 'ehs',
      updated: now,
      fields: fields,
      // One act of the PIC is both the request and the PIC's approval.
      signatures: {'req': sig, 'pic': sig},
      log: [_logEntry(now, 'Request submitted')],
    );
    await _upsertPermits([p]);
    state = state.copyWith(
      selectedPermitId: p.id,
      activeTab: PtwTab.permits,
      clearEditing: true,
      clearDraftTemplate: true,
    );
    return p;
  }

  Future<void> resubmitEdited({
    required Permit existing,
    required Map<String, dynamic> updatedFields,
    required HandSignResult sign,
  }) async {
    _ensure(
        PtwAccessPolicy.canSubmit(state.role) && existing.status == 'rejected',
        'resubmit');
    _checkForm(existing.type, updatedFields);
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: updatedFields, sign: sign, timestamp: now);
    final sigs = Map<String, SignatureRecord>.from(existing.signatures)
      ..remove('ehs')
      ..remove('host')
      ..['req'] = sig
      ..['pic'] = sig;

    final updated = existing.copyWith(
      status: 'ehs',
      updated: now,
      fields: updatedFields,
      signatures: sigs,
      clearEhsNotes: true,
      log: [...existing.log, _logEntry(now, 'Revised and resubmitted')],
    );
    await _upsertPermits([updated]);
    state = state.copyWith(
      selectedPermitId: updated.id,
      activeTab: PtwTab.permits,
      clearEditing: true,
    );
  }

  Future<void> approve({
    required Permit permit,
    required HandSignResult sign,
    HostApprovalInfo? hostInfo,
    String? ehsNotes,
  }) async {
    _ensure(PtwAccessPolicy.canApprove(state.role, permit), 'approve');
    final now = DateTime.now().millisecondsSinceEpoch;
    final key = switch (state.role) {
      PtwRole.pic => 'pic',
      PtwRole.ehs => 'ehs',
      _ => 'host',
    };
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final sigs = Map<String, SignatureRecord>.from(permit.signatures)
      ..[key] = sig;

    final nextStatus = switch (key) {
      'pic' => 'ehs',
      'ehs' => permit.type == PermitType.swap ? 'host' : 'pm',
      _ => 'pm',
    };

    final cleanEhsNotes = key == 'ehs' ? (ehsNotes ?? '').trim() : '';
    final msg = switch (key) {
      'pic' => 'Checked by PIC',
      'ehs' => cleanEhsNotes.isNotEmpty
          ? 'Validated by EHS · Notes: $cleanEhsNotes'
          : 'Validated by EHS',
      _ => 'Approved by Host',
    };

    final updated = permit.copyWith(
      status: nextStatus,
      updated: now,
      signatures: sigs,
      host: hostInfo ?? permit.host,
      ehsNotes: key == 'ehs' ? cleanEhsNotes : null,
      clearEhsNotes: key == 'ehs' && cleanEhsNotes.isEmpty,
      log: [...permit.log, _logEntry(now, msg)],
    );
    await _upsertPermits([updated]);
  }

  Future<void> reject({
    required Permit permit,
    required String reason,
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.canReject(state.role, permit), 'reject');
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final rej = ReasonActionRecord(
      name: sig.name,
      role: sig.role,
      timestamp: now,
      why: reason,
      imageBase64: sig.imageBase64,
      isHandDrawn: sig.isHandDrawn,
      verificationCode: sig.verificationCode,
    );
    final updated = permit.copyWith(
      status: 'rejected',
      updated: now,
      rejection: rej,
      log: [...permit.log, _logEntry(now, 'Returned: $reason')],
    );
    await _upsertPermits([updated]);
  }

  Future<Permit> createEnrNotice({
    required Permit tap,
    required Map<String, dynamic> enrFormFields,
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.isPm(state.role, tap) && tap.status == 'pm',
        'create ENR notice');
    final now = DateTime.now().millisecondsSinceEpoch;
    final number = PtwEngine.nextPermitNumber(
      state.project,
      PermitType.enr,
      state.permits,
    );

    final df = (enrFormFields['dateFrom'] ?? '').toString();
    final dt = (enrFormFields['dateTo'] ?? '').toString();
    final tf = (enrFormFields['timeFrom'] ?? '').toString();
    final tt = (enrFormFields['timeTo'] ?? '').toString();
    final stage1Link = EnrLinkPolicy.issue(1, now);
    final tapTrack = tap.strField('track');
    final mergedForSummary = <String, dynamic>{
      ...enrFormFields,
      'track': tapTrack,
    };

    final fields = <String, dynamic>{
      ...enrFormFields,
      'company': PtwEngine.companyName(tap.fields),
      'pic': PtwEngine.picLabel(tap.fields),
      'track': tapTrack,
      'adjacentTrack': PtwEngine.adjacentTrack(tapTrack) ?? '',
      'enrSummary':
          PtwEngine.enrSummaryLabel(mergedForSummary, trackOverride: tapTrack),
      'dates':
          '${PtwFormatters.fmtDateDmy(df)} – ${PtwFormatters.fmtDateDmy(dt)}',
      'times': '${tf.isNotEmpty ? tf : '–'} – ${tt.isNotEmpty ? tt : '–'}',
      'desc': tap.strField('desc'),
      'tapScope': PtwEngine.tapScope(tap.fields),
      'workDays': tap.workingDays(),
      if (tap.excludedDates().isNotEmpty) 'excludedDates': tap.excludedDates(),
      ...stage1Link,
    };

    final enrSig =
        _buildStampedSig(formFields: fields, sign: sign, timestamp: now);
    final enr = Permit(
      id: PtwFormatters.generateUid(),
      project: state.project,
      type: PermitType.enr,
      tapId: tap.id,
      number: number,
      status: 'enr-sent',
      updated: now,
      fields: fields,
      signatures: {'pm': enrSig},
      log: [_logEntry(now, 'ENR Notice sent to the resident engineer')],
    );

    final updatedTap = tap.copyWith(
      updated: now,
      log: [...tap.log, _logEntry(now, 'ENR Notice $number prepared')],
    );

    final toSave = <Permit>[enr, updatedTap];
    // Replaced: returned by ENR, or signed for details that have changed.
    for (final x in state.permits) {
      if (x.type == PermitType.enr &&
          x.tapId == tap.id &&
          x.status != 'enr-rejected' &&
          (x.status == 'returned' || !PtwEngine.isEnrCurrent(x, tap))) {
        toSave.add(x.copyWith(
          status: 'enr-rejected',
          updated: now,
          log: [...x.log, _logEntry(now, 'Replaced by ENR Notice $number')],
        ));
      }
    }
    await _upsertPermits(toSave);
    return enr;
  }

  Future<void> endorseOrReturnEnr({
    required Permit enr,
    required String residentEngineerName,
    required String dateIso,
    required String comments,
    required bool isReturn,
    String returnReason = '',
    String? signatureBase64,
    String channel = 'paper',
    String linkToken = '',
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (channel == 'qr-portal') {
      _ensureLink(enr, 1, linkToken, 'endorse ENR (Link #1)');
      final remote = _remote;
      if (remote != null) {
        final view = await remote.backend.submitExternalEnr({
          'no': enr.number,
          'stage': 1,
          'token': linkToken,
          'action': isReturn ? 'return' : 'endorse',
          'name': residentEngineerName.trim(),
          'date': dateIso,
          'comments': comments,
          'reason': returnReason,
          'signature': signatureBase64 ?? '',
        });
        _mergeExternal(view, linkToken);
        return;
      }
    } else {
      _ensure(
        PtwAccessPolicy.isPm(state.role, enr) && enr.status == 'enr-sent',
        'record ENR endorsement',
      );
    }
    final cleanName = residentEngineerName.trim();
    final vCode = (channel == 'qr-portal' && signatureBase64 != null)
        ? _verificationCode(
            formFields: enr.fields,
            signerName: cleanName,
            signerRole: 'ENR',
            timestampMs: now,
          )
        : null;
    final endorse = EnrEndorsement(
      name: cleanName,
      date: PtwFormatters.fmtDateDmy(dateIso, fallback: ''),
      timestamp: now,
      why: returnReason.trim(),
      comments: comments.trim(),
      result: isReturn ? 'Returned' : 'Recommended',
      signatureBase64: signatureBase64,
      verificationCode: vCode,
      channel: channel,
    );
    final logRole = channel == 'qr-portal' ? 'ENR' : state.role.code;
    final logName = channel == 'qr-portal' ? cleanName : state.currentUserName;
    final logEntry = LogEntry(
      timestamp: now,
      role: logRole,
      name: logName,
      what: isReturn
          ? 'ENR Notice returned by resident engineer${channel == 'qr-portal' ? ' (QR Portal)' : ''}'
          : 'ENR Notice endorsed by resident engineer${channel == 'qr-portal' ? ' (QR Portal)' : ''}',
    );
    final updatedFields = Map<String, dynamic>.from(enr.fields);
    if (!isReturn) {
      updatedFields.addAll(EnrLinkPolicy.issue(2, now));
    }
    if (channel == 'qr-portal') {
      updatedFields[EnrLinkPolicy.stage1UsedKey] = now;
    }

    final updated = enr.copyWith(
      status: isReturn ? 'returned' : 'enr-endorsed',
      updated: now,
      fields: updatedFields,
      endorse: endorse,
      log: [...enr.log, logEntry],
    );
    await _upsertPermits([updated]);
  }

  /// PM re-issues the open stage's link (new token, new expiry). The old link
  /// stops working immediately.
  Future<void> reissueEnrLink({required Permit enr}) async {
    if (_remote != null) return loadEnrLink(enr, reissue: true);
    final stage = switch (enr.status) {
      'enr-sent' => 1,
      'enr-endorsed' => 2,
      _ => 0,
    };
    _ensure(PtwAccessPolicy.isPm(state.role, enr) && stage != 0,
        'reissue ENR link');
    final now = DateTime.now().millisecondsSinceEpoch;
    final updated = enr.copyWith(
      updated: now,
      fields: {...enr.fields, ...EnrLinkPolicy.issue(stage, now)},
      log: [...enr.log, _logEntry(now, 'ENR Link #$stage re-issued')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> approveEnr({
    required Permit enr,
    required String engineerName,
    required String dateIso,
    required String decision,
    required String conditions,
    String? enrRefNo,
    String? photoBase64,
    required HandSignResult sign,
  }) async {
    _ensure(
        PtwAccessPolicy.isPm(state.role, enr) &&
            const {'enr-sent', 'enr-endorsed'}.contains(enr.status),
        'record ENR response');
    final now = DateTime.now().millisecondsSinceEpoch;
    final recSig =
        _buildStampedSig(formFields: enr.fields, sign: sign, timestamp: now);
    final approval = EnrApproval(
      name: engineerName.trim(),
      date: PtwFormatters.fmtDateDmy(dateIso, fallback: ''),
      timestamp: now,
      decision: decision,
      conditions: conditions.trim(),
      enrRefNo: enrRefNo?.trim(),
      photoBase64: photoBase64,
      receivedBy: recSig,
      channel: 'paper',
    );
    final updated = enr.copyWith(
      status: decision == 'Rejected' ? 'enr-rejected' : 'approved',
      updated: now,
      approval: approval,
      log: [
        ...enr.log,
        _logEntry(
          now,
          'ENR Notice ${decision.toLowerCase()} by track engineering',
        ),
      ],
    );
    await _upsertPermits([updated]);
  }

  /// External QR/Link Portal approval by ENR Track Engineering Engineer (no Alstom login required).
  Future<void> approveEnrExternal({
    required Permit enr,
    required String engineerName,
    required String dateIso,
    required String decision,
    required String conditions,
    String? enrRefNo,
    required String signatureBase64,
    required String linkToken,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    _ensureLink(enr, 2, linkToken, 'approve ENR (Link #2)');
    final remote = _remote;
    if (remote != null) {
      final view = await remote.backend.submitExternalEnr({
        'no': enr.number,
        'stage': 2,
        'token': linkToken,
        'decision': decision,
        'name': engineerName.trim(),
        'date': dateIso,
        'conditions': conditions,
        'enrRefNo': enrRefNo ?? '',
        'signature': signatureBase64,
      });
      _mergeExternal(view, linkToken);
      return;
    }
    final cleanName = engineerName.trim();
    final vCode = _verificationCode(
      formFields: enr.fields,
      signerName: cleanName,
      signerRole: 'ENR',
      timestampMs: now,
    );
    final approval = EnrApproval(
      name: cleanName,
      date: PtwFormatters.fmtDateDmy(dateIso, fallback: ''),
      timestamp: now,
      decision: decision,
      conditions: conditions.trim(),
      enrRefNo: enrRefNo?.trim(),
      signatureBase64: signatureBase64,
      verificationCode: vCode,
      channel: 'qr-portal',
    );
    final usedFields = Map<String, dynamic>.from(enr.fields)
      ..[EnrLinkPolicy.stage2UsedKey] = now;
    final updated = enr.copyWith(
      status: decision == 'Rejected' ? 'enr-rejected' : 'approved',
      updated: now,
      fields: usedFields,
      approval: approval,
      log: [
        ...enr.log,
        LogEntry(
          timestamp: now,
          role: 'ENR',
          name: cleanName,
          what:
              'ENR Notice ${decision.toLowerCase()} by track engineering (QR Portal #$vCode)',
        ),
      ],
    );
    await _upsertPermits([updated]);
  }

  Future<void> issuePermit({
    required Permit permit,
    required HandSignResult sign,
  }) async {
    _ensure(
        PtwAccessPolicy.canIssue(state.role, permit, state.permits), 'issue');
    final now = DateTime.now().millisecondsSinceEpoch;
    final number = PtwEngine.nextPermitNumber(
      permit.project,
      permit.type,
      state.permits,
      fields: permit.fields,
    );
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final sigs = Map<String, SignatureRecord>.from(permit.signatures)
      ..['pm'] = sig;

    final masterEnr = PtwEngine.enrOf(permit, state.permits);
    final daily = PtwEngine.needsEnr(permit)
        ? PtwEngine.generateDailyWindows(permit, masterEnr)
        : permit.dailyWindows;
    if (daily.isEmpty && PtwEngine.needsEnr(permit)) {
      _block('The ENR Notice has no working day inside the permit dates.');
    }

    final updated = permit.copyWith(
      number: number,
      status: 'open',
      openedAt: now,
      updated: now,
      signatures: sigs,
      dailyWindows: daily,
      log: [
        ...permit.log,
        _logEntry(
          now,
          daily.isNotEmpty
              ? 'Opened · $number issued (${daily.length} daily ENR windows scheduled)'
              : 'Opened · $number issued',
        ),
      ],
    );
    await _upsertPermits([updated]);
  }

  Future<void> requestDailyWindow({
    required Permit tap,
    required String windowId,
    String? requestedStart,
    String? requestedEnd,
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.canPicOrPm(state.role, tap), 'request daily ENR');
    _checkWindow(tap, windowId, const {'planned'});
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: tap.fields, sign: sign, timestamp: now);
    DailyEnrWindow? target;
    final updatedWindows = tap.dailyWindows.map((w) {
      if (w.id == windowId) {
        final nextStart =
            (requestedStart != null && requestedStart.trim().isNotEmpty)
                ? requestedStart.trim()
                : w.plannedStart;
        final nextEnd = (requestedEnd != null && requestedEnd.trim().isNotEmpty)
            ? requestedEnd.trim()
            : w.plannedEnd;
        target = w.copyWith(
          plannedStart: nextStart,
          plannedEnd: nextEnd,
          status: 'requested',
          requestedAt: now,
          requestedBy: sig,
        );
        return target!;
      }
      return w;
    }).toList();
    if (target == null) return;

    final updated = tap.copyWith(
      updated: now,
      dailyWindows: updatedWindows,
      log: [
        ...tap.log,
        _logEntry(
          now,
          'Daily ENR window ${PtwFormatters.fmtDateDmy(target!.date)} (${target!.plannedStart}–${target!.plannedEnd}) requested',
        ),
      ],
    );
    await _upsertPermits([updated]);
  }

  Future<void> confirmDailyWindow({
    required Permit tap,
    required String windowId,
    required String confirmedStart,
    required String confirmedEnd,
    String blockPost = '',
    String blockNo = '',
    String? photoBase64,
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.isPm(state.role, tap), 'confirm daily ENR');
    _checkWindow(tap, windowId, const {'planned', 'requested'});
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: tap.fields, sign: sign, timestamp: now);
    DailyEnrWindow? target;
    final updatedWindows = tap.dailyWindows.map((w) {
      if (w.id == windowId) {
        target = w;
        return w.copyWith(
          status: 'confirmed',
          confirmedStart: confirmedStart.trim(),
          confirmedEnd: confirmedEnd.trim(),
          blockPost: blockPost.trim(),
          blockNo: blockNo.trim(),
          blockPhotoBase64: photoBase64 ?? w.blockPhotoBase64,
          confirmedAt: now,
          confirmedBy: sig,
        );
      }
      return w;
    }).toList();
    if (target == null) return;

    final updated = tap.copyWith(
      updated: now,
      dailyWindows: updatedWindows,
      log: [
        ...tap.log,
        _logEntry(
          now,
          'Daily ENR window ${PtwFormatters.fmtDateDmy(target!.date)} confirmed (${confirmedStart.trim()}–${confirmedEnd.trim()})',
        ),
      ],
    );
    await _upsertPermits([updated]);
  }

  Future<void> cancelOrSkipDailyWindow({
    required Permit tap,
    required String windowId,
    required bool cancelledByEnr,
    required String reason,
  }) async {
    _ensure(
        cancelledByEnr
            ? PtwAccessPolicy.isPm(state.role, tap)
            : PtwAccessPolicy.canPicOrPm(state.role, tap),
        'cancel daily ENR');
    _checkWindow(
        tap, windowId, const {'planned', 'requested', 'confirmed'});
    final now = DateTime.now().millisecondsSinceEpoch;
    final nextStatus = cancelledByEnr ? 'cancelled-enr' : 'not-used';
    DailyEnrWindow? target;
    final updatedWindows = tap.dailyWindows.map((w) {
      if (w.id == windowId) {
        target = w;
        return w.copyWith(
          status: nextStatus,
          cancelReason: reason.trim(),
        );
      }
      return w;
    }).toList();
    if (target == null) return;

    final label = cancelledByEnr ? 'Cancelled by ENR' : 'Not used (Contractor)';
    final updated = tap.copyWith(
      updated: now,
      // A book-in still waiting for this window can no longer be answered.
      bookins: [
        for (final b in tap.bookins)
          b.state == 'requested' && b.dailyWindowId == windowId
              ? b.copyWith(state: 'done')
              : b,
      ],
      dailyWindows: updatedWindows,
      log: [
        ...tap.log,
        _logEntry(
          now,
          'Daily ENR window ${PtwFormatters.fmtDateDmy(target!.date)} marked $label: ${reason.trim()}',
        ),
      ],
    );
    await _upsertPermits([updated]);
  }

  void _checkWindow(Permit tap, String windowId, Set<String> from) {
    if (tap.status != 'open') {
      _block('The permit is not open (${statusMeta(tap.status).label}).');
    }
    final w = tap.dailyWindows.where((w) => w.id == windowId).firstOrNull;
    if (w != null && !from.contains(w.status)) {
      _block('The daily window of ${PtwFormatters.fmtDateDmy(w.date)} is '
          'already "${w.status}".');
    }
  }

  Future<void> requestBookIn({
    required Permit permit,
    required String blockPost,
    required String blockNo,
    required String blockStart,
    required String blockEnd,
    required String workers,
    String? photoBase64,
    String? dailyWindowId,
  }) async {
    _ensure(state.role == PtwRole.pic, 'book in');
    _block(PtwEngine.bookOwnerBlock(permit, state.currentUserName));
    final nowDt = DateTime.now();
    final now = nowDt.millisecondsSinceEpoch;
    final eff = PtwEngine.effectiveStatus(permit, nowDt);
    if (eff != 'open') {
      _block('Book-in needs an open permit (now: ${statusMeta(eff).label}).');
    }
    if (PtwEngine.activeBookIn(permit) != null) {
      _block('The previous book-in is not finished yet.');
    }
    _block(PtwEngine.bookInBlockReason(permit, nowDt));
    final matchedWindowId = dailyWindowId ??
        PtwEngine.currentConfirmedDailyWindow(permit, nowDt)?.id;
    final window = permit.dailyWindows
        .where((w) => w.id == matchedWindowId)
        .firstOrNull;
    final rec = BookInRecord(
      id: PtwFormatters.generateUid(),
      date: window?.date ??
          PtwEngine.shiftDate(nowDt, blockStart.trim(), blockEnd.trim()),
      blockPost: blockPost.trim(),
      blockNo: blockNo.trim(),
      blockStart: blockStart.trim(),
      blockEnd: blockEnd.trim(),
      workers: workers.trim(),
      pic: state.currentUserName,
      inAt: now,
      state: 'requested',
      photoBase64: photoBase64,
      dailyWindowId: matchedWindowId,
    );
    final updated = permit.copyWith(
      updated: now,
      bookins: [...permit.bookins, rec],
      log: [...permit.log, _logEntry(now, 'Book-in requested')],
    );
    await _upsertPermits([updated], queueWhenOffline: true);
  }

  Future<void> giveGoAhead({
    required Permit permit,
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.isPm(state.role, permit), 'give go-ahead');
    final now = DateTime.now().millisecondsSinceEpoch;
    final eff = PtwEngine.effectiveStatus(permit, DateTime.now());
    if (eff != 'open' && eff != 'overdue') {
      _block('Go-ahead needs an open permit (now: ${statusMeta(eff).label}).');
    }
    final waiting =
        permit.bookins.where((b) => b.state == 'requested').firstOrNull;
    if (waiting == null) _block('There is no book-in waiting for a go-ahead.');
    if (permit.dailyWindows.any((w) =>
        w.id == waiting!.dailyWindowId && w.status != 'confirmed')) {
      _block('The daily ENR window of this book-in is not confirmed.');
    }
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    String? linkedWinId;
    final updatedBookins = permit.bookins.map((b) {
      if (b.state != 'done' && b.state == 'requested') {
        linkedWinId ??= b.dailyWindowId;
        return b.copyWith(go: sig, state: 'in');
      }
      return b;
    }).toList();

    final targetDate = PtwFormatters.isoDate(DateTime.now());
    final updatedWindows = permit.dailyWindows.map((w) {
      final isMatch = (linkedWinId != null && w.id == linkedWinId) ||
          (linkedWinId == null &&
              w.status == 'confirmed' &&
              w.date == targetDate);
      if (isMatch) {
        return w.copyWith(status: 'active');
      }
      return w;
    }).toList();

    final updated = permit.copyWith(
      updated: now,
      bookins: updatedBookins,
      dailyWindows: updatedWindows,
      log: [...permit.log, _logEntry(now, 'Go-ahead given')],
    );
    await _upsertPermits([updated], queueWhenOffline: true);
  }

  Future<void> bookOut({
    required Permit permit,
    String? handbackNote,
  }) async {
    _ensure(state.role == PtwRole.pic, 'book out');
    if (!PtwEngine.peopleOnTrack(permit)) {
      _block('There is no book-in to book out.');
    }
    _block(PtwEngine.bookOwnerBlock(permit, state.currentUserName, out: true));
    final nowDt = DateTime.now();
    final now = nowDt.millisecondsSinceEpoch;
    var isLate = false;
    String? linkedWinId;
    final updatedBookins = permit.bookins.map((b) {
      if (b.state == 'in') {
        linkedWinId ??= b.dailyWindowId;
        if (b.blockEnd.isNotEmpty) {
          final endDt = PtwEngine.windowEndDateTime(
            b.date,
            b.blockStart.isNotEmpty ? b.blockStart : '00:00',
            b.blockEnd,
          );
          if (endDt != null) {
            isLate = nowDt.isAfter(endDt);
          } else {
            isLate = PtwFormatters.fmtHm(now).compareTo(b.blockEnd) > 0;
          }
        }
        return b.copyWith(
          outAt: now,
          clear: true,
          late: isLate,
          state: 'out',
        );
      }
      return b;
    }).toList();

    final noteText = (handbackNote != null && handbackNote.trim().isNotEmpty)
        ? handbackNote.trim()
        : PtwEngine.defaultHandbackNote(permit);
    final hmNow = PtwFormatters.fmtHm(now);
    final updatedWindows = permit.dailyWindows.map((w) {
      final isMatch = (linkedWinId != null && w.id == linkedWinId) ||
          (linkedWinId == null && w.status == 'active');
      if (isMatch) {
        return w.copyWith(
          handbackTime: hmNow,
          handbackNote: noteText,
        );
      }
      return w;
    }).toList();

    final updated = permit.copyWith(
      updated: now,
      bookins: updatedBookins,
      dailyWindows: updatedWindows,
      log: [
        ...permit.log,
        _logEntry(
          now,
          'Booked out ($noteText at $hmNow)${isLate ? ' after the block end time' : ''}',
        ),
      ],
    );
    await _upsertPermits([updated], queueWhenOffline: true);
  }

  Future<void> recordPmBookOut({
    required Permit permit,
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.isPm(state.role, permit), 'record book-out');
    if (!permit.bookins.any((b) => b.state == 'out')) {
      _block('The PIC has not booked out yet.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    String? linkedWinId;
    final updatedBookins = permit.bookins.map((b) {
      if (b.state == 'out') {
        linkedWinId ??= b.dailyWindowId;
        return b.copyWith(state: 'done', pmOut: sig);
      }
      return b;
    }).toList();

    final updatedWindows = permit.dailyWindows.map((w) {
      final isMatch = (linkedWinId != null && w.id == linkedWinId) ||
          (linkedWinId == null && w.status == 'active');
      if (isMatch) {
        return w.copyWith(
          status: 'handed-back',
          handbackAt: now,
          handbackTime: w.handbackTime.isNotEmpty
              ? w.handbackTime
              : PtwFormatters.fmtHm(now),
          handbackPm: sig,
        );
      }
      return w;
    }).toList();

    final updated = permit.copyWith(
      updated: now,
      bookins: updatedBookins,
      dailyWindows: updatedWindows,
      log: [...permit.log, _logEntry(now, 'Book-out & line handback recorded')],
    );
    await _upsertPermits([updated], queueWhenOffline: true);
  }

  Future<void> signWeeklyRenewal({
    required Permit permit,
    String? workers,
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.canSignRenewal(state.role, permit),
        'sign weekly renewal');
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final list = List<RenewalRecord>.from(permit.renewals);
    var idx = list.indexWhere((r) => r.pm == null);
    if (idx < 0) {
      if (list.length >= 4) {
        _block('4 renewals done – a new permit is needed.');
      }
      list.add(const RenewalRecord());
      idx = list.length - 1;
    }

    final current = list[idx];
    if (current.pic == null) {
      if (state.role != PtwRole.pic) return;
      list[idx] = current.copyWith(
        pic: sig,
        workers: (workers ?? permit.strField('workers')).trim(),
      );
    } else if (current.ehs == null) {
      list[idx] = current.copyWith(ehs: sig);
    } else {
      list[idx] = current.copyWith(pm: sig);
    }

    final updated = permit.copyWith(
      updated: now,
      renewals: list,
      log: [...permit.log, _logEntry(now, 'Weekly renewal signed')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> requestClosure({
    required Permit permit,
    required String result,
    String why = '',
    String? damage,
    List<AreaConditionItem>? updatedConditions,
    required HandSignResult sign,
  }) async {
    _ensure(state.role == PtwRole.pic, 'request closure');
    if (permit.status != 'open') _block('The permit is not open.');
    _block(PtwEngine.closureBlockReason(permit, DateTime.now()));
    final now = DateTime.now().millisecondsSinceEpoch;
    final fields = Map<String, dynamic>.from(permit.fields);
    if (permit.type == PermitType.swap && updatedConditions != null) {
      fields['cond'] = updatedConditions.map((c) => c.toJson()).toList();
    }
    final sig =
        _buildStampedSig(formFields: fields, sign: sign, timestamp: now);
    final closure = ClosureRecord(
      name: sig.name,
      role: sig.role,
      timestamp: now,
      result: result,
      why: why.trim(),
      damage: damage,
      imageBase64: sig.imageBase64,
      isHandDrawn: sig.isHandDrawn,
      verificationCode: sig.verificationCode,
    );

    final updated = permit.copyWith(
      status: 'closing',
      updated: now,
      fields: fields,
      closure: closure,
      log: [...permit.log, _logEntry(now, 'Closure requested')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> confirmClose({
    required Permit permit,
    required HandSignResult sign,
  }) async {
    _ensure(
        PtwAccessPolicy.canConfirmClose(state.role, permit), 'confirm close');
    if (permit.status != 'closing') _block('Closure was not requested yet.');
    _block(PtwEngine.closureBlockReason(permit, DateTime.now()));
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final sigs = Map<String, SignatureRecord>.from(permit.signatures)
      ..['closed'] = sig;

    final updatedWindows = permit.dailyWindows.map((w) {
      if (w.status == 'planned' ||
          w.status == 'requested' ||
          w.status == 'confirmed') {
        return w.copyWith(
          status: 'not-used',
          cancelReason: 'Permit closed',
        );
      }
      return w;
    }).toList();

    final updated = permit.copyWith(
      status: 'closed',
      closedAt: now,
      updated: now,
      signatures: sigs,
      dailyWindows: updatedWindows,
      log: [...permit.log, _logEntry(now, 'Closed')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> suspendPermit({
    required Permit permit,
    required String reason,
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.canSuspend(state.role, permit), 'suspend');
    if (permit.status != 'open') _block('Only an open permit can be suspended.');
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final susp = ReasonActionRecord(
      name: sig.name,
      role: sig.role,
      timestamp: now,
      why: reason.trim(),
      imageBase64: sig.imageBase64,
      isHandDrawn: sig.isHandDrawn,
      verificationCode: sig.verificationCode,
    );
    final updated = permit.copyWith(
      status: 'suspended',
      updated: now,
      suspension: susp,
      log: [...permit.log, _logEntry(now, 'Suspended: ${reason.trim()}')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> resumePermit({required Permit permit}) async {
    _ensure(PtwAccessPolicy.isPm(state.role, permit), 'resume');
    if (permit.status != 'suspended') _block('The permit is not suspended.');
    final now = DateTime.now().millisecondsSinceEpoch;
    final updated = permit.copyWith(
      status: 'open',
      updated: now,
      log: [...permit.log, _logEntry(now, 'Restarted after suspension')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> cancelOpenPermit({
    required Permit permit,
    required String reasonCategory,
    String extraReason = '',
    required HandSignResult sign,
  }) async {
    _ensure(PtwAccessPolicy.canCancelOpen(state.role, permit), 'cancel');
    if (!const {'open', 'suspended'}.contains(permit.status)) {
      _block('Only an open or suspended permit can be cancelled.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final baseWhy = reasonCategory.trim().isNotEmpty
        ? reasonCategory.trim()
        : (permit.suspension != null
            ? 'After suspension: ${permit.suspension!.why}'
            : 'Emergency');
    final combinedWhy = extraReason.trim().isNotEmpty
        ? '$baseWhy – ${extraReason.trim()}'
        : baseWhy;

    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final sigs = Map<String, SignatureRecord>.from(permit.signatures)
      ..['closed'] = sig;

    final closure = ClosureRecord(
      name: sig.name,
      role: sig.role,
      timestamp: now,
      result: 'NOT COMPLETED / CANCELLED',
      why: combinedWhy,
      imageBase64: sig.imageBase64,
      isHandDrawn: sig.isHandDrawn,
      verificationCode: sig.verificationCode,
    );

    final updated = permit.copyWith(
      status: 'cancelled',
      closedAt: now,
      updated: now,
      signatures: sigs,
      closure: closure,
      log: [...permit.log, _logEntry(now, 'Cancelled: $baseWhy')],
    );
    await _upsertPermits([updated]);
  }
}
