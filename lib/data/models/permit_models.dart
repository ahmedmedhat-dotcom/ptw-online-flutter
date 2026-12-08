import 'dart:convert';

import '../../core/config/ptw_config.dart';

class SignatureRecord {
  const SignatureRecord({
    required this.name,
    required this.role,
    required this.timestamp,
    this.imageBase64,
    this.isHandDrawn = false,
    this.verificationCode,
  });

  final String name;
  final String role;
  final int timestamp;
  final String? imageBase64;
  final bool isHandDrawn;
  final String? verificationCode;

  SignatureRecord copyWith({
    String? name,
    String? role,
    int? timestamp,
    String? imageBase64,
    bool? isHandDrawn,
    String? verificationCode,
  }) {
    return SignatureRecord(
      name: name ?? this.name,
      role: role ?? this.role,
      timestamp: timestamp ?? this.timestamp,
      imageBase64: imageBase64 ?? this.imageBase64,
      isHandDrawn: isHandDrawn ?? this.isHandDrawn,
      verificationCode: verificationCode ?? this.verificationCode,
    );
  }

  Map<String, dynamic> toJson() => {
        'n': name,
        'r': role,
        't': timestamp,
        if (imageBase64 != null) 'img': imageBase64,
        if (isHandDrawn) 'hand': true,
        if (verificationCode != null) 'v': verificationCode,
      };

  factory SignatureRecord.fromJson(Map<String, dynamic> json) {
    return SignatureRecord(
      name: (json['n'] ?? '').toString(),
      role: (json['r'] ?? '').toString(),
      timestamp: (json['t'] as num?)?.toInt() ?? 0,
      imageBase64: json['img'] as String?,
      isHandDrawn: json['hand'] == true,
      verificationCode: json['v'] as String?,
    );
  }
}

class StoredSignatureProfile {
  const StoredSignatureProfile({
    required this.imageBase64,
    required this.pinHash,
    required this.updatedAt,
  });

  final String imageBase64;
  final String pinHash;
  final int updatedAt;

  Map<String, dynamic> toJson() => {
        'img': imageBase64,
        'pin': pinHash,
        'at': updatedAt,
      };

  factory StoredSignatureProfile.fromJson(Map<String, dynamic> json) {
    return StoredSignatureProfile(
      imageBase64: (json['img'] ?? '').toString(),
      pinHash: (json['pin'] ?? '').toString(),
      updatedAt: (json['at'] as num?)?.toInt() ?? 0,
    );
  }
}

class BookInRecord {
  const BookInRecord({
    required this.id,
    required this.date,
    required this.blockPost,
    required this.blockNo,
    required this.blockStart,
    required this.blockEnd,
    required this.workers,
    required this.pic,
    this.inAt,
    this.go,
    this.outAt,
    this.clear = false,
    this.late = false,
    required this.state,
    this.pmOut,
    this.photoBase64,
    this.dailyWindowId,
  });

  final String id;
  final String date;
  final String blockPost;
  final String blockNo;
  final String blockStart;
  final String blockEnd;
  final String workers;
  final String pic;
  final int? inAt;
  final SignatureRecord? go;
  final int? outAt;
  final bool clear;
  final bool late;
  final String state; // requested | in | out | done
  final SignatureRecord? pmOut;
  final String? photoBase64;
  final String? dailyWindowId;

