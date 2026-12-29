import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/i18n/tr.dart';
import '../../core/i18n/tr_widgets.dart';
import '../../core/config/ptw_config.dart';
import '../../core/services/image_compressor.dart';
import '../../core/utils/kp_parser.dart';
import '../../domain/ptw_engine.dart';
import '../../state/ptw_controller.dart';
import '../../theme/alstom_brand_theme.dart';
import '../widgets/photo_dialog.dart';
import '../widgets/alstom_widgets.dart';
import '../widgets/signed_action_helper.dart';

class NewRequestScreen extends ConsumerStatefulWidget {
  const NewRequestScreen({super.key});

  @override
  ConsumerState<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends ConsumerState<NewRequestScreen> {
  final _scrollController = ScrollController();
  String? _loadedEditingId;
  String? _loadedDraftKey;
  PermitType? _loadedType;
  ProjectCode? _loadedProject;
  String _continuedFrom = '';

  // Common controllers & field state
  final Map<String, TextEditingController> _tc = {};
  String _kind = 'New permit';
  String _company = '';
  String _workFor = '';
  String _track = '';
  String _zone = '';
  String _dist = '';
  String _shift = '';
  String _enrReq = '';
  String _loto = '';
  String _swapYN = 'No';
  String _roomOwner = '';
  String _hostOwner = '';
  bool _workersList = false;

  final Set<int> _workDays = {6, 7, 1, 2, 3, 4};
  final Set<String> _excludedDates = {};
  final Set<String> _activities = {};
  final Set<String> _hazards = {};
  final _otherEhsPermit = TextEditingController();
  final Set<String> _ehsPermitsChecked = {};
  final List<String> _workersPhotos = [];
  final Map<String, List<String>> _ehsPhotos = {};

  // SWAP Part 3: 3 condition rows
  final List<TextEditingController> _condItem =
      List.generate(3, (_) => TextEditingController());
  final List<TextEditingController> _condBefore =
      List.generate(3, (_) => TextEditingController());
  final List<String?> _condPhoto = List.filled(3, null);

  final Set<String> _errors = {};

  TextEditingController _ctrl(String key, [String initial = '']) {
    return _tc.putIfAbsent(key, () => TextEditingController(text: initial));
  }

  @override
  void dispose() {
    _scrollController.dispose();
    for (final c in _tc.values) {
      c.dispose();
    }
    _otherEhsPermit.dispose();
    for (final c in _condItem) {
      c.dispose();
    }
    for (final c in _condBefore) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncInitialValues(PtwState state) {
    final editing = state.editingPermit;
    final activeType = editing?.type ?? state.draftTemplateType ?? state.newType;
    final changed = _loadedEditingId != editing?.id ||
        _loadedDraftKey != state.draftTemplateKey ||
        _loadedType != activeType ||
        _loadedProject != state.project;

    if (!changed) return;
    _loadedEditingId = editing?.id;
    _loadedDraftKey = state.draftTemplateKey;
    _loadedType = activeType;
    _loadedProject = state.project;
    _errors.clear();

    for (final c in _tc.values) {
      c.clear();
    }
    _otherEhsPermit.clear();
    _ehsPermitsChecked.clear();
    _workersPhotos.clear();
    _ehsPhotos.clear();
    _activities.clear();
    _hazards.clear();
    _workDays
      ..clear()
      ..addAll(const [6, 7, 1, 2, 3, 4]);
    _excludedDates.clear();
    for (var i = 0; i < 3; i++) {
      _condItem[i].clear();
      _condBefore[i].clear();
      _condPhoto[i] = null;
    }

    // The field controllers outlive a change of type or project: set their
    // text, since `_ctrl` uses its initial value only the first time.
    void fill(String key, String value) => _ctrl(key).text = value;

    final f = editing?.fields ?? state.draftTemplateFields ?? <String, dynamic>{};
    final today = PtwFormatters.isoDate();
    _continuedFrom = (f['continuedFrom'] ?? '').toString();

    _kind = (f['kind'] ?? 'New permit').toString();
    _company = (f['company'] ?? '').toString();
    _workFor = (f['workFor'] ?? '').toString();
    _track = (f['track'] ?? '').toString();
    _zone = (f['zone'] ?? '').toString();
    _dist = (f['dist'] ?? '').toString();
    _shift = (f['shift'] ?? '').toString();
    _enrReq = (f['enrReq'] ?? '').toString();
    _loto = (f['loto'] ?? '').toString();
    _swapYN = (f['swapYN'] ?? 'No').toString();
    _roomOwner = (f['roomOwner'] ?? '').toString();
    _hostOwner = (f['host'] ?? '').toString();
    _workersList = f['workersList'] == true;
    _workersPhotos.addAll(PtwEngine.workersPhotos(f));
    _ehsPhotos.addAll(PtwEngine.ehsPhotos(f));

    fill('prevNo', (f['prevNo'] ?? '').toString());
    fill('reqDate', (f['reqDate'] ?? today).toString());
    fill('subName', (f['subName'] ?? '').toString());
    fill('discipline', (f['discipline'] ?? '').toString());
    // The PIC makes the request.
    final (picName, picPhone) = PtwEngine.splitPic(f);
    final me = state.role == PtwRole.pic ? state.currentUserName : '';
    fill('pic', picName.isNotEmpty ? picName : me);
    // A new request starts with the phone this PIC used last.
    fill(
      'picPhone',
      picName.isNotEmpty
          ? picPhone
          : (state.permits.where((p) =>
                      me.isNotEmpty &&
                      p.type != PermitType.enr &&
                      PtwEngine.splitPic(p.fields).$1 == me).toList()
                    ..sort((a, b) => b.updated.compareTo(a.updated)))
                  .map((p) => PtwEngine.splitPic(p.fields).$2)
                  .where((x) => x.isNotEmpty)
                  .firstOrNull ??
              '',
    );
    fill('workers', (f['workers'] ?? '').toString());
    fill('lookouts', (f['lookouts'] ?? '').toString());
    fill('line', (f['line'] ?? '').toString());
    fill('station', (f['station'] ?? '').toString());
    fill('kpFrom', (f['kpFrom'] ?? '').toString());
    fill('kpTo', (f['kpTo'] ?? '').toString());
    fill('length', (f['length'] ?? '').toString());
    fill('zone_o', (f['zone_o'] ?? '').toString());
    fill('activity_o', (f['activity_o'] ?? '').toString());
    fill('hazards_o', (f['hazards_o'] ?? '').toString());
    fill('roomOwner_o', (f['roomOwner_o'] ?? '').toString());
    fill('host_o', (f['host_o'] ?? '').toString());
    fill('desc', (f['desc'] ?? '').toString());
    fill('equip', (f['equip'] ?? '').toString());
    fill('dateFrom', (f['dateFrom'] ?? today).toString());
    fill('dateTo', (f['dateTo'] ?? today).toString());
    fill('timeFrom', (f['timeFrom'] ?? '').toString());
    fill('timeTo', (f['timeTo'] ?? '').toString());
    fill('ms', (f['ms'] ?? '').toString());
    fill('ra', (f['ra'] ?? '').toString());
    fill('lotoNo', (f['lotoNo'] ?? '').toString());
    fill('swap', (f['swap'] ?? '').toString());
    fill('emergency', (f['emergency'] ?? '').toString());
    fill('building', (f['building'] ?? '').toString());
    fill('numCode', (f['numCode'] ?? '').toString());
    fill('level', (f['level'] ?? '').toString());
    fill('room', (f['room'] ?? '').toString());
    fill('link', (f['link'] ?? '').toString());

    if (f['workDays'] is List && (f['workDays'] as List).isNotEmpty) {
      _workDays
        ..clear()
        ..addAll(
          (f['workDays'] as List)
              .map((e) => int.tryParse(e.toString()))
              .whereType<int>(),
        );
    }
    if (f['excludedDates'] is List) {
      _excludedDates.addAll(
        (f['excludedDates'] as List).map((e) => e.toString()),
      );
    }
    if (f['activity'] is List) {
      _activities.addAll((f['activity'] as List).map((e) => e.toString()));
    }
    if (f['hazards'] is List) {
      _hazards.addAll((f['hazards'] as List).map((e) => e.toString()));
    }
    if (f['ehsP'] is Map) {
      for (final e in (f['ehsP'] as Map).entries) {
        final k = e.key.toString();
        _ehsPermitsChecked.add(k);
        if (k == 'Other') _otherEhsPermit.text = (e.value ?? '').toString();
      }
    }
    if (f['cond'] is List) {
      final list = f['cond'] as List;
      for (var i = 0; i < 3 && i < list.length; i++) {
        if (list[i] is Map) {
          final m = list[i] as Map;
          _condItem[i].text = (m['item'] ?? '').toString();
          _condBefore[i].text = (m['before'] ?? '').toString();
          _condPhoto[i] = m['bph'] as String?;
        }
      }
    }
  }

  void _recalcLength() {
    final a = PtwFormatters.parseKpMetersOrNull(_ctrl('kpFrom').text);
    final b = PtwFormatters.parseKpMetersOrNull(_ctrl('kpTo').text);
    if (a != null && b != null) {
      _ctrl('length').text = '${(b - a).abs().round()}';
    }
  }

  Future<void> _pickDate(String key) async {
    var first = DateTime(2024);
    var last = DateTime(2032);
    if (key == 'dateTo') {
      final fromUtc = PtwEngine.parseIsoUtc(_ctrl('dateFrom').text);
      if (fromUtc != null) {
        first = DateTime(fromUtc.year, fromUtc.month, fromUtc.day);
        last = first.add(const Duration(days: PtwEngine.maxPermitDays));
      }
    }
    var cur = DateTime.tryParse(_ctrl(key).text) ?? DateTime.now();
    if (cur.isBefore(first)) cur = first;
    if (cur.isAfter(last)) cur = last;

    final picked = await showDatePicker(
      context: context,
      initialDate: cur,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) {
      setState(() {
        _ctrl(key).text = PtwFormatters.isoDate(picked);
        _errors.remove(key);
        if (key == 'dateFrom') {
          final curTo = DateTime.tryParse(_ctrl('dateTo').text);
          final maxTo = picked.add(const Duration(days: PtwEngine.maxPermitDays));
          if (curTo == null || curTo.isBefore(picked)) {
            _ctrl('dateTo').text = PtwFormatters.isoDate(picked);
          } else if (curTo.isAfter(maxTo)) {
            _ctrl('dateTo').text = PtwFormatters.isoDate(maxTo);
          }
          _errors.remove('dateTo');
        }
      });
    }
  }

  Future<void> _pickTime(String key) async {
    final parts = _ctrl(key).text.split(':');
    final initial = parts.length == 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 8,
            minute: int.tryParse(parts[1]) ?? 0,
          )
        : const TimeOfDay(hour: 8, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      setState(() {
        _ctrl(key).text =
            '${PtwFormatters.pad2(picked.hour)}:${PtwFormatters.pad2(picked.minute)}';
      });
    }
  }

  Future<void> _pickCondPhoto(int idx) async {
    final encoded = await _pickPhoto();
    if (encoded != null && mounted) {
      setState(() => _condPhoto[idx] = encoded);
    }
  }

  Future<String?> _pickPhoto({double maxSide = 900}) async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery / files'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take photo with camera'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (src == null) return null;
    return PtwImageHelper.pickAndEncodeImage(source: src, maxSide: maxSide);
  }

