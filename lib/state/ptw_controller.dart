import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/ptw_engine.dart';
import '../core/config/ptw_config.dart';
import '../core/utils/hash_utils.dart';
import '../core/utils/kp_parser.dart';
import '../../data/models/permit_models.dart';
import '../../data/repositories/local_permit_repository.dart';
import '../../data/repositories/permit_repository.dart';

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
    this.role = PtwRole.req,
    this.activeTab = PtwTab.tasks,
    this.selectedPermitId,
    this.editingPermitId,
    this.newType = PermitType.tap,
    this.searchQuery = '',
    this.typeFilter,
    this.isDarkMode = false,
    this.permits = const [],
    this.roleNames = const {},
    this.signatures = const {},
  });

  final bool loading;
  final ProjectCode project;
  final PtwRole role;
  final PtwTab activeTab;
  final String? selectedPermitId;
  final String? editingPermitId;
  final PermitType newType;
  final String searchQuery;
  final PermitType? typeFilter;
  final bool isDarkMode;
  final List<Permit> permits;
  final Map<String, String> roleNames;
  final Map<String, StoredSignatureProfile> signatures;

  String get currentUserName => (roleNames[role.code] ?? '').trim();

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
    PermitType? newType,
    String? searchQuery,
    PermitType? typeFilter,
    bool clearTypeFilter = false,
    bool? isDarkMode,
    List<Permit>? permits,
    Map<String, String>? roleNames,
    Map<String, StoredSignatureProfile>? signatures,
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
      newType: newType ?? this.newType,
      searchQuery: searchQuery ?? this.searchQuery,
      typeFilter:
          clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      isDarkMode: isDarkMode ?? this.isDarkMode,
      permits: permits ?? this.permits,
      roleNames: roleNames ?? this.roleNames,
      signatures: signatures ?? this.signatures,
    );
  }
}

final permitRepositoryProvider = Provider<PermitRepository>((ref) {
  return LocalPermitRepository();
});

final ptwControllerProvider =
    StateNotifierProvider<PtwController, PtwState>((ref) {
  return PtwController(ref.read(permitRepositoryProvider))..init();
});

class PtwController extends StateNotifier<PtwState> {
  PtwController(this._repo) : super(const PtwState());

  final PermitRepository _repo;

  Future<void> init() async {
    final permits = await _repo.loadPermits();
    final names = await _repo.loadRoleNames();
    final signs = await _repo.loadSignatures();
    state = state.copyWith(
      loading: false,
      permits: permits,
      roleNames: names,
      signatures: signs,
    );
  }

  void setProject(ProjectCode project) {
    state = state.copyWith(
      project: project,
      clearSelected: true,
      clearEditing: true,
    );
  }

  void setRole(PtwRole role) {
    state = state.copyWith(role: role);
  }

  Future<void> setCurrentUserName(String name) async {
    final updated = Map<String, String>.from(state.roleNames);
    updated[state.role.code] = name;
    state = state.copyWith(roleNames: updated);
    await _repo.saveRoleNames(updated);
  }

