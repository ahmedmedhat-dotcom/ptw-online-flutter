import 'package:flutter/material.dart';

import '../../theme/alstom_brand_theme.dart';

/// Project prefixes & partners matching `PROJ` in `01_App/index.html`.
enum ProjectCode { cl1, cl2, cl3, b10 }

class ProjectConfig {
  const ProjectConfig({
    required this.code,
    required this.prefix,
    required this.name,
    required this.partner,
    required this.logoKeys,
  });

  final ProjectCode code;
  final String prefix;
  final String name;
  final String partner;
  final List<String> logoKeys;


  List<String> get companyOptions => ['ALSTOM', partner, 'Subcontractor'];

  List<String> get workForOptions => ['ALSTOM', partner];

  List<String> get ownerOptions => ['ALSTOM', partner, 'Other'];
}

const Map<ProjectCode, ProjectConfig> kProjects = {
  ProjectCode.cl1: ProjectConfig(
    code: ProjectCode.cl1,
    prefix: 'CL1',
    name: 'CATLDP-LOT 1',
    partner: 'RME',
    logoKeys: ['rowad'],
  ),
  ProjectCode.cl2: ProjectConfig(
    code: ProjectCode.cl2,
    prefix: 'CL2',
    name: 'CATLDP-LOT 2',
    partner: 'CP',
    logoKeys: ['cp'],
  ),
  ProjectCode.cl3: ProjectConfig(
    code: ProjectCode.cl3,
    prefix: 'CL3',
    name: 'CATLDP-LOT 3',
    partner: 'RME',
    logoKeys: ['rowad'],
  ),
  ProjectCode.b10: ProjectConfig(
    code: ProjectCode.b10,
    prefix: 'B10',
    name: 'B10',
    partner: 'RME & CP',
    logoKeys: ['rowad', 'cp'],
  ),
};

/// Document code of the issued paper form, printed at the top of each page.
/// The ENR Notice has none of its own: it is a page of the TAP form.
String formCode(ProjectCode project, PermitType type) {
  final t = type == PermitType.enr ? PermitType.tap : type;
  if (project == ProjectCode.cl1) {
    return 'ALS-LT1-${t == PermitType.tap ? 'Secxx' : 'EISxx'}-OPC-${t.code}-FRM';
  }
  return '${kProjects[project]!.prefix}-PMG-FRM-${t.code}';
}

/// Revision of the issued paper form. Change it only together with the
/// contents of the form.
String formRev(ProjectCode project, PermitType type) =>
    type == PermitType.swap && project != ProjectCode.cl1 ? 'Rev A' : 'Rev B';

ProjectCode projectFromPrefix(String? prefix) {
  return switch (prefix?.toUpperCase()) {
    'CL2' => ProjectCode.cl2,
    'CL3' => ProjectCode.cl3,
    'B10' => ProjectCode.b10,
    _ => ProjectCode.cl1,
  };
}

/// Roles matching `ROLES` in `01_App/index.html`.
enum PtwRole {
  /// Kept for signatures made before the PIC became the requester.
  req('REQ', 'Requester'),
  pic('PIC', 'PIC · Requester'),
  ehs('EHS', 'EHS · Validator'),
  host('HOST', 'Host (area owner)'),
  pma('PMA', 'Permit Manager · ALSTOM'),
  pmp('PMP', 'Permit Manager · Partner');

  const PtwRole(this.code, this.label);
  final String code;
  final String label;

  /// Roles a user can act as.
  static List<PtwRole> get active =>
      values.where((r) => r != PtwRole.req).toList();

  /// The role to start with; an account that only has the old Requester role
  /// can still read.
  static PtwRole firstOf(Set<PtwRole> allowed) =>
      active.where(allowed.contains).firstOrNull ?? PtwRole.req;

  static PtwRole fromCode(String? code) {
    return PtwRole.values.firstWhere(
      (r) => r.code == code,
      orElse: () => PtwRole.req,
    );
  }
}

/// Permit types matching `TYPES` and `FT` in `01_App/index.html`.
enum PermitType {
  tap('TAP', 'Track Access Permit', 'Works on or next to the track',
      'TAP Track Access Permit', 'TRACK ACCESS PERMIT'),
  gwp('GWP', 'General Work Permit', 'Works in buildings and technical rooms',
      'GWP General Work Permit', 'GENERAL WORK PERMIT'),
  swap('SWAP', 'Shared Works Area Permit', "Working in another party's area",
      'SWAP Shared Works Area Permit', 'SHARED WORKS AREA PERMIT'),
  enr('ENR', 'ENR Notice', 'Notice to Egyptian National Railways',
      'ENR Notice (Ifada)', 'NOTICE TO ENR (IFADA)');

  const PermitType(
    this.code,
    this.title,
    this.subtitle,
    this.formHeaderTitle,
    this.formTitleUpper,
  );

  final String code;
  final String title;
  final String subtitle;
  final String formHeaderTitle;
  final String formTitleUpper;