  BookInRecord copyWith({
    SignatureRecord? go,
    int? outAt,
    bool? clear,
    bool? late,
    String? state,
    SignatureRecord? pmOut,
    String? dailyWindowId,
  }) {
    return BookInRecord(
      id: id,
      date: date,
      blockPost: blockPost,
      blockNo: blockNo,
      blockStart: blockStart,
      blockEnd: blockEnd,
      workers: workers,
      pic: pic,
      inAt: inAt,
      go: go ?? this.go,
      outAt: outAt ?? this.outAt,
      clear: clear ?? this.clear,
      late: late ?? this.late,
      state: state ?? this.state,
      pmOut: pmOut ?? this.pmOut,
      photoBase64: photoBase64,
      dailyWindowId: dailyWindowId ?? this.dailyWindowId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'blockPost': blockPost,
        'blockNo': blockNo,
        'blockStart': blockStart,
        'blockEnd': blockEnd,
        'workers': workers,
        'pic': pic,
        if (inAt != null) 'inAt': inAt,
        if (go != null) 'go': go!.toJson(),
        if (outAt != null) 'outAt': outAt,
        'clear': clear,
        'late': late,
        'state': state,
        if (pmOut != null) 'pmOut': pmOut!.toJson(),
        if (photoBase64 != null) 'photo': photoBase64,
        if (dailyWindowId != null) 'dwId': dailyWindowId,
      };

  factory BookInRecord.fromJson(Map<String, dynamic> json) {
    return BookInRecord(
      id: (json['id'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      blockPost: (json['blockPost'] ?? '').toString(),
      blockNo: (json['blockNo'] ?? '').toString(),
      blockStart: (json['blockStart'] ?? '').toString(),
      blockEnd: (json['blockEnd'] ?? '').toString(),
      workers: (json['workers'] ?? '').toString(),
      pic: (json['pic'] ?? '').toString(),
      inAt: (json['inAt'] as num?)?.toInt(),
      go: json['go'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['go'] as Map<String, dynamic>)
          : null,
      outAt: (json['outAt'] as num?)?.toInt(),
      clear: json['clear'] == true,
      late: json['late'] == true,
      state: (json['state'] ?? 'requested').toString(),
      pmOut: json['pmOut'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['pmOut'] as Map<String, dynamic>)
          : null,
      photoBase64: json['photo'] as String?,
      dailyWindowId: json['dwId'] as String?,
    );
  }
}

/// Daily track access / cut-line / slackness execution window under an ENR TAP.
class DailyEnrWindow {
  const DailyEnrWindow({
    required this.id,
    required this.date,
    required this.plannedStart,
    required this.plannedEnd,
    required this.requestType,
    required this.status,
    this.confirmedStart = '',
    this.confirmedEnd = '',
    this.blockPost = '',
    this.blockNo = '',
    this.blockPhotoBase64,
    this.requestedAt,
    this.confirmedAt,
    this.handbackAt,
    this.handbackTime = '',
    this.handbackNote = '',
    this.cancelReason = '',
    this.requestedBy,
    this.confirmedBy,
    this.handbackPic,
    this.handbackPm,
  });

  final String id;
  final String date; // YYYY-MM-DD anchored to start date
  final String plannedStart;
  final String plannedEnd;
  final String requestType; // Cut line | Slackness 8 km/h | Slackness 30 km/h
  // planned | requested | confirmed | active | handed-back | cancelled-enr | not-used
  final String status;
  final String confirmedStart;
  final String confirmedEnd;
  final String blockPost;
  final String blockNo;
  final String? blockPhotoBase64;
  final int? requestedAt;
  final int? confirmedAt;
  final int? handbackAt;
  final String handbackTime;
  final String handbackNote;
  final String cancelReason;
  final SignatureRecord? requestedBy;
  final SignatureRecord? confirmedBy;
  final SignatureRecord? handbackPic;
  final SignatureRecord? handbackPm;

  String get effectiveStart =>
      confirmedStart.isNotEmpty ? confirmedStart : plannedStart;

  String get effectiveEnd =>
      confirmedEnd.isNotEmpty ? confirmedEnd : plannedEnd;

  DailyEnrWindow copyWith({
    String? plannedStart,
    String? plannedEnd,
    String? requestType,
    String? status,
    String? confirmedStart,
    String? confirmedEnd,
    String? blockPost,
    String? blockNo,
    String? blockPhotoBase64,
    int? requestedAt,
    int? confirmedAt,
    int? handbackAt,
    String? handbackTime,
    String? handbackNote,
    String? cancelReason,
    SignatureRecord? requestedBy,
    SignatureRecord? confirmedBy,
    SignatureRecord? handbackPic,
    SignatureRecord? handbackPm,
  }) {
    return DailyEnrWindow(
      id: id,
      date: date,
      plannedStart: plannedStart ?? this.plannedStart,
      plannedEnd: plannedEnd ?? this.plannedEnd,
      requestType: requestType ?? this.requestType,
      status: status ?? this.status,
      confirmedStart: confirmedStart ?? this.confirmedStart,
      confirmedEnd: confirmedEnd ?? this.confirmedEnd,
      blockPost: blockPost ?? this.blockPost,
      blockNo: blockNo ?? this.blockNo,
      blockPhotoBase64: blockPhotoBase64 ?? this.blockPhotoBase64,
      requestedAt: requestedAt ?? this.requestedAt,
      confirmedAt: confirmedAt ?? this.confirmedAt,
      handbackAt: handbackAt ?? this.handbackAt,
      handbackTime: handbackTime ?? this.handbackTime,
      handbackNote: handbackNote ?? this.handbackNote,
      cancelReason: cancelReason ?? this.cancelReason,
      requestedBy: requestedBy ?? this.requestedBy,
      confirmedBy: confirmedBy ?? this.confirmedBy,
      handbackPic: handbackPic ?? this.handbackPic,
      handbackPm: handbackPm ?? this.handbackPm,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'ps': plannedStart,
        'pe': plannedEnd,
        'req': requestType,
        'st': status,
        if (confirmedStart.isNotEmpty) 'cs': confirmedStart,
        if (confirmedEnd.isNotEmpty) 'ce': confirmedEnd,
        if (blockPost.isNotEmpty) 'bp': blockPost,
        if (blockNo.isNotEmpty) 'bn': blockNo,
        if (blockPhotoBase64 != null) 'bph': blockPhotoBase64,
        if (requestedAt != null) 'ra': requestedAt,
        if (confirmedAt != null) 'ca': confirmedAt,
        if (handbackAt != null) 'ha': handbackAt,
        if (handbackTime.isNotEmpty) 'ht': handbackTime,
        if (handbackNote.isNotEmpty) 'hn': handbackNote,
        if (cancelReason.isNotEmpty) 'cr': cancelReason,
        if (requestedBy != null) 'rb': requestedBy!.toJson(),
        if (confirmedBy != null) 'cb': confirmedBy!.toJson(),
        if (handbackPic != null) 'hp': handbackPic!.toJson(),
        if (handbackPm != null) 'hpm': handbackPm!.toJson(),
      };

  factory DailyEnrWindow.fromJson(Map<String, dynamic> json) {
    return DailyEnrWindow(
      id: (json['id'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      plannedStart: (json['ps'] ?? '').toString(),
      plannedEnd: (json['pe'] ?? '').toString(),
      requestType: (json['req'] ?? '').toString(),
      status: (json['st'] ?? 'planned').toString(),
      confirmedStart: (json['cs'] ?? '').toString(),
      confirmedEnd: (json['ce'] ?? '').toString(),
      blockPost: (json['bp'] ?? '').toString(),
      blockNo: (json['bn'] ?? '').toString(),
      blockPhotoBase64: json['bph'] as String?,
      requestedAt: (json['ra'] as num?)?.toInt(),
      confirmedAt: (json['ca'] as num?)?.toInt(),
      handbackAt: (json['ha'] as num?)?.toInt(),
      handbackTime: (json['ht'] ?? '').toString(),
      handbackNote: (json['hn'] ?? '').toString(),
      cancelReason: (json['cr'] ?? '').toString(),
      requestedBy: json['rb'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['rb'] as Map<String, dynamic>)
          : null,
      confirmedBy: json['cb'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['cb'] as Map<String, dynamic>)
          : null,
      handbackPic: json['hp'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['hp'] as Map<String, dynamic>)
          : null,
      handbackPm: json['hpm'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['hpm'] as Map<String, dynamic>)
          : null,
    );
  }
}

class RenewalRecord {
  const RenewalRecord({
    this.pic,
    this.workers,
    this.ehs,
    this.pm,
  });

  final SignatureRecord? pic;
  final String? workers;
  final SignatureRecord? ehs;
  final SignatureRecord? pm;

  RenewalRecord copyWith({
    SignatureRecord? pic,
    String? workers,
    SignatureRecord? ehs,
    SignatureRecord? pm,
  }) {
    return RenewalRecord(
      pic: pic ?? this.pic,
      workers: workers ?? this.workers,
      ehs: ehs ?? this.ehs,
      pm: pm ?? this.pm,
    );
  }

  Map<String, dynamic> toJson() => {
        if (pic != null) 'pic': pic!.toJson(),
        if (workers != null) 'workers': workers,
        if (ehs != null) 'ehs': ehs!.toJson(),
        if (pm != null) 'pm': pm!.toJson(),
      };

  factory RenewalRecord.fromJson(Map<String, dynamic> json) {
    return RenewalRecord(
      pic: json['pic'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['pic'] as Map<String, dynamic>)
          : null,
      workers: json['workers']?.toString(),
      ehs: json['ehs'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['ehs'] as Map<String, dynamic>)
          : null,
      pm: json['pm'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['pm'] as Map<String, dynamic>)
          : null,
    );
  }
}

class AreaConditionItem {
  const AreaConditionItem({
    required this.item,
    required this.before,
    this.beforePhotoBase64,
    this.after,
    this.afterPhotoBase64,
  });

  final String item;
  final String before;
  final String? beforePhotoBase64;
  final String? after;
  final String? afterPhotoBase64;

  AreaConditionItem copyWith({
    String? item,
    String? before,
    String? beforePhotoBase64,
    String? after,
    String? afterPhotoBase64,
  }) {
    return AreaConditionItem(
      item: item ?? this.item,
      before: before ?? this.before,
      beforePhotoBase64: beforePhotoBase64 ?? this.beforePhotoBase64,
      after: after ?? this.after,
      afterPhotoBase64: afterPhotoBase64 ?? this.afterPhotoBase64,
    );
  }

  Map<String, dynamic> toJson() => {
        'item': item,
        'before': before,
        if (beforePhotoBase64 != null && beforePhotoBase64!.isNotEmpty)
          'bph': beforePhotoBase64,
        if (after != null && after!.isNotEmpty) 'after': after,
        if (afterPhotoBase64 != null && afterPhotoBase64!.isNotEmpty)
          'aph': afterPhotoBase64,
      };

  factory AreaConditionItem.fromJson(Map<String, dynamic> json) {
    return AreaConditionItem(
      item: (json['item'] ?? '').toString(),
      before: (json['before'] ?? '').toString(),
      beforePhotoBase64: json['bph'] as String?,
      after: json['after'] as String?,
      afterPhotoBase64: json['aph'] as String?,
    );
  }
}

class HostApprovalInfo {
  const HostApprovalInfo({
    required this.keysHandedOver,
    this.otherInstructions = '',
    this.hostEhs = '',
  });

  final bool keysHandedOver;
  final String otherInstructions;
  final String hostEhs;

  Map<String, dynamic> toJson() => {
        'keys': keysHandedOver,
        'other': otherInstructions,
        'ehs': hostEhs,
      };

  factory HostApprovalInfo.fromJson(Map<String, dynamic> json) {
    return HostApprovalInfo(
      keysHandedOver: json['keys'] == true,
      otherInstructions: (json['other'] ?? '').toString(),
      hostEhs: (json['ehs'] ?? '').toString(),
    );
  }
}

class EnrEndorsement {
  const EnrEndorsement({
    required this.name,
    required this.date,
    required this.timestamp,
    this.why = '',
    this.comments = '',
    this.result = 'Recommended',
    this.signatureBase64,
    this.verificationCode,
    this.channel = 'paper',
  });

  final String name;
  final String date;
  final int timestamp;
  final String why;
  final String comments;
  final String result; // Recommended | Returned
  final String? signatureBase64;
  final String? verificationCode;
  final String channel; // paper | qr-portal

  Map<String, dynamic> toJson() => {
        'n': name,
        'd': date,
        't': timestamp,
        'why': why,
        'comments': comments,
        'res': result,
        if (signatureBase64 != null) 'sig': signatureBase64,
        if (verificationCode != null) 'v': verificationCode,
        if (channel != 'paper') 'ch': channel,
      };

  factory EnrEndorsement.fromJson(Map<String, dynamic> json) {
    return EnrEndorsement(
      name: (json['n'] ?? '').toString(),
      date: (json['d'] ?? '').toString(),
      timestamp: (json['t'] as num?)?.toInt() ?? 0,
      why: (json['why'] ?? '').toString(),
      comments: (json['comments'] ?? '').toString(),
      result: (json['res'] ?? 'Recommended').toString(),
      signatureBase64: json['sig'] as String?,
      verificationCode: json['v'] as String?,
      channel: (json['ch'] ?? 'paper').toString(),
    );
  }
}

class EnrApproval {
  const EnrApproval({
    required this.name,
    required this.date,
    required this.timestamp,
    required this.decision,
    this.conditions = '',
    this.photoBase64,
    this.receivedBy,
    this.signatureBase64,
    this.verificationCode,
    this.enrRefNo,
    this.channel = 'paper',
  });

  final String name;
  final String date;
  final int timestamp;
  final String decision; // Approved | Approved with conditions | Rejected
  final String conditions;
  final String? photoBase64;
  final SignatureRecord? receivedBy;
  final String? signatureBase64;
  final String? verificationCode;
  final String? enrRefNo;
  final String channel; // paper | qr-portal

  EnrApproval copyWith({SignatureRecord? receivedBy}) {
    return EnrApproval(
      name: name,
      date: date,
      timestamp: timestamp,
      decision: decision,
      conditions: conditions,
      photoBase64: photoBase64,
      receivedBy: receivedBy ?? this.receivedBy,
      signatureBase64: signatureBase64,
      verificationCode: verificationCode,
      enrRefNo: enrRefNo,
      channel: channel,
    );
  }

  Map<String, dynamic> toJson() => {
        'n': name,
        'd': date,
        't': timestamp,
        'dec': decision,
        'cond': conditions,
        if (photoBase64 != null) 'photo': photoBase64,
        if (receivedBy != null) 'rec': receivedBy!.toJson(),
        if (signatureBase64 != null) 'sig': signatureBase64,
        if (verificationCode != null) 'v': verificationCode,
        if (enrRefNo != null && enrRefNo!.isNotEmpty) 'ref': enrRefNo,
        if (channel != 'paper') 'ch': channel,
      };

  factory EnrApproval.fromJson(Map<String, dynamic> json) {
    return EnrApproval(
      name: (json['n'] ?? '').toString(),
      date: (json['d'] ?? '').toString(),
      timestamp: (json['t'] as num?)?.toInt() ?? 0,
      decision: (json['dec'] ?? '').toString(),
      conditions: (json['cond'] ?? '').toString(),
      photoBase64: json['photo'] as String?,
      receivedBy: json['rec'] is Map<String, dynamic>
          ? SignatureRecord.fromJson(json['rec'] as Map<String, dynamic>)
          : null,
      signatureBase64: json['sig'] as String?,
      verificationCode: json['v'] as String?,
      enrRefNo: json['ref'] as String?,
      channel: (json['ch'] ?? 'paper').toString(),
    );
  }
}

class ClosureRecord {
  const ClosureRecord({
    required this.name,
    required this.role,
    required this.timestamp,
    required this.result,
    this.why = '',
    this.damage,
    this.imageBase64,
    this.isHandDrawn = false,
    this.verificationCode,
  });

  final String name;
  final String role;
  final int timestamp;
  final String result;
  final String why;
  final String? damage;
  final String? imageBase64;
  final bool isHandDrawn;
  final String? verificationCode;

  SignatureRecord toSignatureRecord() => SignatureRecord(
        name: name,
        role: role,
        timestamp: timestamp,
        imageBase64: imageBase64,
        isHandDrawn: isHandDrawn,
        verificationCode: verificationCode,
      );

  ClosureRecord copyWith({
    String? imageBase64,
    bool? isHandDrawn,
    String? verificationCode,
  }) {
    return ClosureRecord(
      name: name,
      role: role,
      timestamp: timestamp,
      result: result,
      why: why,
      damage: damage,
      imageBase64: imageBase64 ?? this.imageBase64,
      isHandDrawn: isHandDrawn ?? this.isHandDrawn,
      verificationCode: verificationCode ?? this.verificationCode,
    );
  }

  Map<String, dynamic> toJson() => {
        'n': name,
        'r': role,
        't': timestamp,
        'result': result,
        'why': why,
        if (damage != null) 'damage': damage,
        if (imageBase64 != null) 'img': imageBase64,
        if (isHandDrawn) 'hand': true,
        if (verificationCode != null) 'v': verificationCode,
      };

  factory ClosureRecord.fromJson(Map<String, dynamic> json) {
    return ClosureRecord(
      name: (json['n'] ?? '').toString(),
      role: (json['r'] ?? '').toString(),
      timestamp: (json['t'] as num?)?.toInt() ?? 0,
      result: (json['result'] ?? '').toString(),
      why: (json['why'] ?? '').toString(),
      damage: json['damage'] as String?,
      imageBase64: json['img'] as String?,
      isHandDrawn: json['hand'] == true,
      verificationCode: json['v'] as String?,
    );
  }
}

class ReasonActionRecord {
  const ReasonActionRecord({
    required this.name,
    required this.role,
    required this.timestamp,
    required this.why,
    this.imageBase64,
    this.isHandDrawn = false,
    this.verificationCode,
  });

  final String name;
  final String role;
  final int timestamp;
  final String why;
  final String? imageBase64;
  final bool isHandDrawn;
  final String? verificationCode;

  ReasonActionRecord copyWith({
    String? imageBase64,
    bool? isHandDrawn,
    String? verificationCode,
  }) {
    return ReasonActionRecord(
      name: name,
      role: role,
      timestamp: timestamp,
      why: why,
      imageBase64: imageBase64 ?? this.imageBase64,
      isHandDrawn: isHandDrawn ?? this.isHandDrawn,
      verificationCode: verificationCode ?? this.verificationCode,
    );
  }

  Map<String, dynamic> toJson() => {
        'n': name,
        'r': role,
        't': timestamp,
        'why': why,
        if (imageBase64 != null) 'img': imageBase64,
        if (isHandDrawn) 'hand': true,
        if (verificationCode != null) 'v': verificationCode,
      };

  factory ReasonActionRecord.fromJson(Map<String, dynamic> json) {
    return ReasonActionRecord(
      name: (json['n'] ?? '').toString(),
      role: (json['r'] ?? '').toString(),
      timestamp: (json['t'] as num?)?.toInt() ?? 0,
      why: (json['why'] ?? '').toString(),
      imageBase64: json['img'] as String?,
      isHandDrawn: json['hand'] == true,
      verificationCode: json['v'] as String?,
    );
  }
}

class LogEntry {
  const LogEntry({
    required this.timestamp,
    required this.role,
    required this.name,
    required this.what,
  });

  final int timestamp;
  final String role;
  final String name;
  final String what;

  Map<String, dynamic> toJson() => {
        't': timestamp,
        'r': role,
        'n': name,
        'w': what,
      };

  factory LogEntry.fromJson(Map<String, dynamic> json) {
    return LogEntry(
      timestamp: (json['t'] as num?)?.toInt() ?? 0,
      role: (json['r'] ?? '').toString(),
      name: (json['n'] ?? '').toString(),
      what: (json['w'] ?? '').toString(),
    );
  }
}

class Permit {
  const Permit({
    required this.id,
    required this.project,
    required this.type,
    this.ref,
    this.number,
    this.tapId,
    required this.status,
    this.sample = false,
    this.openedAt,
    this.closedAt,
    required this.updated,
    required this.fields,
    required this.signatures,
    this.bookins = const [],
    this.dailyWindows = const [],
    this.renewals = const [],
    this.log = const [],
    this.host,
    this.endorse,
    this.approval,
    this.ehsNotes,
    this.closure,
    this.rejection,
    this.suspension,
  });

  final String id;
  final ProjectCode project;
  final PermitType type;
  final String? ref;
  final String? number;
  final String? tapId;
  final String status;
  final bool sample;
  final int? openedAt;
  final int? closedAt;
  final int updated;
  final Map<String, dynamic> fields;
  final Map<String, SignatureRecord> signatures; // keys: req, pic, ehs, host, pm, closed
  final List<BookInRecord> bookins;
  final List<DailyEnrWindow> dailyWindows;
  final List<RenewalRecord> renewals;
  final List<LogEntry> log;
  final HostApprovalInfo? host;
  final EnrEndorsement? endorse;
  final EnrApproval? approval;
  final String? ehsNotes;
  final ClosureRecord? closure;
  final ReasonActionRecord? rejection;
  final ReasonActionRecord? suspension;

  String get displayLabel => number ?? 'Request ${ref ?? id}';

  String strField(String key) => (fields[key] ?? '').toString();

  List<String> listField(String key) {
    final v = fields[key];
    if (v is List) return v.map((e) => e.toString()).toList();
    return const [];
  }

  /// Working ISO weekday numbers (1=Mon .. 7=Sun); defaults Sat–Thu [6,7,1,2,3,4].
  List<int> workingDays() {
    final v = fields['workDays'];
    if (v is List && v.isNotEmpty) {
      return v
          .map((e) => int.tryParse(e.toString()))
          .whereType<int>()
          .toList();
    }
    return const [6, 7, 1, 2, 3, 4];
  }

  List<String> excludedDates() => listField('excludedDates');

  Map<String, String> mapField(String key) {
    final v = fields[key];
    if (v is Map) {
      return v.map((k, val) => MapEntry(k.toString(), val?.toString() ?? ''));
    }
    return const {};
  }

  List<AreaConditionItem> conditionItems() {
    final v = fields['cond'];
    if (v is List) {
      return v
          .whereType<Map>()
          .map((e) => AreaConditionItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  Permit copyWith({
    String? number,
    String? status,
    int? openedAt,
    int? closedAt,
    int? updated,
    Map<String, dynamic>? fields,
    Map<String, SignatureRecord>? signatures,
    List<BookInRecord>? bookins,
    List<DailyEnrWindow>? dailyWindows,
    List<RenewalRecord>? renewals,
    List<LogEntry>? log,
    HostApprovalInfo? host,
    EnrEndorsement? endorse,
    EnrApproval? approval,
    String? ehsNotes,
    bool clearEhsNotes = false,
    ClosureRecord? closure,
    ReasonActionRecord? rejection,
    ReasonActionRecord? suspension,
  }) {
    return Permit(
      id: id,
      project: project,
      type: type,
      ref: ref,
      number: number ?? this.number,
      tapId: tapId,
      status: status ?? this.status,
      sample: sample,
      openedAt: openedAt ?? this.openedAt,
      closedAt: closedAt ?? this.closedAt,
      updated: updated ?? this.updated,
      fields: fields ?? this.fields,
      signatures: signatures ?? this.signatures,
      bookins: bookins ?? this.bookins,
      dailyWindows: dailyWindows ?? this.dailyWindows,
      renewals: renewals ?? this.renewals,
      log: log ?? this.log,
      host: host ?? this.host,
      endorse: endorse ?? this.endorse,
      approval: approval ?? this.approval,
      ehsNotes: clearEhsNotes ? null : (ehsNotes ?? this.ehsNotes),
      closure: closure ?? this.closure,
      rejection: rejection ?? this.rejection,
      suspension: suspension ?? this.suspension,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'project': kProjects[project]!.prefix,
        'type': type.code,
        if (ref != null) 'ref': ref,
        if (number != null) 'number': number,
        if (tapId != null) 'tapId': tapId,
        'status': status,
        if (sample) 'sample': true,
        if (openedAt != null) 'openedAt': openedAt,
        if (closedAt != null) 'closedAt': closedAt,
        'updated': updated,
        'f': fields,
        'sig': signatures.map((k, v) => MapEntry(k, v.toJson())),
        'bookins': bookins.map((b) => b.toJson()).toList(),
        if (dailyWindows.isNotEmpty)
          'dailyWindows': dailyWindows.map((w) => w.toJson()).toList(),
        'renewals': renewals.map((r) => r.toJson()).toList(),
        'log': log.map((l) => l.toJson()).toList(),
        if (host != null) 'host': host!.toJson(),
        if (endorse != null) 'endorse': endorse!.toJson(),
        if (approval != null) 'approval': approval!.toJson(),
        if (ehsNotes != null && ehsNotes!.isNotEmpty) 'ehsNotes': ehsNotes,
        if (closure != null) 'closure': closure!.toJson(),
        if (rejection != null) 'rej': rejection!.toJson(),
        if (suspension != null) 'susp': suspension!.toJson(),
      };

  factory Permit.fromJson(Map<String, dynamic> json) {
    final rawSig = json['sig'] as Map<String, dynamic>? ?? {};
    final sigs = <String, SignatureRecord>{};
    for (final e in rawSig.entries) {
      if (e.value is Map<String, dynamic>) {
        sigs[e.key] = SignatureRecord.fromJson(e.value as Map<String, dynamic>);
      }
    }

    return Permit(
      id: (json['id'] ?? '').toString(),
      project: projectFromPrefix(json['project']?.toString()),
      type: PermitType.fromCode(json['type']?.toString()),
      ref: json['ref'] as String?,
      number: json['number'] as String?,
      tapId: json['tapId'] as String?,
      status: (json['status'] ?? 'pic').toString(),
      sample: json['sample'] == true,
      openedAt: (json['openedAt'] as num?)?.toInt(),
      closedAt: (json['closedAt'] as num?)?.toInt(),
      updated: (json['updated'] as num?)?.toInt() ?? 0,
      fields: Map<String, dynamic>.from(
        jsonDecode(jsonEncode(json['f'] ?? {})) as Map,
      ),
      signatures: sigs,
      bookins: (json['bookins'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BookInRecord.fromJson)
          .toList(),
      dailyWindows: (json['dailyWindows'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(DailyEnrWindow.fromJson)
          .toList(),
      renewals: (json['renewals'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(RenewalRecord.fromJson)
          .toList(),
      log: (json['log'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(LogEntry.fromJson)
          .toList(),
      host: json['host'] is Map<String, dynamic>
          ? HostApprovalInfo.fromJson(json['host'] as Map<String, dynamic>)
          : null,
      endorse: json['endorse'] is Map<String, dynamic>
          ? EnrEndorsement.fromJson(json['endorse'] as Map<String, dynamic>)
          : null,
      approval: json['approval'] is Map<String, dynamic>
          ? EnrApproval.fromJson(json['approval'] as Map<String, dynamic>)
          : null,
      ehsNotes: json['ehsNotes'] as String?,
      closure: json['closure'] is Map<String, dynamic>
          ? ClosureRecord.fromJson(json['closure'] as Map<String, dynamic>)
          : null,
      rejection: json['rej'] is Map<String, dynamic>
          ? ReasonActionRecord.fromJson(json['rej'] as Map<String, dynamic>)
          : null,
      suspension: json['susp'] is Map<String, dynamic>
          ? ReasonActionRecord.fromJson(json['susp'] as Map<String, dynamic>)
          : null,
    );
  }
}