  /// Photos of a document: add (camera or files), see, remove.
  Widget _photoStrip(List<String> photos, int max, {VoidCallback? onAdded}) {
    return Wrap(
      spacing: AlstomSpacing.sm,
      runSpacing: AlstomSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (i, photo) in photos.indexed)
          InputChip(
            avatar: const Icon(Icons.image_outlined, size: 18),
            label: Text('Photo ${i + 1}'),
            tooltip: tr('Open photo'),
            onPressed: () => showPhotoDialog(context, photo),
            deleteButtonTooltipMessage: tr('Remove photo'),
            onDeleted: () => setState(() => photos.removeAt(i)),
          ),
        if (photos.length < max) _uploadButton(photos, onAdded: onAdded),
      ],
    );
  }

  Widget _uploadButton(List<String> photos, {VoidCallback? onAdded}) {
    return OutlinedButton.icon(
      onPressed: () async {
        final photo = await _pickPhoto(maxSide: PtwImageHelper.documentSide);
        if (photo == null || !mounted) return;
        setState(() {
          photos.add(photo);
          onAdded?.call();
        });
      },
      icon: const Icon(Icons.upload_outlined, size: 18),
      label: Text(photos.isEmpty ? 'Upload' : 'Upload another'),
    );
  }

  Widget _buildWorkersPhotos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Workers list – photos (up to ${PtwEngine.maxWorkersPhotos})',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 6),
        _photoStrip(
          _workersPhotos,
          PtwEngine.maxWorkersPhotos,
          onAdded: () => _workersList = true,
        ),
      ],
    );
  }

  Map<String, dynamic>? _validateAndBuildFields(PermitType type) {
    final errs = <String>{};
    String v(String k) => _ctrl(k).text.trim();

    if (_company.isEmpty) errs.add('company');
    if (_company == 'Subcontractor') {
      if (v('subName').isEmpty) errs.add('subName');
      if (_workFor.isEmpty) errs.add('workFor');
    }
    if (v('reqDate').isEmpty) errs.add('reqDate');
    if (v('pic').isEmpty) errs.add('pic');
    if (v('picPhone').isEmpty) errs.add('picPhone');
    if (v('timeFrom').isEmpty) errs.add('timeFrom');
    if (v('timeTo').isEmpty) errs.add('timeTo');
    if (v('workers').isEmpty) errs.add('workers');
    if (v('desc').isEmpty) errs.add('desc');
    if (v('dateFrom').isEmpty) errs.add('dateFrom');
    if (v('dateTo').isEmpty) errs.add('dateTo');
    if (v('emergency').isEmpty) errs.add('emergency');

    final project = ref.read(ptwControllerProvider).project;
    final asksCode = PtwEngine.asksNumberCode(project, type);
    final numCode = PtwEngine.numberCode(type, v('numCode'));
    if (asksCode && numCode == null) errs.add('numCode');

    if (type == PermitType.tap) {
      if (_kind.isEmpty) errs.add('kind');
      if (_kind == 'Permit to Resume' && v('prevNo').isEmpty) errs.add('prevNo');
      if (v('lookouts').isEmpty) errs.add('lookouts');
      if (v('line').isEmpty) errs.add('line');
      if (_track.isEmpty) errs.add('track');
      if (v('kpFrom').isEmpty) errs.add('kpFrom');
      if (v('kpTo').isEmpty) errs.add('kpTo');
      if (_zone.isEmpty) errs.add('zone');
      if (_zone == 'Other' && v('zone_o').isEmpty) errs.add('zone_o');
      if (_dist.isEmpty) errs.add('dist');
      if (_activities.isEmpty) errs.add('activity');
      if (_activities.contains('Other') && v('activity_o').isEmpty) {
        errs.add('activity_o');
      }
      if (_shift.isEmpty) errs.add('shift');
      if (_enrReq.isEmpty) errs.add('enrReq');
      if (v('ms').isEmpty) errs.add('ms');
      if (v('ra').isEmpty) errs.add('ra');
      if (_swapYN == 'Yes' && v('swap').isEmpty) errs.add('swap');
    } else if (type == PermitType.gwp) {
      if (v('building').isEmpty) errs.add('building');
      if (v('room').isEmpty) errs.add('room');
      if (_roomOwner.isEmpty) errs.add('roomOwner');
      if (_roomOwner == 'Other' && v('roomOwner_o').isEmpty) {
        errs.add('roomOwner_o');
      }
      if (_shift.isEmpty) errs.add('shift');
      if (v('ms').isEmpty) errs.add('ms');
      if (v('ra').isEmpty) errs.add('ra');
      if (_loto.isEmpty) errs.add('loto');
      if (_loto == 'Required' && v('lotoNo').isEmpty) errs.add('lotoNo');
      if (_swapYN == 'Yes' && v('swap').isEmpty) errs.add('swap');
    } else if (type == PermitType.swap) {
      if (_hostOwner.isEmpty) errs.add('host');
      if (_hostOwner == 'Other' && v('host_o').isEmpty) errs.add('host_o');
      if (v('building').isEmpty) errs.add('building');
      if (v('room').isEmpty) errs.add('room');
      if (_hazards.contains('Other') && v('hazards_o').isEmpty) {
        errs.add('hazards_o');
      }
    }

    // A selected EHS permit needs its photo ("Other": also which one).
    for (final k in _ehsPermitsChecked) {
      if ((_ehsPhotos[k] ?? const []).isEmpty ||
          (k == 'Other' && _otherEhsPermit.text.trim().isEmpty)) {
        errs.add('ehsP');
      }
    }

    setState(() => _errors
      ..clear()
      ..addAll(errs));

    if (errs.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fill all required fields marked *')),
      );
      return null;
    }

    final timeErr = PtwEngine.validateDailyTime(
        {'timeFrom': v('timeFrom'), 'timeTo': v('timeTo')});
    final phoneOk = PtwEngine.isPhone(v('picPhone'));
    if (timeErr != null || !phoneOk) {
      setState(() {
        if (timeErr != null) _errors.add('timeTo');
        if (!phoneOk) _errors.add('picPhone');
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(timeErr ??
              'PIC phone: write the number only, like 0100 000 0001'),
        ),
      );
      return null;
    }

    if (type == PermitType.tap) {
      final kpErr = PtwEngine.validateKps(
          type, {'kpFrom': v('kpFrom'), 'kpTo': v('kpTo')});
      if (kpErr != null) {
        setState(() {
          for (final k in const ['kpFrom', 'kpTo']) {
            if (PtwFormatters.parseKpMetersOrNull(v(k)) == null) _errors.add(k);
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(kpErr)),
        );
        return null;
      }
    }

    final rangeErr = PtwEngine.validatePermitDateRange(v('dateFrom'), v('dateTo'));
    if (rangeErr != null) {
      setState(() => _errors.add('dateTo'));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(rangeErr)),
      );
      return null;
    }

    if (type == PermitType.tap && _enrReq.isNotEmpty && _enrReq != 'None') {
      final workDates = PtwEngine.computeScheduledWorkDates(
        v('dateFrom'),
        v('dateTo'),
        _workDays.toList(),
        _excludedDates.toList(),
      );
      if (workDates.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Select at least one working day within the permit dates'),
          ),
        );
        return null;
      }
    }

    final ehsP = <String, String>{};
    for (final k in _ehsPermitsChecked) {
      ehsP[k] = k == 'Other' ? _otherEhsPermit.text.trim() : '';
    }

    final fields = <String, dynamic>{
      'company': _company,
      if (_company == 'Subcontractor') 'subName': v('subName'),
      if (_company == 'Subcontractor') 'workFor': _workFor,
      'reqDate': v('reqDate'),
      'pic': v('pic'),
      'picPhone': v('picPhone'),
      'workers': v('workers'),
      'desc': v('desc'),
      'dateFrom': v('dateFrom'),
      'dateTo': v('dateTo'),
      'timeFrom': v('timeFrom'),
      'timeTo': v('timeTo'),
      'emergency': v('emergency'),
      if (asksCode) 'numCode': numCode,
      if (_workersPhotos.isNotEmpty) 'workersPhotos': [..._workersPhotos],
    };
    final ehsPhotos = {
      for (final k in _ehsPermitsChecked)
        if ((_ehsPhotos[k] ?? const []).isNotEmpty) k: [..._ehsPhotos[k]!],
    };

    if (type == PermitType.tap) {
      fields.addAll({
        'kind': _kind,
        if (_kind == 'Permit to Resume') 'prevNo': v('prevNo'),
        'discipline': v('discipline'),
        // Same person, own box on the form.
        'requester': PtwEngine.picLabel(
            {'pic': v('pic'), 'picPhone': v('picPhone')}),
        'lookouts': v('lookouts'),
        'line': v('line'),
        if (v('station').isNotEmpty) 'station': v('station'),
        'track': _track,
        'kpFrom': v('kpFrom'),
        'kpTo': v('kpTo'),
        if (v('length').isNotEmpty) 'length': v('length'),
        'zone': _zone,
        if (_zone == 'Other') 'zone_o': v('zone_o'),
        'dist': _dist,
        'activity': _activities.toList(),
        if (_activities.contains('Other')) 'activity_o': v('activity_o'),
        if (v('equip').isNotEmpty) 'equip': v('equip'),
        'shift': _shift,
        'enrReq': _enrReq,
        if (_enrReq.isNotEmpty && _enrReq != 'None') ...{
          'workDays': (_workDays.toList()..sort()),
          if (_excludedDates.isNotEmpty) 'excludedDates': _excludedDates.toList(),
        },
        'ms': v('ms'),
        'ra': v('ra'),
        'workersList': _workersList,
        'ehsP': ehsP,
        if (ehsPhotos.isNotEmpty) 'ehsPhotos': ehsPhotos,
        'swapYN': _swapYN,
        if (_swapYN == 'Yes') 'swap': v('swap'),
      });
    } else if (type == PermitType.gwp) {
      fields.addAll({
        'discipline': v('discipline'),
        // Same person, own box on the form.
        'requester': PtwEngine.picLabel(
            {'pic': v('pic'), 'picPhone': v('picPhone')}),
        'building': v('building'),
        if (v('level').isNotEmpty) 'level': v('level'),
        'room': v('room'),
        'roomOwner': _roomOwner,
        if (_roomOwner == 'Other') 'roomOwner_o': v('roomOwner_o'),
        if (v('equip').isNotEmpty) 'equip': v('equip'),
        'shift': _shift,
        'ms': v('ms'),
        'ra': v('ra'),
        'workersList': _workersList,
        'ehsP': ehsP,
        if (ehsPhotos.isNotEmpty) 'ehsPhotos': ehsPhotos,
        'loto': _loto,
        if (_loto == 'Required') 'lotoNo': v('lotoNo'),
        'swapYN': _swapYN,
        if (_swapYN == 'Yes') 'swap': v('swap'),
      });
    } else if (type == PermitType.swap) {
      final cond = <Map<String, dynamic>>[];
      for (var i = 0; i < 3; i++) {
        final item = _condItem[i].text.trim();
        final before = _condBefore[i].text.trim();
        final bph = _condPhoto[i];
        if (item.isNotEmpty || before.isNotEmpty || bph != null) {
          cond.add({
            'item': item,
            'before': before,
            if (bph != null) 'bph': bph,
          });
        }
      }
      fields.addAll({
        if (v('link').isNotEmpty) 'link': v('link'),
        'host': _hostOwner,
        if (_hostOwner == 'Other') 'host_o': v('host_o'),
        'building': v('building'),
        'room': v('room'),
        'hazards': _hazards.toList(),
        if (_hazards.contains('Other')) 'hazards_o': v('hazards_o'),
        'cond': cond,
      });
    }

    return fields;
  }

  Future<void> _submit(PtwState state) async {
    if (state.role != PtwRole.pic) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only the PIC can submit. Switch "Acting as" to PIC.'),
        ),
      );
      return;
    }
    final editing = state.editingPermit;
    final type = editing?.type ?? state.newType;
    final fields = _validateAndBuildFields(type);
    if (fields == null) return;

    final action = editing != null ? 'resubmit' : 'submit';
    final sign = await ensureSignedForAction(
      context: context,
      ref: ref,
      action: action,
    );
    if (sign == null) return;

    final ctrl = ref.read(ptwControllerProvider.notifier);
    if (editing != null) {
      await ctrl.resubmitEdited(
        existing: editing,
        updatedFields: fields,
        sign: sign,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request revised and resubmitted to EHS')),
        );
      }
    } else {
      await ctrl.submitNew(type: type, fields: fields, sign: sign);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request sent to EHS')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ptwControllerProvider);
    _syncInitialValues(state);

    final ctrl = ref.read(ptwControllerProvider.notifier);
    final proj = kProjects[state.project]!;
    final editing = state.editingPermit;
    final activeType = editing?.type ?? state.newType;
    final tt = Theme.of(context).textTheme;

    final lenWarn = activeType == PermitType.tap
        ? PtwEngine.slackness30LengthWarning({
            'enrReq': _enrReq,
            'length': _ctrl('length').text,
            'kpFrom': _ctrl('kpFrom').text,
            'kpTo': _ctrl('kpTo').text,
          })
        : null;

    final issuedTapOrGwp = state.projectPermits
        .where((p) =>
            p.number != null &&
            (p.type == PermitType.tap || p.type == PermitType.gwp))
        .map((p) => p.number!)
        .toList();

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.all(AlstomSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AlstomGradientBar(),
              const SizedBox(height: AlstomSpacing.sm),
              Text(
                editing != null
                    ? 'Revise & Resubmit · ${editing.displayLabel}'
                    : 'New request · ${proj.name}',
                style: tt.displaySmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Same fields and choices as the paper form ${formCode(proj.code, activeType)}. '
                'You request it as the PIC. It goes to EHS${activeType == PermitType.swap ? ', then the Host' : ''}, '
                'then ${activeType == PermitType.swap ? "the Host's Permit Manager" : "the Permit Manager of the executing company"}.',
                style: tt.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (_continuedFrom.isNotEmpty && editing == null) ...[
                const SizedBox(height: AlstomSpacing.md),
                AlstomBanner(
                  tone: AlstomBannerTone.info,
                  child: Text(
                    'Continuing work from $_continuedFrom (new permit number; max duration 30 days).',
                  ),
                ),
              ],
              if (editing?.rejection != null) ...[
                const SizedBox(height: AlstomSpacing.md),
                AlstomBanner(
                  tone: AlstomBannerTone.error,
                  child: Text(
                    'Returned by ${PtwRole.fromCode(editing!.rejection!.role).label} '
                    '${editing.rejection!.name}: ${editing.rejection!.why}',
                  ),
                ),
              ],
              if (editing == null) ...[
                const SizedBox(height: AlstomSpacing.lg),
                _buildTypePicker(activeType, ctrl),
              ],
              const SizedBox(height: AlstomSpacing.lg),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AlstomSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (activeType == PermitType.tap) ...[
                        _segmentedRadio(
                          label: 'Permit *',
                          keyName: 'kind',
                          options: const ['New permit', 'Permit to Resume'],
                          value: _kind,
                          onChanged: (val) => setState(() => _kind = val),
                        ),
                        if (_kind == 'Permit to Resume') ...[
                          const SizedBox(height: AlstomSpacing.md),
                          _textField('Previous permit No. *', 'prevNo'),
                        ],
                        const SizedBox(height: AlstomSpacing.md),
                      ],
                      if (activeType == PermitType.swap) ...[
                        _autocompleteField(
                          label: 'TAP / GWP No.',
                          keyName: 'link',
                          suggestions: issuedTapOrGwp,
                        ),
                        const SizedBox(height: AlstomSpacing.md),
                        _dateField('Date *', 'reqDate'),
                        const SizedBox(height: AlstomSpacing.md),
                        _segmentedRadio(
                          label: 'HOST (owner) *',
                          keyName: 'host',
                          options: proj.ownerOptions,
                          value: _hostOwner,
                          onChanged: (v) => setState(() => _hostOwner = v),
                        ),
                        if (_hostOwner == 'Other') ...[
                          const SizedBox(height: AlstomSpacing.sm),
                          _textField('Other Host *', 'host_o'),
                        ],
                        const SizedBox(height: AlstomSpacing.md),
                      ],
                      _partBanner(
                        activeType == PermitType.swap
                            ? 'PART 1 · GUEST REQUEST'
                            : 'PART 1 · REQUEST',
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      _segmentedRadio(
                        label: activeType == PermitType.swap
                            ? 'GUEST *'
                            : 'Company *',
                        keyName: 'company',
                        options: proj.companyOptions,
                        value: _company,
                        onChanged: (v) => setState(() => _company = v),
                      ),
                      if (_company == 'Subcontractor') ...[
                        const SizedBox(height: AlstomSpacing.md),
                        _textField('Subcontractor name *', 'subName'),
                        const SizedBox(height: AlstomSpacing.md),
                        _segmentedRadio(
                          label: 'Subcontractor works for *',
                          keyName: 'workFor',
                          options: proj.workForOptions,
                          value: _workFor,
                          onChanged: (v) => setState(() => _workFor = v),
                          hint:
                              'Decides which Permit Manager issues it (not printed on the form).',
                        ),
                      ],
                      if (activeType != PermitType.swap) ...[
                        const SizedBox(height: AlstomSpacing.md),
                        _autocompleteField(
                          label: 'Discipline',
                          keyName: 'discipline',
                          suggestions: kDisciplines,
                        ),
                        const SizedBox(height: AlstomSpacing.md),
                        _dateField('Date *', 'reqDate'),
                      ],
                      const SizedBox(height: AlstomSpacing.md),
                      _responsiveTwoCol(
                        _textField(
                          activeType == PermitType.swap
                              ? 'Guest PIC name *'
                              : 'PIC name *',
                          'pic',
                        ),
                        _textField(
                          'PIC phone *',
                          'picPhone',
                          keyboardType: TextInputType.phone,
                        ),
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      _responsiveTwoCol(
                        _textField(
                          'No. of workers *',
                          'workers',
                          keyboardType: TextInputType.number,
                        ),
                        activeType == PermitType.tap
                            ? _textField(
                                'No. of lookouts *',
                                'lookouts',
                                keyboardType: TextInputType.number,
                              )
                            : (activeType == PermitType.swap
                                ? _textField('Emergency phone *', 'emergency')
                                : const SizedBox.shrink()),
                      ),
                      if (activeType == PermitType.tap) ...[
                        const SizedBox(height: AlstomSpacing.lg),
                        _subBanner('Location'),
                        const SizedBox(height: AlstomSpacing.md),
                        ..._numberCodeField(state.project, activeType),
                        _responsiveTwoCol(
                          _textField('Line / section *', 'line'),
                          _textField('Station', 'station'),
                        ),
                        const SizedBox(height: AlstomSpacing.md),
                        _segmentedRadio(
                          label: 'Track *',
                          keyName: 'track',
                          options: const ['UP', 'DOWN', 'Both'],
                          value: _track,
                          onChanged: (v) => setState(() => _track = v),
                        ),
                        const SizedBox(height: AlstomSpacing.md),
                        _responsiveThreeCol(
                          _textField(
                            'From KP (e.g. 12+300) *',
                            'kpFrom',
                            onChanged: (_) => setState(_recalcLength),
                          ),
                          _textField(
                            'To KP *',
                            'kpTo',
                            onChanged: (_) => setState(_recalcLength),
                          ),
                          _textField(
                            'Length (m)',
                            'length',
                            keyboardType: TextInputType.number,
                            hint: 'Calculated from KPs (e.g. 12 to 14 = 2000 m).',
                          ),
                        ),
                        const SizedBox(height: AlstomSpacing.md),
                        _segmentedRadio(
                          label: 'Zone *',
                          keyName: 'zone',
                          options: kZones,
                          value: _zone,
                          onChanged: (v) => setState(() => _zone = v),
                        ),
                        if (_zone == 'Other') ...[
                          const SizedBox(height: AlstomSpacing.sm),
                          _textField('Other Zone *', 'zone_o'),
                        ],
                        const SizedBox(height: AlstomSpacing.md),
                        _segmentedRadio(
                          label: 'Distance d from the track *',
                          keyName: 'dist',
                          options: kDistanceLabels.keys.toList(),
                          optionLabels: kDistanceLabels,
                          value: _dist,
                          onChanged: (v) => setState(() {
                            _dist = v;
                            _enrReq = PtwEngine.enrRequirementForDistance(v);
                            _errors.remove('enrReq');
                          }),
                        ),
                        const SizedBox(height: AlstomSpacing.lg),
                        _subBanner('Work'),
                        const SizedBox(height: AlstomSpacing.md),
                        _checkboxGroup(
                          label: 'Activity *',
                          keyName: 'activity',
                          options: kTapActivities,
                          selected: _activities,
                        ),
                        if (_activities.contains('Other')) ...[
                          const SizedBox(height: AlstomSpacing.sm),
                          _textField('Other activity *', 'activity_o'),
                        ],
                      ] else ...[
                        const SizedBox(height: AlstomSpacing.md),
                        ..._numberCodeField(state.project, activeType),
                        _responsiveTwoCol(
                          _textField(
                            activeType == PermitType.swap
                                ? 'Building / location *'
                                : 'Building *',
                            'building',
                          ),
                          _textField(
                            activeType == PermitType.swap
                                ? 'Room name / No. (or KP) *'
                                : 'Room name / No. *',
                            'room',
                          ),
                        ),
                        if (activeType == PermitType.gwp) ...[
                          const SizedBox(height: AlstomSpacing.md),
                          _textField('Level', 'level'),
                          const SizedBox(height: AlstomSpacing.md),
                          _segmentedRadio(
                            label: 'Room owner *',
                            keyName: 'roomOwner',
                            options: proj.ownerOptions,
                            value: _roomOwner,
                            onChanged: (v) => setState(() => _roomOwner = v),
                          ),
                          if (_roomOwner == 'Other') ...[
                            const SizedBox(height: AlstomSpacing.sm),
                            _textField('Other room owner *', 'roomOwner_o'),
                          ],
                        ],
                      ],
                      const SizedBox(height: AlstomSpacing.md),
                      _textField(
                        activeType == PermitType.swap
                            ? 'Description of the work (tools and method) *'
                            : 'Description of the work *',
                        'desc',
                        maxLines: 3,
                      ),
                      if (activeType != PermitType.swap) ...[
                        const SizedBox(height: AlstomSpacing.md),
                        _textField('Equipment & tools', 'equip'),
                      ],
                      const SizedBox(height: AlstomSpacing.md),
                      _responsiveTwoCol(
                        _dateField('Date from *', 'dateFrom'),
                        _dateField('Date to * (max 30 days)', 'dateTo'),
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      _responsiveTwoCol(
                        _timeField(
                          'Daily time from *',
                          'timeFrom',
                        ),
                        _timeField(
                          'Daily time to *',
                          'timeTo',
                        ),
                      ),
                      if (activeType != PermitType.swap) ...[
                        const SizedBox(height: AlstomSpacing.md),
                        _segmentedRadio(
                          label: 'Shift *',
                          keyName: 'shift',
                          options: const ['Day', 'Night'],
                          value: _shift,
                          onChanged: (v) => setState(() => _shift = v),
                        ),
                      ],
                      if (activeType == PermitType.tap) ...[
                        const SizedBox(height: AlstomSpacing.lg),
                        _subBanner('ENR requirement according to distance d'),
                        const SizedBox(height: AlstomSpacing.md),
                        _segmentedRadio(
                          label: 'ENR requirement *',
                          keyName: 'enrReq',
                          options: kDistanceEnrOptions,
                          optionLabels: {
                            for (final o in kDistanceEnrOptions)
                              o: PtwEngine.enrOptionLabel(o, track: _track),
                          },
                          value: _enrReq,
                          onChanged: (v) => setState(() => _enrReq = v),
                          hint:
                              'Set from distance d. Cut line on UP/DOWN includes Slackness 8 km/h on the adjacent track; or pick Slackness 8 km/h (only).',
                        ),
                        if (_enrReq == 'Cut line') ...[
                          const SizedBox(height: AlstomSpacing.md),
                          AlstomBanner(
                            tone: AlstomBannerTone.info,
                            child: Text(
                              PtwEngine.adjacentTrack(_track) != null
                                  ? 'Automatic rule: Cut line on $_track applies Slackness 8 km/h on adjacent ${PtwEngine.adjacentTrack(_track)} track together (counts toward Appendix 4 limit of 2).'
                                  : (_track == 'Both'
                                      ? 'Cut line applies to both UP & DOWN tracks.'
                                      : 'Select Track (UP or DOWN) to pair Cut line with Slackness 8 km/h on the adjacent track.'),
                            ),
                          ),
                        ],
                        if (_enrReq.isNotEmpty && _enrReq != 'None') ...[
                          const SizedBox(height: AlstomSpacing.md),
                          _buildWorkDaysSelector(tt, Theme.of(context).colorScheme),
                        ],
                        if (lenWarn != null) ...[
                          const SizedBox(height: AlstomSpacing.md),
                          AlstomBanner(
                            tone: AlstomBannerTone.warning,
                            child: Text(lenWarn),
                          ),
                        ],
                      ],
                      if (activeType == PermitType.swap) ...[
                        const SizedBox(height: AlstomSpacing.lg),
                        _subBanner('Hazards'),
                        const SizedBox(height: AlstomSpacing.md),
                        _checkboxGroup(
                          label: 'Hazards',
                          keyName: 'hazards',
                          options: kSwapHazards,
                          selected: _hazards,
                        ),
                        if (_hazards.contains('Other')) ...[
                          const SizedBox(height: AlstomSpacing.sm),
                          _textField('Other hazard *', 'hazards_o'),
                        ],
                        const SizedBox(height: AlstomSpacing.lg),
                        _buildWorkersPhotos(),
                        const SizedBox(height: AlstomSpacing.lg),
                        _partBanner('PART 3 · AREA CONDITION (with photos)'),
                        const SizedBox(height: AlstomSpacing.md),
                        for (var i = 0; i < 3; i++) ...[
                          _buildCondRow(i),
                          const SizedBox(height: AlstomSpacing.md),
                        ],
                        Text(
                          'The condition AFTER the work is written at closure.',
                          style: tt.bodySmall,
                        ),
                      ],
                      if (activeType != PermitType.swap) ...[
                        const SizedBox(height: AlstomSpacing.lg),
                        _partBanner(
                          'PART 2 · REFERENCED DOCUMENTS AND PERMITS',
                        ),
                        const SizedBox(height: AlstomSpacing.md),
                        _textField(
                          'Approved MS – doc. No. / title / rev. *',
                          'ms',
                        ),
                        const SizedBox(height: AlstomSpacing.md),
                        _textField(
                          'Approved RA – doc. No. / title / rev. *',
                          'ra',
                        ),
                        const SizedBox(height: AlstomSpacing.sm),
                        CheckboxListTile(
                          value: _workersList,
                          onChanged: (v) =>
                              setState(() => _workersList = v == true),
                          title: const Text('Workers list attached'),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                        ),
                        _buildWorkersPhotos(),
                        const SizedBox(height: AlstomSpacing.sm),
                        _buildEhsPermitsEditor(
                          activeType == PermitType.tap
                              ? kTapEhsPermits
                              : kGwpEhsPermits,
                        ),
                        if (activeType == PermitType.gwp) ...[
                          const SizedBox(height: AlstomSpacing.md),
                          _segmentedRadio(
                            label: 'Isolation / LOTO *',
                            keyName: 'loto',
                            options: const ['Not required', 'Required'],
                            value: _loto,
                            onChanged: (v) => setState(() => _loto = v),
                          ),
                          if (_loto == 'Required') ...[
                            const SizedBox(height: AlstomSpacing.sm),
                            _textField('LOTO No. *', 'lotoNo'),
                          ],
                        ],
                        const SizedBox(height: AlstomSpacing.md),
                        _segmentedRadio(
                          label: 'SWAP *',
                          keyName: 'swapYN',
                          options: const ['No', 'Yes'],
                          value: _swapYN,
                          onChanged: (v) => setState(() => _swapYN = v),
                        ),
                        if (_swapYN == 'Yes') ...[
                          const SizedBox(height: AlstomSpacing.sm),
                          _textField('SWAP No. *', 'swap'),
                        ],
                        const SizedBox(height: AlstomSpacing.md),
                        _textField('Emergency contact *', 'emergency'),
                      ],
                      if (activeType == PermitType.tap) ...[
                        const SizedBox(height: AlstomSpacing.md),
                        const AlstomBanner(
                          tone: AlstomBannerTone.info,
                          child: Text(kAppendix4TapNote),
                        ),
                      ],
                      const SizedBox(height: AlstomSpacing.xl),
                      Wrap(
                        spacing: AlstomSpacing.md,
                        runSpacing: AlstomSpacing.md,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => _submit(state),
                            icon: const Icon(Icons.draw_outlined),
                            label: Text(
                              editing != null
                                  ? 'Sign and resubmit as PIC'
                                  : 'Sign and submit as PIC',
                            ),
                          ),
                          if (editing != null)
                            OutlinedButton(
                              onPressed: () =>
                                  ctrl.selectPermit(editing.id, switchToPermitsIfNeeded: true),
                              child: const Text('Cancel edit'),
                            ),
                        ],
                      ),
                      const SizedBox(height: AlstomSpacing.sm),
                      Text(
                        'You sign once as requester and PIC with the name at the top (${state.currentUserName.isNotEmpty ? state.currentUserName : 'no name yet'}).',
                        style: tt.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypePicker(PermitType selected, PtwController ctrl) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 680;
        final cards = [
          for (final t in const [
            PermitType.tap,
            PermitType.gwp,
            PermitType.swap,
          ])
            InkWell(
              onTap: () => ctrl.setNewType(t),
              borderRadius: BorderRadius.circular(AlstomRadii.card),
              child: Container(
                padding: const EdgeInsets.all(AlstomSpacing.mdPlus),
                decoration: BoxDecoration(
                  color: t == selected ? cs.surfaceContainerLow : cs.surface,
                  borderRadius: BorderRadius.circular(AlstomRadii.card),
                  border: Border.all(
                    color: t == selected ? cs.primary : cs.outlineVariant,
                    width: t == selected ? 2 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AlstomPermitChip(type: t),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(t.title, style: tt.titleSmall),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(t.subtitle, style: tt.bodySmall),
                  ],
                ),
              ),
            ),
        ];

        if (!wide) {
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: AlstomSpacing.sm),
                cards[i],
              ],
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: AlstomSpacing.md),
              Expanded(child: cards[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _partBanner(String title) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AlstomSpacing.md,
        vertical: AlstomSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AlstomColors.primaryNavy,
        borderRadius: BorderRadius.circular(AlstomRadii.xs + 2),
      ),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AlstomColors.white,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  Widget _subBanner(String title) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AlstomSpacing.md,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AlstomRadii.xs + 2),
      ),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: cs.primary,
            ),
      ),
    );
  }

  /// LOT 1: the sector or building code that goes into the permit number.
  List<Widget> _numberCodeField(ProjectCode project, PermitType type) => [
        if (PtwEngine.asksNumberCode(project, type)) ...[
          type == PermitType.tap
              ? _textField('Sector code *', 'numCode',
                  hint: 'Like Sec01. It goes into the permit number.')
              : _textField('Building code *', 'numCode',
                  hint:
                      'Like EIS01, SER01 or L001. It goes into the permit number.'),
          const SizedBox(height: AlstomSpacing.md),
        ],
      ];

  Widget _textField(
    String label,
    String keyName, {
    int maxLines = 1,
    TextInputType? keyboardType,
    String? hint,
    ValueChanged<String>? onChanged,
  }) {
    final hasErr = _errors.contains(keyName);
    return TextField(
      controller: _ctrl(keyName),
      maxLines: maxLines,
      keyboardType: keyboardType,
      onChanged: (v) {
        if (hasErr) setState(() => _errors.remove(keyName));
        onChanged?.call(v);
      },
      decoration: InputDecoration(
        labelText: label,
        helperText: hint,
        errorText: !hasErr
            ? null
            : (_ctrl(keyName).text.trim().isEmpty
                ? 'Required'
                : 'Check this value'),
      ),
    );
  }

  Widget _autocompleteField({
    required String label,
    required String keyName,
    required List<String> suggestions,
  }) {
    final controller = _ctrl(keyName);
    return Autocomplete<String>(
      initialValue: controller.value,
      optionsBuilder: (TextEditingValue val) {
        final q = val.text.trim().toLowerCase();
        if (q.isEmpty) return suggestions;
        return suggestions.where((s) => s.toLowerCase().contains(q));
      },
      onSelected: (selection) => controller.text = selection,
      fieldViewBuilder: (ctx, textCtrl, focusNode, onSubmitted) {
        if (textCtrl.text != controller.text && !focusNode.hasFocus) {
          textCtrl.text = controller.text;
        }
        return TextField(
          controller: textCtrl,
          focusNode: focusNode,
          onChanged: (v) => controller.text = v,
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.arrow_drop_down),
          ),
        );
      },
    );
  }

  Widget _dateField(String label, String keyName) {
    final hasErr = _errors.contains(keyName);
    return TextField(
      controller: _ctrl(keyName),
      readOnly: true,
      onTap: () => _pickDate(keyName),
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        errorText: hasErr ? 'Required' : null,
      ),
    );
  }

  Widget _timeField(String label, String keyName) {
    final hasErr = _errors.contains(keyName);
    final minutes = PtwEngine.dailyMinutes({
      'timeFrom': _ctrl('timeFrom').text,
      'timeTo': _ctrl('timeTo').text,
    });
    final tooLong = keyName == 'timeTo' &&
        minutes != null &&
        minutes > PtwEngine.maxShiftHours * 60;
    return TextField(
      controller: _ctrl(keyName),
      readOnly: true,
      onTap: () {
        setState(() => _errors.remove(keyName));
        _pickTime(keyName);
      },
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: const Icon(Icons.access_time_outlined, size: 18),
        helperText: keyName == 'timeTo'
            ? (minutes == null
                ? 'Max ${PtwEngine.maxShiftHours} hours a day'
                : '${PtwEngine.durationLabel(minutes)} a day')
            : null,
        errorText: tooLong
            ? 'Max ${PtwEngine.maxShiftHours} hours a day (now ${PtwEngine.durationLabel(minutes)})'
            : (hasErr ? 'Required' : null),
      ),
    );
  }

  Widget _buildWorkDaysSelector(TextTheme tt, ColorScheme cs) {
    const weekdayChips = [
      (6, 'Sat'),
      (7, 'Sun'),
      (1, 'Mon'),
      (2, 'Tue'),
      (3, 'Wed'),
      (4, 'Thu'),
      (5, 'Fri'),
    ];
    final allDates = PtwEngine.computeScheduledWorkDates(
      _ctrl('dateFrom').text,
      _ctrl('dateTo').text,
      _workDays.toList(),
      const [],
    );
    final activeDates = allDates
        .where((d) => !_excludedDates.contains(d))
        .toList();

    return Container(
      padding: const EdgeInsets.all(AlstomSpacing.md),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AlstomRadii.card),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Working days & Daily ENR Windows (${activeDates.length} scheduled)',
            style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Select active days (e.g. uncheck Friday). Overnight windows like 23:00–02:00 count on the start day.',
            style: tt.bodySmall,
          ),
          const SizedBox(height: AlstomSpacing.sm),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final entry in weekdayChips)
                FilterChip(
                  label: Text(entry.$2),
                  selected: _workDays.contains(entry.$1),
                  selectedColor: AlstomColors.primaryNavy,
                  checkmarkColor: AlstomColors.white,
                  labelStyle: tt.bodySmall?.copyWith(
                    color: _workDays.contains(entry.$1)
                        ? AlstomColors.white
                        : cs.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (on) {
                    setState(() {
                      if (on) {
                        _workDays.add(entry.$1);
                      } else {
                        _workDays.remove(entry.$1);
                      }
                    });
                  },
                ),
            ],
          ),
          if (allDates.isNotEmpty && allDates.length <= 31) ...[
            const SizedBox(height: AlstomSpacing.sm),
            Text(
              'Tap any specific date to exclude holidays / non-working days:',
              style: tt.labelSmall,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final d in allDates)
                  FilterChip(
                    label: Text(PtwFormatters.fmtDateDmy(d)),
                    selected: !_excludedDates.contains(d),
                    selectedColor: AlstomColors.electricBlue,
                    checkmarkColor: AlstomColors.white,
                    labelStyle: tt.labelSmall?.copyWith(
                      color: !_excludedDates.contains(d)
                          ? AlstomColors.white
                          : cs.onSurfaceVariant,
                      decoration: _excludedDates.contains(d)
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                    onSelected: (include) {
                      setState(() {
                        if (include) {
                          _excludedDates.remove(d);
                        } else {
                          _excludedDates.add(d);
                        }
                      });
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _segmentedRadio({
    required String label,
    required String keyName,
    required List<String> options,
    Map<String, String>? optionLabels,
    required String value,
    required ValueChanged<String> onChanged,
    String? hint,
  }) {
    final hasErr = _errors.contains(keyName);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: tt.labelLarge?.copyWith(
            color: hasErr ? AlstomColors.accessibleRed : cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options)
              ChoiceChip(
                label: Text(optionLabels?[o] ?? o),
                selected: value == o,
                selectedColor: AlstomColors.primaryNavy,
                labelStyle: tt.bodyMedium?.copyWith(
                  color: value == o ? AlstomColors.white : cs.onSurface,
                  fontWeight: value == o ? FontWeight.w600 : FontWeight.w400,
                ),
                onSelected: (_) {
                  _errors.remove(keyName);
                  onChanged(o);
                },
              ),
          ],
        ),
        if (hint != null) ...[
          const SizedBox(height: 4),
          Text(hint, style: tt.bodySmall),
        ],
        if (hasErr) ...[
          const SizedBox(height: 4),
          Text(
            'Select an option',
            style: tt.bodySmall?.copyWith(color: AlstomColors.accessibleRed),
          ),
        ],
      ],
    );
  }

  Widget _checkboxGroup({
    required String label,
    required String keyName,
    required List<String> options,
    required Set<String> selected,
  }) {
    final hasErr = _errors.contains(keyName);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: tt.labelLarge?.copyWith(
            color: hasErr ? AlstomColors.accessibleRed : cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options)
              FilterChip(
                label: Text(o),
                selected: selected.contains(o),
                selectedColor: AlstomColors.primaryNavy,
                checkmarkColor: AlstomColors.white,
                labelStyle: tt.bodyMedium?.copyWith(
                  color: selected.contains(o)
                      ? AlstomColors.white
                      : cs.onSurface,
                ),
                onSelected: (on) {
                  setState(() {
                    _errors.remove(keyName);
                    if (on) {
                      selected.add(o);
                    } else {
                      selected.remove(o);
                    }
                  });
                },
              ),
          ],
        ),
        if (hasErr) ...[
          const SizedBox(height: 4),
          Text(
            'Select at least one option',
            style: tt.bodySmall?.copyWith(color: AlstomColors.accessibleRed),
          ),
        ],
      ],
    );
  }

  Widget _buildEhsPermitsEditor(List<String> options) {
    final hasErr = _errors.contains('ehsP');
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'EHS permits',
          style: tt.labelLarge?.copyWith(
            color: hasErr
                ? AlstomColors.accessibleRed
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        for (final opt in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: CheckboxListTile(
                        value: _ehsPermitsChecked.contains(opt),
                        title: Text(opt),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (on) {
                          setState(() {
                            _errors.remove('ehsP');
                            if (on == true) {
                              _ehsPermitsChecked.add(opt);
                            } else {
                              _ehsPermitsChecked.remove(opt);
                            }
                          });
                        },
                      ),
                    ),
                    if ((_ehsPhotos[opt] ?? const []).isEmpty) ...[
                      const SizedBox(width: 8),
                      _uploadButton(
                        _ehsPhotos.putIfAbsent(opt, () => []),
                        onAdded: () {
                          _ehsPermitsChecked.add(opt);
                          _errors.remove('ehsP');
                        },
                      ),
                    ],
                  ],
                ),
                if (opt == 'Other' && _ehsPermitsChecked.contains(opt))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 40, top: 4),
                    child: TextField(
                      controller: _otherEhsPermit,
                      onChanged: (_) => setState(() => _errors.remove('ehsP')),
                      decoration: const InputDecoration(
                        labelText: 'Which permit *',
                        isDense: true,
                      ),
                    ),
                  ),
                if (_ehsPermitsChecked.contains(opt) &&
                    (_ehsPhotos[opt] ?? const []).isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 40, top: 4),
                    child: _photoStrip(_ehsPhotos[opt]!, PtwEngine.maxEhsPhotos),
                  ),
              ],
            ),
          ),
        if (hasErr)
          Text(
            'Upload each selected EHS permit ("Other": also write which one)',
            style: tt.bodySmall?.copyWith(color: AlstomColors.accessibleRed),
          ),
      ],
    );
  }

  Widget _buildCondRow(int idx) {
    final bytes = PtwImageHelper.decodeDataUrl(_condPhoto[idx]);
    return Container(
      padding: const EdgeInsets.all(AlstomSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AlstomRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _responsiveTwoCol(
            TextField(
              controller: _condItem[idx],
              decoration: InputDecoration(labelText: 'Item ${idx + 1}'),
            ),
            TextField(
              controller: _condBefore[idx],
              decoration: const InputDecoration(
                labelText: 'Condition before the work',
              ),
            ),
          ),
          const SizedBox(height: AlstomSpacing.sm),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => _pickCondPhoto(idx),
                icon: const Icon(Icons.upload_outlined, size: 18),
                label: Text(_condPhoto[idx] == null ? 'Upload photo before' : 'Replace photo'),
              ),
              if (bytes != null) ...[
                const SizedBox(width: AlstomSpacing.md),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    bytes,
                    width: 64,
                    height: 48,
                    cacheWidth: 192,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _responsiveTwoCol(Widget a, Widget b) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return Column(
            children: [
              a,
              if (b is! SizedBox) ...[
                const SizedBox(height: AlstomSpacing.md),
                b,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: a),
            const SizedBox(width: AlstomSpacing.md),
            Expanded(child: b),
          ],
        );
      },
    );
  }

  Widget _responsiveThreeCol(Widget a, Widget b, Widget c) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 680) {
          return Column(
            children: [
              a,
              const SizedBox(height: AlstomSpacing.md),
              b,
              const SizedBox(height: AlstomSpacing.md),
              c,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: a),
            const SizedBox(width: AlstomSpacing.md),
            Expanded(child: b),
            const SizedBox(width: AlstomSpacing.md),
            Expanded(child: c),
          ],
        );
      },
    );
  }
}