  Color badgeColor(AlstomSemanticColors sem) => switch (this) {
        PermitType.tap => sem.tapBadge,
        PermitType.gwp => sem.gwpBadge,
        PermitType.swap => sem.swapBadge,
        PermitType.enr => sem.enrBadge,
      };

  static PermitType fromCode(String? code) {
    return PermitType.values.firstWhere(
      (t) => t.code == code,
      orElse: () => PermitType.tap,
    );
  }
}

enum StatusKind { open, wait, bad, neutral }

class StatusMeta {
  const StatusMeta(this.label, this.kind);
  final String label;
  final StatusKind kind;
}

/// All 17 status keys matching `ST` in `01_App/index.html`.
const Map<String, StatusMeta> kPermitStatuses = {
  'pic': StatusMeta('Waiting PIC check', StatusKind.wait),
  'ehs': StatusMeta('Waiting EHS validation', StatusKind.wait),
  'host': StatusMeta('Waiting Host approval', StatusKind.wait),
  'pm': StatusMeta('Waiting Permit Manager', StatusKind.wait),
  'open': StatusMeta('Open', StatusKind.open),
  'overdue': StatusMeta('Suspended · renewal overdue', StatusKind.bad),
  'expired': StatusMeta('Validity ended', StatusKind.bad),
  'suspended': StatusMeta('Suspended', StatusKind.bad),
  'closing': StatusMeta('Closure requested', StatusKind.wait),
  'closed': StatusMeta('Closed', StatusKind.neutral),
  'cancelled': StatusMeta('Cancelled', StatusKind.bad),
  'rejected': StatusMeta('Returned to PIC', StatusKind.bad),
  'enr-sent': StatusMeta('Sent to ENR resident engineer', StatusKind.wait),
  'enr-endorsed': StatusMeta('Endorsed · waiting track engineering', StatusKind.wait),
  'approved': StatusMeta('Approved by ENR', StatusKind.open),
  'returned': StatusMeta('Returned by ENR', StatusKind.bad),
  'enr-rejected': StatusMeta('Rejected by ENR', StatusKind.bad),
};

StatusMeta statusMeta(String status) =>
    kPermitStatuses[status] ?? StatusMeta(status, StatusKind.neutral);

/// Dropdown / checkbox option lists matching `01_App/index.html`.
const List<String> kTapActivities = [
  'Excavation / trench',
  'Cable / FOC laying',
  'Under-track crossing',
  'Foundations',
  'Trackside installation',
  'Tests',
  'Survey',
  'Other',
];

const List<String> kSwapHazards = [
  'Hot works',
  'Working at height',
  'Heavy equipment',
  'Excavation',
  'Lifting',
  'Electrical',
  'Hand & power tools',
  'Confined space',
  'Other',
];

const List<String> kDisciplines = [
  'Civil',
  'Track',
  'Signalling',
  'Telecom',
  'Power',
  'E&M',
  'Survey',
];

const Map<String, String> kDistanceLabels = {
  '0 – 2 m': '0 – 2 m (Slackness 8 km/h; line closure subject to ENR)',
  '2 – 3 m': '2 – 3 m (Slackness 30 km/h)',
  '> 3 m': '> 3 m (None)',
};

const List<String> kDistanceEnrOptions = [
  'None',
  'Cut line',
  'Slackness 8 km/h',
  'Slackness 30 km/h',
];

const List<String> kZones = [
  'Control Zone',
  'Automatic Zone',
  'LX Zone',
  'Other',
];

const List<String> kTapEhsPermits = [
  'Hot work',
  'Work at height',
  'Lifting',
  'Excavation',
  'Confined space',
  'Other',
];

const List<String> kGwpEhsPermits = [
  'Cold work',
  'Hot work',
  'Work at height',
  'Lifting',
  'Excavation',
  'Electrical',
  'Confined space',
  'Other',
];

const List<String> kEnrRequestedOptions = [
  'Cut line',
  'Slackness 8 km/h',
  'Slackness 30 km/h',
  'Other',
];

const List<String> kCancelReasons = [
  'Safety control measures not implemented or compromised',
  'Scope or work area changed without updating the permit',
  'Emergency',
];

const String kWeeklyRenewalNote =
    'Each weekly renewal confirms that the works, location, team and site conditions are unchanged and that no change results in new requirements. Any change identified by the PIC and EHS requires a new permit. High-risk works need a new EHS permit each shift. If the weekly renewal is not done on time, the permit is suspended and no work is done until it is renewed.';

const String kAppendix4TapNote =
    'Contract Agreement – Appendix 4, [4](d): max. 2 locations at 8 km/h and 2 locations at 30 km/h at the same time along the whole line (including de-interlocking); moveable 30 km/h slackness limited to 500 m for each side of track (one UP, one DOWN); line closure subject to ENR permission.';

/// Instructions shown at the top of the TAP Part 5 Daily Book-in / Book-out
/// Log (the only book-in/out section of the TAP), on screen and in the PDF.
const kTapBookInInstructions =
    'Send a photo of the ENR block permit to the Permit Manager at book-in. '
    'Book-out must be done before the block end time.';