  void setTab(PtwTab tab) {
    state = state.copyWith(
      activeTab: tab,
      clearSelected: true,
      clearEditing: tab != PtwTab.newRequest,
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
    state = state.copyWith(newType: type);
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

  void startEditReturnedPermit(Permit permit) {
    state = state.copyWith(
      editingPermitId: permit.id,
      newType: permit.type,
      activeTab: PtwTab.newRequest,
    );
  }

  Future<void> resetDemoData() async {
    final seed = await _repo.resetToSample();
    state = state.copyWith(
      permits: seed,
      clearSelected: true,
      clearEditing: true,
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
        : PtwHashUtils.pinHash(trimmed, pin);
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
    final v = PtwHashUtils.verificationCode(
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

  LogEntry _logEntry(int timestamp, String what) => LogEntry(
        timestamp: timestamp,
        role: state.role.code,
        name: state.currentUserName,
        what: what,
      );

  Future<void> _upsertPermits(List<Permit> changed) async {
    final list = List<Permit>.from(state.permits);
    for (final p in changed) {
      final idx = list.indexWhere((x) => x.id == p.id);
      if (idx < 0) {
        list.add(p);
      } else {
        list[idx] = p;
      }
    }
    state = state.copyWith(permits: list);
    await _repo.savePermits(list);
  }

  Future<Permit> submitNew({
    required PermitType type,
    required Map<String, dynamic> fields,
    required HandSignResult sign,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig = _buildStampedSig(formFields: fields, sign: sign, timestamp: now);
    final p = Permit(
      id: PtwFormatters.generateUid(),
      project: state.project,
      type: type,
      ref: PtwFormatters.generateRequestRef(),
      status: 'pic',
      updated: now,
      fields: fields,
      signatures: {'req': sig},
      log: [_logEntry(now, 'Request submitted')],
    );
    await _upsertPermits([p]);
    state = state.copyWith(
      selectedPermitId: p.id,
      activeTab: PtwTab.permits,
      clearEditing: true,
    );
    return p;
  }

  Future<void> resubmitEdited({
    required Permit existing,
    required Map<String, dynamic> updatedFields,
    required HandSignResult sign,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: updatedFields, sign: sign, timestamp: now);
    final sigs = Map<String, SignatureRecord>.from(existing.signatures)
      ..remove('pic')
      ..remove('ehs')
      ..remove('host')
      ..['req'] = sig;

    final updated = existing.copyWith(
      status: 'pic',
      updated: now,
      fields: updatedFields,
      signatures: sigs,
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
  }) async {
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

    final msg = switch (key) {
      'pic' => 'Checked by PIC',
      'ehs' => 'Validated by EHS',
      _ => 'Approved by Host',
    };

    final updated = permit.copyWith(
      status: nextStatus,
      updated: now,
      signatures: sigs,
      host: hostInfo ?? permit.host,
      log: [...permit.log, _logEntry(now, msg)],
    );
    await _upsertPermits([updated]);
  }

  Future<void> reject({
    required Permit permit,
    required String reason,
    required HandSignResult sign,
  }) async {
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
    final now = DateTime.now().millisecondsSinceEpoch;
    final oldEnr = PtwEngine.enrOf(tap, state.permits);
    final number = PtwEngine.nextPermitNumber(
      state.project,
      PermitType.enr,
      state.permits,
    );

    final df = (enrFormFields['dateFrom'] ?? '').toString();
    final dt = (enrFormFields['dateTo'] ?? '').toString();
    final tf = (enrFormFields['timeFrom'] ?? '').toString();
    final tt = (enrFormFields['timeTo'] ?? '').toString();

    final fields = <String, dynamic>{
      ...enrFormFields,
      'company': PtwEngine.companyName(tap.fields),
      'pic': tap.strField('pic'),
      'dates': '${PtwFormatters.fmtDateDmy(df)} – ${PtwFormatters.fmtDateDmy(dt)}',
      'times': '${tf.isNotEmpty ? tf : '–'} – ${tt.isNotEmpty ? tt : '–'}',
      'desc': tap.strField('desc'),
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
    if (oldEnr != null && oldEnr.status == 'returned') {
      toSave.add(oldEnr.copyWith(status: 'enr-rejected', updated: now));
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
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final endorse = EnrEndorsement(
      name: residentEngineerName.trim(),
      date: PtwFormatters.fmtDateDmy(dateIso, fallback: ''),
      timestamp: now,
      why: returnReason.trim(),
      comments: comments.trim(),
      result: isReturn ? 'Returned' : 'Recommended',
    );
    final updated = enr.copyWith(
      status: isReturn ? 'returned' : 'enr-endorsed',
      updated: now,
      endorse: endorse,
      log: [
        ...enr.log,
        _logEntry(
          now,
          isReturn
              ? 'ENR Notice returned by resident engineer'
              : 'ENR Notice endorsed by resident engineer',
        ),
      ],
    );
    await _upsertPermits([updated]);
  }

  Future<void> approveEnr({
    required Permit enr,
    required String engineerName,
    required String dateIso,
    required String decision,
    required String conditions,
    String? photoBase64,
    required HandSignResult sign,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final recSig =
        _buildStampedSig(formFields: enr.fields, sign: sign, timestamp: now);
    final approval = EnrApproval(
      name: engineerName.trim(),
      date: PtwFormatters.fmtDateDmy(dateIso, fallback: ''),
      timestamp: now,
      decision: decision,
      conditions: conditions.trim(),
      photoBase64: photoBase64,
      receivedBy: recSig,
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

  Future<void> issuePermit({
    required Permit permit,
    required HandSignResult sign,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final number = PtwEngine.nextPermitNumber(
      permit.project,
      permit.type,
      state.permits,
    );
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final sigs = Map<String, SignatureRecord>.from(permit.signatures)
      ..['pm'] = sig;

    final updated = permit.copyWith(
      number: number,
      status: 'open',
      openedAt: now,
      updated: now,
      signatures: sigs,
      log: [...permit.log, _logEntry(now, 'Opened · $number issued')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> requestBookIn({
    required Permit permit,
    required String blockPost,
    required String blockNo,
    required String blockStart,
    required String blockEnd,
    required String workers,
    String? photoBase64,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final rec = BookInRecord(
      id: PtwFormatters.generateUid(),
      date: PtwFormatters.isoDate(),
      blockPost: blockPost.trim(),
      blockNo: blockNo.trim(),
      blockStart: blockStart.trim(),
      blockEnd: blockEnd.trim(),
      workers: workers.trim(),
      pic: state.currentUserName,
      inAt: now,
      state: 'requested',
      photoBase64: photoBase64,
    );
    final updated = permit.copyWith(
      updated: now,
      bookins: [...permit.bookins, rec],
      log: [...permit.log, _logEntry(now, 'Book-in requested')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> giveGoAhead({
    required Permit permit,
    required HandSignResult sign,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final updatedBookins = permit.bookins.map((b) {
      if (b.state != 'done' && b.state == 'requested') {
        return b.copyWith(go: sig, state: 'in');
      }
      return b;
    }).toList();

    final updated = permit.copyWith(
      updated: now,
      bookins: updatedBookins,
      log: [...permit.log, _logEntry(now, 'Go-ahead given')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> bookOut({required Permit permit}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    var isLate = false;
    final updatedBookins = permit.bookins.map((b) {
      if (b.state == 'in') {
        isLate = b.blockEnd.isNotEmpty &&
            PtwFormatters.fmtHm(now).compareTo(b.blockEnd) > 0;
        return b.copyWith(
          outAt: now,
          clear: true,
          late: isLate,
          state: 'out',
        );
      }
      return b;
    }).toList();

    final updated = permit.copyWith(
      updated: now,
      bookins: updatedBookins,
      log: [
        ...permit.log,
        _logEntry(now, 'Booked out${isLate ? ' after the block end time' : ''}'),
      ],
    );
    await _upsertPermits([updated]);
  }

  Future<void> recordPmBookOut({
    required Permit permit,
    required HandSignResult sign,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final updatedBookins = permit.bookins.map((b) {
      if (b.state == 'out') {
        return b.copyWith(state: 'done', pmOut: sig);
      }
      return b;
    }).toList();

    final updated = permit.copyWith(
      updated: now,
      bookins: updatedBookins,
      log: [...permit.log, _logEntry(now, 'Book-out recorded')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> signWeeklyRenewal({
    required Permit permit,
    String? workers,
    required HandSignResult sign,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final list = List<RenewalRecord>.from(permit.renewals);
    var idx = list.indexWhere((r) => r.pm == null);
    if (idx < 0) {
      if (list.length >= 4) return;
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
    final now = DateTime.now().millisecondsSinceEpoch;
    final fields = Map<String, dynamic>.from(permit.fields);
    if (permit.type == PermitType.swap && updatedConditions != null) {
      fields['cond'] = updatedConditions.map((c) => c.toJson()).toList();
    }
    final sig = _buildStampedSig(formFields: fields, sign: sign, timestamp: now);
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
    final now = DateTime.now().millisecondsSinceEpoch;
    final sig =
        _buildStampedSig(formFields: permit.fields, sign: sign, timestamp: now);
    final sigs = Map<String, SignatureRecord>.from(permit.signatures)
      ..['closed'] = sig;

    final updated = permit.copyWith(
      status: 'closed',
      closedAt: now,
      updated: now,
      signatures: sigs,
      log: [...permit.log, _logEntry(now, 'Closed')],
    );
    await _upsertPermits([updated]);
  }

  Future<void> suspendPermit({
    required Permit permit,
    required String reason,
    required HandSignResult sign,
  }) async {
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
