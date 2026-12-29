import 'dart:convert';

import '../../core/config/ptw_config.dart';
import '../../core/utils/kp_parser.dart';
import '../../domain/ptw_engine.dart';
import '../models/permit_models.dart';
import 'sample_permits.dart';
import 'sample_photos.dart';

/// What the local demo starts with: the base samples plus permits of every
/// type, activity, project and stage. Invented people, places and documents.
List<Permit> buildDemoPermits([DateTime? nowOverride]) => [
      for (final p in buildSamplePermits(nowOverride)) _demoText(p),
      ...buildSimulationPermits(nowOverride),
    ];

/// The base samples with full names and the work written in Arabic, as in the
/// rest of the demo.
Permit _demoText(Permit p) {
  var raw = jsonEncode(p.toJson());
  _demoTexts.forEach((a, b) => raw = raw.replaceAll(a, b));
  return Permit.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

const _demoTexts = {
  'A. Samir': 'Ahmed Samir',
  'H. Nabil': 'Hany Nabil',
  'M. Adel': 'Mohamed Adel',
  'Y. Ali': 'Youssef Ali',
  'R. Saad': 'Ramy Saad',
  'O. Kamal': 'Omar Kamal',
  'W. Gamal': 'Walid Gamal',
  'S. Mahmoud': 'Sherif Mahmoud',
  'T. Hassan': 'Tarek Hassan',
  'Trench and cable laying along the UP track': 'حفر خندق ومد كابلات بمحاذاة سكة UP',
  'Installation of interlocking cabinets': 'تركيب كبائن نظام الربط (Interlocking)',
  'Foundations for location cases': 'تنفيذ أساسات كبائن المعدات الجانبية',
  'Cable tray and rack installation, hand tools': 'تركيب حوامل الكابلات وكبائن الاتصالات بعدد يدوية',
  'Fibre patch panels': 'تركيب لوحات توصيل الألياف الضوئية',
  'Under-track crossing for cable duct': 'تنفيذ عدية أسفل السكة لمواسير الكابلات',
  'Lookout at both ends; work 08:00–14:00 only': 'وجود مراقب سكة عند الطرفين، والعمل من 08:00 إلى 14:00 فقط',
  'Mini excavator, hand tools': 'حفار صغير، عدد يدوية',
  'Pallet truck, hand tools': 'عربة نقل يدوية، عدد يدوية',
  'Concrete mixer': 'خلاطة خرسانة',
  'Splicing kit': 'طقم لحام ألياف ضوئية',
  'Hand tools, pipe pusher': 'عدد يدوية، ماكينة دفع مواسير',
  'Slackness lifted': 'تم رفع التهدئة',
  'Clean, no damage': 'نظيفة ولا يوجد تلف',
  'In service, no damage': 'في الخدمة ولا يوجد تلف',
  'Floor and walls': 'الأرضية والحوائط',
  'Existing telecom racks': 'كبائن الاتصالات القائمة',
};

const _allWeek = [6, 7, 1, 2, 3, 4, 5];

List<Permit> buildSimulationPermits([DateTime? nowOverride]) {
  final now = nowOverride ?? DateTime.now();
  int d(int day, [int hour = 8, int minute = 0]) =>
      DateTime(now.year, now.month, now.day + day, hour, minute)
          .millisecondsSinceEpoch;
  String ds(int day) =>
      PtwFormatters.isoDate(DateTime(now.year, now.month, now.day + day));
  SignatureRecord g(String n, String r, int t) =>
      SignatureRecord(name: n, role: r, timestamp: t);
  LogEntry log(int t, String r, String n, String w) =>
      LogEntry(timestamp: t, role: r, name: n, what: w);

  /// Permits asked for on day [from] - 4, checked a day later and issued on
  /// the morning of day [from]. [stage] is how far each one went.
  Permit make({
    required String id,
    required PermitType type,
    required String stage, // ehs | host | pm | issued
    required int from,
    required int to,
    required Map<String, dynamic> fields,
    required String pic,
    required String phone,
    ProjectCode project = ProjectCode.cl1,
    String ehs = 'Ramy Saad',
    String pmRole = 'PMA',
    String pm = 'Omar Kamal',
    String? number,
    String? status,
    String? ehsNotes,
    List<String> ehsPermits = const [],
    String? otherEhs,
    List<BookInRecord> bookins = const [],
    List<DailyEnrWindow> dailyWindows = const [],
    List<RenewalRecord> renewals = const [],
    HostApprovalInfo? host,
    ClosureRecord? closure,
    ReasonActionRecord? rejection,
    ReasonActionRecord? suspension,
    int? closedAt,
    List<LogEntry> more = const [],
  }) {
    // Requests still in approval were sent yesterday.
    final sent = stage == 'issued' ? from - 4 : -1;
    final checked = stage == 'issued' ? from - 3 : 0;
    final issued = stage == 'issued';
    final reviewed = stage != 'ehs' && rejection == null;
    return Permit(
      id: id,
      project: project,
      type: type,
      ref: 'S${id.toUpperCase()}',
      number: number,
      status: status ?? (issued ? 'open' : stage),
      sample: true,
      openedAt: issued ? d(from, 7) : null,
      closedAt: closedAt,
      updated: closedAt ?? (issued ? d(from, 7) : d(checked, 7, 30)),
      fields: {
        if (type == PermitType.tap) 'kind': 'New permit',
        'reqDate': ds(sent),
        'pic': pic,
        'picPhone': phone,
        if (type != PermitType.swap) 'requester': '$pic / $phone',
        'dateFrom': ds(from),
        'dateTo': ds(to),
        'emergency': 'Site EHS 0100 000 0009',
        if (type != PermitType.swap) ...{
          'workersList': true,
          'swapYN': 'No',
          'ehsP': {
            for (final e in ehsPermits) e: e == 'Other' ? (otherEhs ?? '') : '',
          },
          'ehsPhotos': {
            for (final e in ehsPermits) e: [kSampleEhsPermitPhoto],
          },
        },
        'workersPhotos': [kSampleWorkersListPhoto],
        ...fields,
      },
      signatures: {
        'req': g(pic, 'PIC', d(sent, 10)),
        'pic': g(pic, 'PIC', d(sent, 10)),
        if (reviewed) 'ehs': g(ehs, 'EHS', d(checked, 7, 30)),
        if (type == PermitType.swap && (issued || stage == 'pm'))
          'host': g('Mohamed Adel', 'HOST', d(checked, 13)),
        if (issued) 'pm': g(pm, pmRole, d(from, 7)),
        if (status == 'closed') 'closed': g(pm, pmRole, closedAt!),
      },
      ehsNotes: ehsNotes,
      bookins: bookins,
      dailyWindows: dailyWindows,
      renewals: renewals,
      host: host,
      closure: closure,
      rejection: rejection,
      suspension: suspension,
      log: [
        log(d(sent, 10), 'PIC', pic, 'Request submitted'),
        if (reviewed) log(d(checked, 7, 30), 'EHS', ehs, 'Validated by EHS'),
        if (type == PermitType.swap && (issued || stage == 'pm'))
          log(d(checked, 13), 'HOST', 'Mohamed Adel', 'Use of the area approved by the Host'),
        if (issued) log(d(from, 7), pmRole, pm, 'Opened · $number issued'),
        ...more,
      ],
    );
  }

  BookInRecord book(String id, int day, String pic, SignatureRecord Function(int) pm,
          {required String workers,
          int from = 8,
          int hours = 6,
          String post = '',
          String block = '',
          String? window}) =>
      BookInRecord(
        id: id,
        date: ds(day),
        blockPost: post,
        blockNo: block,
        blockStart: '${'$from'.padLeft(2, '0')}:00',
        blockEnd: '${'${(from + hours) % 24}'.padLeft(2, '0')}:00',
        workers: workers,
        pic: pic,
        inAt: d(day, from, 5),
        go: pm(d(day, from, 12)),
        outAt: d(day, from + hours - 1, 35),
        clear: true,
        late: false,
        state: 'done',
        pmOut: pm(d(day, from + hours - 1, 45)),
        dailyWindowId: window,
      );

  SignatureRecord Function(int) by(String n, String r) => (t) => g(n, r, t);

  // Night possession: line cut on DOWN, so 8 km/h on UP.
  final cutFrom = ds(-3), cutTo = ds(4);
  final nights = [
    for (final (i, day) in PtwEngine.computeScheduledWorkDates(
            cutFrom, cutTo, _allWeek, const []).indexed)
      () {
        final off = i - 3; // days from today
        final done = off < 0;
        final booked = off <= 0;
        return DailyEnrWindow(
          id: 'dw_x3_$i',
          date: day,
          plannedStart: '23:00',
          plannedEnd: '04:00',
          requestType: 'Cut line',
          status: done ? 'handed-back' : (off == 0 ? 'confirmed' : 'planned'),
          confirmedStart: booked ? '23:00' : '',
          confirmedEnd: booked ? '04:00' : '',
          blockPost: booked ? 'Block 26' : '',
          blockNo: booked ? 'BP-26${40 + i}' : '',
          requestedAt: booked ? d(off - 1, 10) : null,
          confirmedAt: booked ? d(off - 1, 15) : null,
          handbackAt: done ? d(off + 1, 3, 45) : null,
          handbackTime: done ? '03:40' : '',
          handbackNote: done ? 'السكة خالية وتم عدّ المعدات' : '',
        );
      }(),
  ];

  const cutScope = {
    'company': 'Subcontractor',
    'subName': 'Nile Track Works Co.',
    'workFor': 'RME',
    'discipline': 'Civil',
    'numCode': 'Sec04',
    'line': 'Main line',
    'station': 'Station 7',
    'track': 'DOWN',
    'kpFrom': '26+400',
    'kpTo': '26+460',
    'length': '60',
    'zone': 'LX Zone',
    'dist': '0 – 2 m',
    'enrReq': 'Cut line',
    'activity': ['Under-track crossing', 'Excavation / trench'],
    'desc': 'تنفيذ عدية أسفل السكة عند المزلقان: 4 مواسير HDPE قطر 110 مم، خلال فترة الإغلاق الليلي',
    'equip': 'حفار كاوتش، صندوق سند جوانب الحفر، أبراج إضاءة، هزاز دمك',
    'workers': '14',
    'lookouts': '3',
    'timeFrom': '23:00',
    'timeTo': '04:00',
    'shift': 'Night',
    'workDays': _allWeek,
    'ms': 'CL1-RME-MS-024 rev C',
    'ra': 'CL1-RME-RA-024 rev C',
  };
  final cutTap = make(
    id: 'x3', type: PermitType.tap, stage: 'issued', from: -3, to: 4,
    pic: 'Karim Fathy', phone: '0100 000 0004', ehs: 'Hany Nabil', pmRole: 'PMP', pm: 'Mohamed Adel',
    number: 'ALS-LT1-Sec04-OPC-TAP-FRM-0003',
    ehsPermits: ['Excavation', 'Lifting'],
    ehsNotes: 'وجود مراقب سكة عند طرفي العدية، وعدّ المعدات قبل تسليم السكة.',
    fields: cutScope,
    dailyWindows: nights,
    bookins: [
      for (var i = 0; i < 3; i++)
        book('b_x3_$i', i - 3, 'Karim Fathy', by('Mohamed Adel', 'PMP'),
            workers: '14', from: 23, hours: 5, post: 'Block 26', block: 'BP-26${40 + i}', window: 'dw_x3_$i'),
    ],
  );

  return [
    // ---- LOT 1, on the track
    make(
      id: 'x1', type: PermitType.tap, stage: 'issued', from: -3, to: 11,
      pic: 'Youssef Ali', phone: '0100 000 0002',
      number: 'ALS-LT1-Sec02-OPC-TAP-FRM-0002',
      ehsPermits: ['Work at height', 'Lifting'],
      ehsNotes: 'إيقاف أعمال الرفع إذا زادت سرعة الرياح عن 10 م/ث.',
      fields: {
        'company': 'ALSTOM', 'discipline': 'Signalling', 'numCode': 'Sec02',
        'line': 'Main line', 'station': 'Station 5', 'track': 'DOWN',
        'kpFrom': '18+200', 'kpTo': '18+650', 'length': '450',
        'zone': 'Control Zone', 'dist': '> 3 m', 'enrReq': 'None',
        'activity': ['Trackside installation'],
        'desc': 'تركيب 3 صواري سيمافور وكبائن المعدات الجانبية الخاصة بها',
        'equip': 'ونش 15 طن، سلة رفع أفراد، مفاتيح عزم',
        'workers': '9', 'lookouts': '2', 'timeFrom': '08:00', 'timeTo': '16:00', 'shift': 'Day',
        'ms': 'CL1-ALS-MS-021 rev B', 'ra': 'CL1-ALS-RA-021 rev B',
      },
      bookins: [
        for (var i = -3; i < 0; i++)
          book('b_x1_${i + 3}', i, 'Youssef Ali', by('Omar Kamal', 'PMA'), workers: '9', hours: 7),
      ],
    ),
    cutTap,
    Permit(
      id: 'x3e',
      project: ProjectCode.cl1,
      type: PermitType.enr,
      tapId: 'x3',
      number: 'CL1-ENR-0002',
      status: 'approved',
      sample: true,
      updated: d(-4, 12),
      fields: {
        'company': 'Subcontractor',
        'pic': 'Karim Fathy / 0100 000 0004',
        'requested': 'Cut line',
        'dateFrom': cutFrom,
        'dateTo': cutTo,
        'timeFrom': '23:00',
        'timeTo': '04:00',
        'dates': '${PtwFormatters.fmtDateDmy(cutFrom)} – ${PtwFormatters.fmtDateDmy(cutTo)}',
        'times': '23:00 – 04:00',
        'announce': 'Yes',
        'workDays': _allWeek,
        'tapScope': PtwEngine.tapScope(cutTap.fields),
        'desc': cutScope['desc'],
      },
      signatures: {'pm': g('Mohamed Adel', 'PMP', d(-6, 11))},
      endorse: EnrEndorsement(
          name: 'Eng. Sherif Mahmoud', date: '', timestamp: d(-5, 10), comments: 'لا توجد قطارات مجدولة خلال فترة الإغلاق'),
      approval: EnrApproval(
        name: 'Eng. Tarek Hassan',
        date: '',
        timestamp: d(-4, 12),
        decision: 'Approved with conditions',
        conditions: 'تهدئة 8 كم/س على سكة UP، وحراسة المزلقان طوال الليل',
        receivedBy: g('Mohamed Adel', 'PMP', d(-4, 13)),
      ),
      log: [
        log(d(-6, 11), 'PMP', 'Mohamed Adel', 'ENR Notice sent to the resident engineer'),
        log(d(-5, 10), 'PMP', 'Mohamed Adel', 'ENR Notice endorsed by resident engineer'),
        log(d(-4, 12), 'PMP', 'Mohamed Adel', 'ENR Notice approved by track engineering'),
      ],
    ),
    make(
      id: 'x4', type: PermitType.tap, stage: 'issued', from: -18, to: -14, status: 'closed',
      pic: 'Nader Farid', phone: '0100 000 0005',
      number: 'ALS-LT1-Sec03-OPC-TAP-FRM-0004',
      ehsPermits: ['Other'], otherEhs: 'العمل بجوار سكة عاملة',
      fields: {
        'company': 'ALSTOM', 'discipline': 'Survey', 'numCode': 'Sec03',
        'line': 'Main line', 'station': 'Station 6', 'track': 'UP',
        'kpFrom': '21+000', 'kpTo': '24+000', 'length': '3000',
        'zone': 'Automatic Zone', 'dist': '> 3 m', 'enrReq': 'None',
        'activity': ['Survey'],
        'desc': 'رفع مساحي وتحديد مسار الكابلات',
        'equip': 'جهاز محطة رصد متكاملة، جهاز GNSS، دهان تعليم',
        'workers': '4', 'lookouts': '2', 'timeFrom': '07:00', 'timeTo': '14:00', 'shift': 'Day',
        'ms': 'CL1-ALS-MS-009 rev A', 'ra': 'CL1-ALS-RA-009 rev A',
      },
      bookins: [
        for (var i = 0; i < 4; i++)
          book('b_x4_$i', i - 18, 'Nader Farid', by('Omar Kamal', 'PMA'), workers: '4', from: 7, hours: 6),
      ],
      closure: ClosureRecord(name: 'Nader Farid', role: 'PIC', timestamp: d(-14, 14), result: 'Completed'),
      closedAt: d(-14, 16),
      more: [
        log(d(-14, 14), 'PIC', 'Nader Farid', 'Closure requested'),
        log(d(-14, 16), 'PMA', 'Omar Kamal', 'Closed'),
      ],
    ),
    make(
      id: 'x5', type: PermitType.tap, stage: 'ehs', from: 3, to: 17, status: 'rejected',
      pic: 'Walid Gamal', phone: '0100 000 0003',
      ehsPermits: ['Confined space'],
      fields: {
        'company': 'RME', 'discipline': 'Telecom', 'numCode': 'Sec02',
        'line': 'Main line', 'station': 'Station 5', 'track': 'UP',
        'kpFrom': '16+100', 'kpTo': '17+900', 'length': '1800',
        'zone': 'Automatic Zone', 'dist': '> 3 m', 'enrReq': 'None',
        'activity': ['Cable / FOC laying'],
        'desc': 'سحب كابل ألياف ضوئية 48 شعرة من غرفة التفتيش MH-12 إلى MH-19',
        'equip': 'ونش سحب كابلات، بكرات، جهاز كشف غازات',
        'workers': '10', 'lookouts': '2', 'timeFrom': '08:00', 'timeTo': '16:00', 'shift': 'Day',
        'ms': 'CL1-RME-MS-030 rev A', 'ra': 'CL1-RME-RA-030 rev A',
      },
      rejection: ReasonActionRecord(
          name: 'Hany Nabil', role: 'EHS', timestamp: d(0, 7, 30),
          why: 'يرجى إضافة خطة الإنقاذ من غرف التفتيش وسجل قياس الغازات إلى تقييم المخاطر'),
      more: [
        log(d(0, 7, 30), 'EHS', 'Hany Nabil',
            'Returned: يرجى إضافة خطة الإنقاذ من غرف التفتيش وسجل قياس الغازات إلى تقييم المخاطر'),
      ],
    ),

    // ---- LOT 1, in the buildings
    make(
      id: 'x6', type: PermitType.gwp, stage: 'issued', from: -2, to: 5,
      pic: 'Samy Lotfy', phone: '0100 000 0006',
      number: 'ALS-LT1-EIS04-OPC-GWP-FRM-0003',
      ehsPermits: ['Hot work', 'Work at height'],
      ehsNotes: 'يستمر مراقب الحريق في الموقع 60 دقيقة بعد آخر لحام.',
      fields: {
        'company': 'ALSTOM', 'discipline': 'E&M', 'numCode': 'EIS04',
        'building': 'Station 4 technical building', 'level': 'First', 'room': 'Cable corridor C1',
        'roomOwner': 'ALSTOM',
        'desc': 'لحام دعامات حوامل الكابلات وبارة التأريض',
        'equip': 'ماكينة لحام، صاروخ جلخ، سقالة متحركة، 2 طفاية حريق',
        'workers': '6', 'timeFrom': '08:00', 'timeTo': '17:00', 'shift': 'Day',
        'ms': 'CL1-ALS-MS-017 rev B', 'ra': 'CL1-ALS-RA-017 rev B', 'loto': 'Not required',
      },
    ),
    make(
      id: 'x7', type: PermitType.gwp, stage: 'pm', from: 2, to: 4,
      pic: 'Samy Lotfy', phone: '0100 000 0006',
      ehsPermits: ['Electrical'],
      fields: {
        'company': 'ALSTOM', 'discipline': 'Power', 'numCode': 'SER02',
        'building': 'Signalling equipment room 2', 'level': 'Ground', 'room': 'UPS and battery room',
        'roomOwner': 'ALSTOM',
        'desc': 'تشغيل واختبار وحدة UPS قدرة 40 ك.ف.أ',
        'equip': 'عدد معزولة، جهاز ملتيميتر، مهمات وقاية من الوميض الكهربائي',
        'workers': '3', 'timeFrom': '09:00', 'timeTo': '15:00', 'shift': 'Day',
        'ms': 'CL1-ALS-MS-026 rev A', 'ra': 'CL1-ALS-RA-026 rev A',
        'loto': 'Required', 'lotoNo': 'LOTO-014',
      },
    ),
    make(
      id: 'x8', type: PermitType.gwp, stage: 'issued', from: -4, to: 6, status: 'suspended',
      pic: 'Walid Gamal', phone: '0100 000 0003', ehs: 'Hany Nabil', pmRole: 'PMP', pm: 'Mohamed Adel',
      number: 'ALS-LT1-EIS02-OPC-GWP-FRM-0004',
      ehsPermits: ['Confined space', 'Cold work'],
      fields: {
        'company': 'RME', 'discipline': 'Civil', 'numCode': 'EIS02',
        'building': 'Station 2 technical building', 'level': 'Basement', 'room': 'Cable chamber B1',
        'roomOwner': 'RME',
        'desc': 'سد فتحات دخول الكابلات وعزل غرفة الكابلات ضد المياه',
        'equip': 'جهاز كشف غازات، مروحة تهوية، حامل ثلاثي وونش إنقاذ',
        'workers': '5', 'timeFrom': '08:00', 'timeTo': '16:00', 'shift': 'Day',
        'ms': 'CL1-RME-MS-027 rev A', 'ra': 'CL1-RME-RA-027 rev A', 'loto': 'Not required',
      },
      suspension: ReasonActionRecord(
          name: 'Hany Nabil', role: 'EHS', timestamp: d(-1, 11),
          why: 'قراءة الأكسجين 19.1٪، يلزم التهوية وإعادة القياس'),
      more: [log(d(-1, 11), 'EHS', 'Hany Nabil', 'Suspended: قراءة الأكسجين 19.1٪، يلزم التهوية وإعادة القياس')],
    ),
    make(
      id: 'x9', type: PermitType.swap, stage: 'issued', from: -1, to: 6,
      pic: 'Youssef Ali', phone: '0100 000 0002',
      number: 'ALS-LT1-EIS05-OPC-SWAP-FRM-0001', pmRole: 'PMP', pm: 'Mohamed Adel',
      fields: {
        'host': 'RME', 'company': 'ALSTOM', 'numCode': 'EIS05',
        'building': 'Station 5 technical building', 'room': 'Loading area and corridor',
        'workers': '7',
        'desc': 'توريد وتثبيت 6 كبائن إشارات، وزن الواحدة 320 كجم',
        'timeFrom': '08:00', 'timeTo': '15:00',
        'hazards': ['Lifting', 'Heavy equipment'],
        'cond': [
          {'item': 'الأرضية المرتفعة', 'before': 'مكتملة، وبها خدوش في بلاطتين'},
          {'item': 'باب المدخل', 'before': 'لا يوجد تلف'},
        ],
      },
      host: const HostApprovalInfo(
          keysHandedOver: true, otherInstructions: 'فرش ألواح خشب أبلكاش فوق الأرضية المرتفعة', hostEhs: 'Hany Nabil'),
    ),

    // ---- LOT 2
    make(
      id: 'x10', project: ProjectCode.cl2, type: PermitType.tap, stage: 'issued', from: -5, to: 9,
      pic: 'Bassem Sherif', phone: '0100 000 0011', ehs: 'Laila Hany', pmRole: 'PMP', pm: 'Ehab Wagdy',
      number: 'CL2-TAP-0001', ehsPermits: ['Excavation', 'Lifting'],
      fields: {
        'company': 'CP', 'discipline': 'Civil', 'line': 'Main line', 'station': 'Station 11', 'track': 'UP',
        'kpFrom': '41+250', 'kpTo': '41+600', 'length': '350', 'zone': 'Control Zone', 'dist': '> 3 m',
        'enrReq': 'None', 'activity': ['Foundations', 'Excavation / trench'],
        'desc': 'تنفيذ أساسات برج اللاسلكي والسور الخاص به',
        'equip': 'حفار، مضخة خرسانة، هزاز خرسانة',
        'workers': '16', 'lookouts': '2', 'timeFrom': '07:00', 'timeTo': '17:00', 'shift': 'Day',
        'ms': 'CL2-CP-MS-006 rev A', 'ra': 'CL2-CP-RA-006 rev A',
      },
      bookins: [
        for (var i = 0; i < 5; i++)
          book('b_x10_$i', i - 5, 'Bassem Sherif', by('Ehab Wagdy', 'PMP'), workers: '16', from: 7, hours: 9),
      ],
    ),
    make(
      id: 'x11', project: ProjectCode.cl2, type: PermitType.gwp, stage: 'ehs', from: 1, to: 8,
      pic: 'Tamer Zaki', phone: '0100 000 0012',
      ehsPermits: ['Work at height'],
      fields: {
        'company': 'ALSTOM', 'discipline': 'Telecom',
        'building': 'Station 12 technical building', 'level': 'Ground', 'room': 'Telecom room 0.02',
        'roomOwner': 'ALSTOM', 'desc': 'تركيب كاميرات المراقبة وكابينة الشبكات',
        'equip': 'سلم بمنصة، جهاز اختبار كابلات', 'workers': '4',
        'timeFrom': '08:00', 'timeTo': '16:00', 'shift': 'Day',
        'ms': 'CL2-ALS-MS-003 rev A', 'ra': 'CL2-ALS-RA-003 rev A', 'loto': 'Not required',
      },
    ),

    // ---- LOT 3
    make(
      id: 'x12', project: ProjectCode.cl3, type: PermitType.tap, stage: 'pm', from: 2, to: 6,
      pic: 'George Ramy', phone: '0100 000 0021', ehs: 'Peter Adly',
      ehsPermits: ['Other'], otherEhs: 'اختبارات تشغيل معدات متحركة',
      fields: {
        'company': 'ALSTOM', 'discipline': 'Signalling', 'line': 'Main line', 'station': 'Station 20',
        'track': 'DOWN', 'kpFrom': '73+000', 'kpTo': '73+400', 'length': '400', 'zone': 'Control Zone',
        'dist': '> 3 m', 'enrReq': 'None', 'activity': ['Tests'],
        'desc': 'اختبارات مطابقة ماكينات التحويلات من P1 إلى P4',
        'equip': 'حقيبة اختبار، أجهزة لاسلكي', 'workers': '5', 'lookouts': '2',
        'timeFrom': '09:00', 'timeTo': '15:00', 'shift': 'Day',
        'ms': 'CL3-ALS-MS-011 rev A', 'ra': 'CL3-ALS-RA-011 rev A',
      },
    ),
    make(
      id: 'x13', project: ProjectCode.cl3, type: PermitType.gwp, stage: 'issued', from: -6, to: -1, status: 'closing',
      pic: 'George Ramy', phone: '0100 000 0021', ehs: 'Peter Adly',
      number: 'CL3-GWP-0001', ehsPermits: ['Cold work'],
      fields: {
        'company': 'ALSTOM', 'discipline': 'Signalling',
        'building': 'Station 20 technical building', 'level': 'Ground', 'room': 'Relay room',
        'roomOwner': 'RME', 'desc': 'توصيل أطراف الكابلات وترقيمها في 4 كبائن',
        'equip': 'عدد يدوية، طابعة ملصقات', 'workers': '4',
        'timeFrom': '08:00', 'timeTo': '16:00', 'shift': 'Day',
        'ms': 'CL3-ALS-MS-008 rev A', 'ra': 'CL3-ALS-RA-008 rev A', 'loto': 'Not required',
      },
      closure: ClosureRecord(name: 'George Ramy', role: 'PIC', timestamp: d(-1, 15), result: 'Completed'),
      more: [log(d(-1, 15), 'PIC', 'George Ramy', 'Closure requested')],
    ),

    // ---- B10
    make(
      id: 'x14', project: ProjectCode.b10, type: PermitType.gwp, stage: 'issued', from: -2, to: 8,
      pic: 'Victor Nader', phone: '0100 000 0031', ehs: 'Islam Magdy',
      number: 'B10-GWP-0001', ehsPermits: ['Excavation'],
      fields: {
        'company': 'ALSTOM', 'discipline': 'Civil',
        'building': 'Depot building', 'level': 'Ground', 'room': 'Yard, north side',
        'roomOwner': 'ALSTOM', 'desc': 'حفر خندق وتنفيذ مواسير الكابلات من الورشة إلى أول غرفة تفتيش',
        'equip': 'حفار صغير، جهاز كشف كابلات، حواجز', 'workers': '8',
        'timeFrom': '07:00', 'timeTo': '16:00', 'shift': 'Day',
        'ms': 'B10-ALS-MS-002 rev A', 'ra': 'B10-ALS-RA-002 rev A', 'loto': 'Not required',
      },
    ),
    make(
      id: 'x15', project: ProjectCode.b10, type: PermitType.swap, stage: 'ehs', from: 3, to: 7,
      pic: 'Victor Nader', phone: '0100 000 0031',
      fields: {
        'host': 'RME & CP', 'company': 'ALSTOM',
        'building': 'Depot building', 'room': 'Roof', 'workers': '4',
        'desc': 'تركيب 2 هوائي GPS والكابلات الخاصة بهما فوق السطح',
        'timeFrom': '08:00', 'timeTo': '14:00', 'hazards': ['Working at height', 'Hand & power tools'],
        'cond': [
          {'item': 'عزل السطح', 'before': 'لا يوجد تلف'},
        ],
      },
    ),
  ];
}
