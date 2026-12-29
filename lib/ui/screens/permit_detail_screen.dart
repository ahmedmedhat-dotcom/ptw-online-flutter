import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/i18n/tr.dart';
import '../../core/i18n/tr_widgets.dart';
import '../../core/config/ptw_config.dart';
import '../../core/services/image_compressor.dart';
import '../../core/utils/kp_parser.dart';
import '../../data/models/permit_models.dart';
import '../../domain/enr_link_policy.dart';
import '../../domain/ptw_engine.dart';
import '../../state/ptw_controller.dart';
import '../../theme/alstom_brand_theme.dart';
import '../widgets/photo_dialog.dart';
import '../widgets/alstom_qr_widget.dart';
import '../widgets/alstom_widgets.dart';
import '../widgets/live_block_countdown_banner.dart';
import '../widgets/pdf_preview_screen.dart';
import '../widgets/route_timeline.dart';
import '../widgets/signed_action_helper.dart';
import 'enr_external_portal_screen.dart';

class PermitDetailScreen extends ConsumerStatefulWidget {
  const PermitDetailScreen({
    super.key,
    required this.permit,
    this.onBack,
  });

  final Permit permit;
  final VoidCallback? onBack;

  @override
  ConsumerState<PermitDetailScreen> createState() => _PermitDetailScreenState();
}

class _PermitDetailScreenState extends ConsumerState<PermitDetailScreen> {
  String? _lastPermitId;

  // Generic action controllers
  final _whyCtrl = TextEditingController();
  final _ehsNotesCtrl = TextEditingController();
  final _instrOtherCtrl = TextEditingController();
  final _hostEhsCtrl = TextEditingController();
  bool _keysHandedOver = false;
  bool _clashChecked = false;
  bool _restartApproved = false;
  bool _swapHandbackChecked = false;

  // ENR Create controllers
  String _enrReqChoice = '';
  final _enrReqOtherCtrl = TextEditingController();
  final _enrDateFromCtrl = TextEditingController();
  final _enrDateToCtrl = TextEditingController();
  final _enrTimeFromCtrl = TextEditingController();
  final _enrTimeToCtrl = TextEditingController();
  String _enrAnnounce = 'No';
  final _enrProtocolCtrl = TextEditingController();
  final _enrAnnounceNoCtrl = TextEditingController();

  // ENR Endorse / Approve controllers
  final _enrResEngCtrl = TextEditingController();
  final _enrEndDateCtrl = TextEditingController();
  final _enrCommentsCtrl = TextEditingController();
  final _enrReturnWhyCtrl = TextEditingController();
  final _enrTrackEngCtrl = TextEditingController();
  final _enrAppDateCtrl = TextEditingController();
  final _enrRefNoCtrl = TextEditingController();
  String _enrAppDecision = 'Approved';
  final _enrAppCondCtrl = TextEditingController();
  String? _enrAppPhoto;

  // Book-in / Book-out controllers
  final _bPostCtrl = TextEditingController();
  final _bNoCtrl = TextEditingController();
  final _bStartCtrl = TextEditingController();
  final _bEndCtrl = TextEditingController();
  final _bWorkersCtrl = TextEditingController();
  final _handbackNoteCtrl = TextEditingController();
  String? _bPhoto;
  bool _lookoutsPos = false;
  bool _trackClear = false;
  bool _bpInformed = false;
  bool _enrInformed = false;

  // Renewal & Closure & Stop
  final _renewWorkersCtrl = TextEditingController();
  String _closeResult = 'Completed';
  final _closeWhyCtrl = TextEditingController();
  String _closeDamage = 'No';
  bool _closeSafe = false;
  final List<TextEditingController> _condAfterCtrls = [];
  final List<String?> _condAfterPhotos = [];
  final _stopWhyCtrl = TextEditingController();
  String _cancelReasonCat = '';

  @override
  void dispose() {
    for (final c in [
      _whyCtrl,
      _ehsNotesCtrl,
      _instrOtherCtrl,
      _hostEhsCtrl,
      _enrReqOtherCtrl,
      _enrDateFromCtrl,
      _enrDateToCtrl,
      _enrTimeFromCtrl,
      _enrTimeToCtrl,
      _enrProtocolCtrl,
      _enrAnnounceNoCtrl,
      _enrResEngCtrl,
      _enrEndDateCtrl,
      _enrCommentsCtrl,
      _enrReturnWhyCtrl,
      _enrTrackEngCtrl,
      _enrAppDateCtrl,
      _enrRefNoCtrl,
      _enrAppCondCtrl,
      _bPostCtrl,
      _bNoCtrl,
      _bStartCtrl,
      _bEndCtrl,
      _bWorkersCtrl,
      _handbackNoteCtrl,
      _renewWorkersCtrl,
      _closeWhyCtrl,
      _stopWhyCtrl,
      ..._condAfterCtrls,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncForPermit(Permit p) {
    if (_lastPermitId == p.id) return;
    _lastPermitId = p.id;
    final today = PtwFormatters.isoDate();

    _whyCtrl.clear();
    _ehsNotesCtrl.text = p.ehsNotes ?? '';
    _instrOtherCtrl.clear();
    _hostEhsCtrl.clear();
    _keysHandedOver = false;
    _clashChecked = false;
    _restartApproved = false;
    _swapHandbackChecked = false;

    _enrReqChoice =
        p.strField('enrReq').isNotEmpty ? p.strField('enrReq') : 'Cut line';
    _enrReqOtherCtrl.clear();
    _enrDateFromCtrl.text =
        p.strField('dateFrom').isNotEmpty ? p.strField('dateFrom') : today;
    _enrDateToCtrl.text =
        p.strField('dateTo').isNotEmpty ? p.strField('dateTo') : today;
    _enrTimeFromCtrl.text = p.strField('timeFrom');
    _enrTimeToCtrl.text = p.strField('timeTo');
    _enrAnnounce = 'No';
    _enrProtocolCtrl.clear();
    _enrAnnounceNoCtrl.clear();

    _enrResEngCtrl.clear();
    _enrEndDateCtrl.text = today;
    _enrCommentsCtrl.clear();
    _enrReturnWhyCtrl.clear();
    _enrTrackEngCtrl.clear();
    _enrAppDateCtrl.text = today;
    _enrRefNoCtrl.clear();
    _enrAppDecision = 'Approved';
    _enrAppCondCtrl.clear();
    _enrAppPhoto = null;

    final confirmedToday =
        PtwEngine.currentConfirmedDailyWindow(p, DateTime.now());
    _bPostCtrl.text = confirmedToday?.blockPost ?? '';
    _bNoCtrl.text = confirmedToday?.blockNo ?? '';
    _bStartCtrl.text = confirmedToday?.effectiveStart ?? '';
    _bEndCtrl.text = confirmedToday?.effectiveEnd ?? '';
    _bWorkersCtrl.text = p.strField('workers');
    _handbackNoteCtrl.text = PtwEngine.defaultHandbackNote(p);
    _bPhoto = null;
    _lookoutsPos = false;
    _trackClear = false;
    _bpInformed = false;
    _enrInformed = false;

    _renewWorkersCtrl.text = p.strField('workers');
    _closeResult = 'Completed';
    _closeWhyCtrl.clear();
    _closeDamage = 'No';
    _closeSafe = false;

    for (final c in _condAfterCtrls) {
      c.dispose();
    }
    _condAfterCtrls.clear();
    _condAfterPhotos.clear();
    for (final _ in p.conditionItems()) {
      _condAfterCtrls.add(TextEditingController());
      _condAfterPhotos.add(null);
    }

    _stopWhyCtrl.clear();
    _cancelReasonCat = '';
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<String?> _pickImage() async {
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
    return PtwImageHelper.pickAndEncodeImage(source: src);
  }

  Future<void> _pickIsoDate(TextEditingController ctrl) async {
    final cur = DateTime.tryParse(ctrl.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: cur,
      firstDate: DateTime(2024),
      lastDate: DateTime(2032),
    );
    if (picked != null) {
      setState(() => ctrl.text = PtwFormatters.isoDate(picked));
    }
  }

  Future<void> _pickTime(TextEditingController ctrl) async {
    final parts = ctrl.text.split(':');
    final initial = parts.length == 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 8,
            minute: int.tryParse(parts[1]) ?? 0,
          )
        : const TimeOfDay(hour: 8, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      setState(() {
        ctrl.text =
            '${PtwFormatters.pad2(picked.hour)}:${PtwFormatters.pad2(picked.minute)}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.permit;
    _syncForPermit(p);

    final state = ref.watch(ptwControllerProvider);
    final ctrl = ref.read(ptwControllerProvider.notifier);
    final all = state.permits;
    final now = DateTime.now();
    final eff = PtwEngine.effectiveStatus(p, now);
    final st = statusMeta(eff);
    final todo = PtwEngine.todoForRole(p, state.role, all, now,
        userName: state.currentUserName);
    final pmRole = PtwEngine.pmOf(p);
    final tt = Theme.of(context).textTheme;
    // The ENR Notice (Ifada) is part of its TAP: shown and handled here.
    final linkedEnr =
        p.type == PermitType.tap ? PtwEngine.enrOf(p, all) : null;
    final enrTodo = linkedEnr == null
        ? null
        : PtwEngine.todoForRole(linkedEnr, state.role, all, now);

    final companyStr = PtwEngine.companyName(p.fields);
    final workForStr = p.strField('company') == 'Subcontractor' &&
            p.strField('workFor').isNotEmpty
        ? ' for ${p.strField('workFor')}'
        : '';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AlstomSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.onBack != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Back to list'),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AlstomPermitChip(type: p.type),
              AlstomStatusPill(label: st.label, kind: st.kind),
              if (p.sample) const AlstomSampleTag(),
            ],
          ),
          const SizedBox(height: AlstomSpacing.sm),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(p.displayLabel, style: tt.displaySmall),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (p.number != null && p.type != PermitType.enr)
                    OutlinedButton.icon(
                      onPressed: () {
                        ctrl.startContinueAsNewPermit(p);
                        _toast('Copied into a new permit draft (max 30 days)');
                      },
                      icon: const Icon(Icons.copy_all_outlined, size: 18),
                      label: const Text('Continue as new permit'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PdfPreviewScreen(
                            permit: p,
                            allPermits: all,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('View form · PDF'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${p.type.title} · $companyStr$workForStr · PIC ${p.strField('pic').isNotEmpty ? PtwEngine.picLabel(p.fields) : '–'} · handled by ${pmRole.label}'
            '${p.number != null && p.ref != null ? ' · Request ${p.ref}' : ''}',
            style: tt.bodySmall,
          ),
          const SizedBox(height: AlstomSpacing.sm),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AlstomSpacing.md,
                vertical: AlstomSpacing.sm,
              ),
              child: AlstomRouteTimeline(
                steps: PtwEngine.routeSteps(p, all),
              ),
            ),
          ),
          const SizedBox(height: AlstomSpacing.lg),
          if (p.type == PermitType.tap && p.openedAt != null)
            LiveBlockCountdownBanner(permit: p),
          ..._buildActionPanels(context, p, state, ctrl, eff, todo, now),
          if (linkedEnr != null && enrTodo != null)
            ..._buildActionPanels(
              context,
              linkedEnr,
              state,
              ctrl,
              PtwEngine.effectiveStatus(linkedEnr, now),
              enrTodo,
              now,
            ),
          if (p.rejection != null && eff == 'rejected') ...[
            AlstomBanner(
              tone: AlstomBannerTone.error,
              child: Text(
                'Returned by ${PtwRole.fromCode(p.rejection!.role).label} ${p.rejection!.name}: ${p.rejection!.why}',
              ),
            ),
            const SizedBox(height: AlstomSpacing.md),
          ],
          if (p.suspension != null && eff == 'suspended') ...[
            AlstomBanner(
              tone: AlstomBannerTone.error,
              child: Text(
                'Suspended by ${PtwRole.fromCode(p.suspension!.role).label} ${p.suspension!.name} '
                'on ${PtwFormatters.fmtDateTimeShort(p.suspension!.timestamp)}: ${p.suspension!.why}',
              ),
            ),
            const SizedBox(height: AlstomSpacing.md),
          ],
          if (eff == 'overdue') ...[
            AlstomBanner(
              tone: AlstomBannerTone.error,
              child: Text(
                'Weekly renewal was due ${PtwFormatters.fmtDateTimeShort(PtwEngine.renewalStatus(p, now)?.dueMs)}. '
                'The permit is suspended and no work is done until it is renewed.',
              ),
            ),
            const SizedBox(height: AlstomSpacing.md),
          ],
          if ((p.ehsNotes ?? '').trim().isNotEmpty) ...[
            AlstomBanner(
              tone: AlstomBannerTone.info,
              child: Text(
                'EHS additional instructions'
                '${p.signatures['ehs'] != null ? ' (${p.signatures['ehs']!.name})' : ''}: '
                '${p.ehsNotes}',
              ),
            ),
            const SizedBox(height: AlstomSpacing.md),
          ],
          if (p.type == PermitType.tap && PtwEngine.needsEnr(p)) ...[
            _buildLinkedEnrBanner(p, all, ctrl),
            const SizedBox(height: AlstomSpacing.md),
          ],
          if (p.type == PermitType.enr) ...[
            _buildLinkedTapRow(p, all, ctrl),
            const SizedBox(height: AlstomSpacing.md),
          ],
          Text('Details', style: tt.headlineSmall),
          const SizedBox(height: AlstomSpacing.sm),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AlstomSpacing.lg),
              child: _buildDetailsContent(context, p, all),
            ),
          ),
          if (linkedEnr != null) ...[
            const SizedBox(height: AlstomSpacing.xl),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('ENR Notice (Ifada)', style: tt.headlineSmall),
                AlstomStatusPill(
                  label: statusMeta(linkedEnr.status).label,
                  kind: statusMeta(linkedEnr.status).kind,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${linkedEnr.number ?? linkedEnr.displayLabel} · part of this TAP · printed as the last page of the TAP form',
              style: tt.bodySmall,
            ),
            const SizedBox(height: AlstomSpacing.sm),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AlstomSpacing.lg),
                child: _buildDetailsContent(context, linkedEnr, all),
              ),
            ),
            if (linkedEnr.endorse != null || linkedEnr.approval != null) ...[
              const SizedBox(height: AlstomSpacing.sm),
              _buildEnrResponseCard(linkedEnr),
            ],
          ],
          if (p.type == PermitType.enr &&
              (p.endorse != null || p.approval != null)) ...[
            const SizedBox(height: AlstomSpacing.xl),
            Text('ENR response', style: tt.headlineSmall),
            const SizedBox(height: AlstomSpacing.sm),
            _buildEnrResponseCard(p),
          ],
          if (p.openedAt != null) ...[
            const SizedBox(height: AlstomSpacing.md),
            Text(
              'Opened ${PtwFormatters.fmtDateTimeShort(p.openedAt)} · valid until ${PtwFormatters.fmtDateTimeShort(PtwEngine.validUntil(p, now))}'
              '${PtwEngine.supportsWeeklyRenewal(p) ? ' with weekly renewal' : ''}'
              '${p.closedAt != null ? ' · closed ${PtwFormatters.fmtDateTimeShort(p.closedAt)}' : ''}',
              style: tt.bodySmall,
            ),
          ],
          if (p.type == PermitType.tap &&
              p.openedAt != null &&
              p.dailyWindows.isNotEmpty) ...[
            const SizedBox(height: AlstomSpacing.xl),
            Text('Daily ENR Windows', style: tt.headlineSmall),
            const SizedBox(height: AlstomSpacing.sm),
            _buildDailyWindowsSection(
              context,
              p,
              state,
              ctrl,
              state.role == pmRole,
              now,
            ),
          ],
          // TAP order: Part 4 Weekly Renewal, Part 6 Closure, then Part 5
          // Daily Book-in / Book-out Log as the last section of the form.
          if (PtwEngine.supportsWeeklyRenewal(p) && p.openedAt != null) ...[
            const SizedBox(height: AlstomSpacing.xl),
            Text(
              p.type == PermitType.tap
                  ? 'Part 4 · Weekly renewal'
                  : 'Weekly renewal',
              style: tt.headlineSmall,
            ),
            const SizedBox(height: AlstomSpacing.sm),
            _buildRenewalsSection(context, p, eff, now),
          ],
          if (p.closure != null) ...[
            const SizedBox(height: AlstomSpacing.xl),
            Text(
              p.type == PermitType.tap ? 'Part 6 · Closure' : 'Closure',
              style: tt.headlineSmall,
            ),
            const SizedBox(height: AlstomSpacing.sm),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AlstomSpacing.lg),
                child: Text(
                  '${p.closure!.result}'
                  '${p.closure!.why.isNotEmpty ? ' · ${p.closure!.why}' : ''} · '
                  '${p.closure!.name} ${PtwFormatters.fmtDateTimeShort(p.closure!.timestamp)}',
                  style: tt.bodyMedium,
                ),
              ),
            ),
          ],
          if (p.type == PermitType.tap && p.openedAt != null) ...[
            const SizedBox(height: AlstomSpacing.xl),
            Text(
              'Part 5 · Daily book-in / book-out log',
              style: tt.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(kTapBookInInstructions, style: tt.bodySmall),
            const SizedBox(height: AlstomSpacing.sm),
            _buildBookInsSection(context, p),
          ],
          const SizedBox(height: AlstomSpacing.xl),
          Text('History', style: tt.headlineSmall),
          const SizedBox(height: AlstomSpacing.sm),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AlstomSpacing.lg),
              child: p.log.isEmpty
                  ? const Text('No history entries.')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final entry in p.log.reversed)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text.rich(
                              TextSpan(
                                style: tt.bodyMedium,
                                children: [
                                  TextSpan(
                                    text:
                                        '${PtwFormatters.fmtDateTimeShort(entry.timestamp)}  ',
                                    style: tt.bodySmall,
                                  ),
                                  TextSpan(
                                    text:
                                        '${entry.what} · ${PtwRole.fromCode(entry.role).label} ${entry.name}',
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: AlstomSpacing.huge),
        ],
      ),
    );
  }

  List<Widget> _buildActionPanels(
    BuildContext context,
    Permit p,
    PtwState state,
    PtwController ctrl,
    String eff,
    String? todo,
    DateTime now,
  ) {
    final role = state.role;
    final pm = role == PtwEngine.pmOf(p);
    final panels = <Widget>[];
    final tt = Theme.of(context).textTheme;

    Widget actionCard(String title, Widget child) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AlstomSpacing.lg),
        child: Container(
          padding: const EdgeInsets.all(AlstomSpacing.lg),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(AlstomRadii.card),
            border: Border.all(
              color: AlstomColors.primaryNavy,
              width: 2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: tt.headlineSmall),
              const SizedBox(height: AlstomSpacing.sm),
              // Checkbox rows paint on the nearest Material.
              Material(type: MaterialType.transparency, child: child),
            ],
          ),
        ),
      );
    }

    /// People still inside must be able to leave, and the PM to record it,
    /// whatever the permit's status is now.
    void addBookOutPanels() {
      final bi = PtwEngine.activeBookIn(p);
      final needEnr = PtwEngine.needsEnr(p);
      final notMine =
          PtwEngine.bookOwnerBlock(p, state.currentUserName, out: true);
      if (bi != null &&
          bi.state == 'in' &&
          role == PtwRole.pic &&
          notMine != null) {
        panels.add(AlstomBanner(
          tone: AlstomBannerTone.warning,
          child: Text('People are booked in. $notMine'),
        ));
      } else if (bi != null && bi.state == 'in' && role == PtwRole.pic) {
        panels.add(actionCard(
          'Book out · Part 5 log',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Book out BEFORE ${bi.blockEnd.isNotEmpty ? bi.blockEnd : 'the end of work'}.',
                style: tt.bodySmall,
              ),
              CheckboxListTile(
                value: _trackClear,
                onChanged: (v) => setState(() => _trackClear = v == true),
                title: const Text(
                  'All workers, tools and materials are out; the track is clear and safe',
                ),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              if (needEnr) ...[
                CheckboxListTile(
                  value: _bpInformed,
                  onChanged: (v) => setState(() => _bpInformed = v == true),
                  title: const Text('Block post informed'),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: AlstomSpacing.sm),
                TextField(
                  controller: _handbackNoteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Safety handback declaration *',
                    hintText: 'Line handed back / Slackness lifted',
                  ),
                ),
              ],
              const SizedBox(height: AlstomSpacing.sm),
              ElevatedButton(
                onPressed: () async {
                  if (!_trackClear) {
                    return _toast('Confirm the track is clear and safe');
                  }
                  if (needEnr && !_bpInformed) {
                    return _toast('Inform the block post first');
                  }
                  final sign = await ensureSignedForAction(
                    context: context,
                    ref: ref,
                    action: needEnr ? 'daily-handback' : 'bookout',
                  );
                  if (sign == null) return;
                  await ctrl.bookOut(
                    permit: p,
                    handbackNote: _handbackNoteCtrl.text,
                  );
                },
                child: Text(
                  needEnr
                      ? 'Book out · ${PtwEngine.defaultHandbackNote(p)}'
                      : 'Book out',
                ),
              ),
            ],
          ),
        ));
      }

      if (bi != null && bi.state == 'out' && pm) {
        panels.add(actionCard(
          'Record book-out · Part 5 log',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${bi.pic} booked out at ${PtwFormatters.fmtHm(bi.outAt)}'
                '${bi.late ? ' – after the block end time' : ''}.',
                style: tt.bodyMedium,
              ),
              CheckboxListTile(
                value: _enrInformed,
                onChanged: (v) => setState(() => _enrInformed = v == true),
                title: const Text('ENR informed'),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              ElevatedButton(
                onPressed: () async {
                  if (needEnr && !_enrInformed) {
                    return _toast('Tick “ENR informed”');
                  }
                  final sign = await ensureSignedForAction(
                    context: context,
                    ref: ref,
                    action: 'pmout',
                  );
                  if (sign == null) return;
                  await ctrl.recordPmBookOut(permit: p, sign: sign);
                },
                child: const Text('Record book-out'),
              ),
            ],
          ),
        ));
      }
    }

    if (const {'suspended', 'closing'}.contains(eff)) addBookOutPanels();

    if (p.type == PermitType.enr) {
      if (todo != null) {
        final stage = p.status == 'enr-endorsed' ? 2 : 1;
        final portalUrl =
            stage == 2 ? buildEnrStage2Url(p) : buildEnrStage1Url(p);
        final linkedTap = p.tapId != null
            ? state.permits.where((x) => x.id == p.tapId).firstOrNull
            : null;
        final linkCheck = EnrLinkPolicy.check(
          enr: p,
          stage: stage,
          token: EnrLinkPolicy.tokenFor(p, stage),
          now: now,
        );
        final linkUsable = linkCheck == EnrLinkCheck.valid;
        // Server mode: tokens are not stored on the device; the PM loads the
        // current one from the server when sharing.
        final needsFetch =
            state.remote && EnrLinkPolicy.tokenFor(p, stage).isEmpty;
        panels.add(actionCard(
          stage == 1
              ? 'Link #1 · ENR Resident Engineer (No Account / No PIN)'
              : 'Link #2 · ENR Track Engineering (Auto-Generated)',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stage == 1
                    ? 'Send Link #1 to the ENR Resident Engineer. Once they sign, Link #2 is automatically generated for Track Engineering.'
                    : 'Resident Engineer endorsed! Send Link #2 to the Track Engineering Engineer to sign & approve.',
                style: tt.bodySmall,
              ),
              const SizedBox(height: AlstomSpacing.sm),
              AlstomBanner(
                tone: linkUsable
                    ? AlstomBannerTone.info
                    : AlstomBannerTone.warning,
                child: Text(
                  needsFetch
                      ? 'Tap "Get Link #$stage" to load the secure single-use link from the server.'
                      : linkUsable
                          ? 'Single-use link · valid ${EnrLinkPolicy.linkTtl.inDays} days from issue. Re-issuing it disables the old one.'
                          : 'This link has expired or was issued before secure links existed. Re-issue it before sending.',
                ),
              ),
              const SizedBox(height: AlstomSpacing.md),
              Wrap(
                spacing: AlstomSpacing.lg,
                runSpacing: AlstomSpacing.md,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (needsFetch)
                    ElevatedButton.icon(
                      onPressed: () async {
                        await ctrl.loadEnrLink(p);
                        _toast('Link #$stage ready to share');
                      },
                      icon: const Icon(Icons.link, size: 18),
                      label: Text('Get Link #$stage'),
                    )
                  else
                    AlstomQrCode(data: portalUrl, size: 128),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          portalUrl,
                          style: tt.bodySmall,
                        ),
                        const SizedBox(height: AlstomSpacing.md),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              onPressed: !linkUsable
                                  ? null
                                  : () {
                                      Share.share(
                                        buildEnrWhatsAppMessage(
                                          p,
                                          linkedTap,
                                          stage: stage,
                                        ),
                                      );
                                    },
                              icon: const Icon(Icons.share_outlined, size: 18),
                              label: Text(
                                stage == 1
                                    ? 'Share Link #1 (WhatsApp)'
                                    : 'Share Link #2 (WhatsApp)',
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => EnrExternalPortalScreen(
                                      enrPermitId: p.id,
                                      stage: stage,
                                      token: EnrLinkPolicy.tokenFor(p, stage),
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.qr_code_scanner, size: 18),
                              label: Text(
                                stage == 1
                                    ? 'Open Link #1 (Resident Eng.)'
                                    : 'Open Link #2 (Track Eng.)',
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                await ctrl.reissueEnrLink(enr: p);
                                _toast(
                                    'Link #$stage re-issued · the old link no longer works');
                              },
                              icon: const Icon(Icons.refresh, size: 18),
                              label: Text('Re-issue Link #$stage'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ));
        if (p.status == 'enr-sent') {
          panels.add(Padding(
            padding: const EdgeInsets.only(bottom: AlstomSpacing.lg),
            child: Card(
              child: ExpansionTile(
                title: Text(
                  'Or record paper response · Resident Engineer (Fallback)',
                  style: tt.titleMedium,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Step 3 · the ENR resident engineer endorses the notice and sends it to track engineering.',
                        style: tt.bodySmall,
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      TextField(
                        controller: _enrResEngCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Resident engineer name *',
                        ),
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      TextField(
                        controller: _enrEndDateCtrl,
                        readOnly: true,
                        onTap: () => _pickIsoDate(_enrEndDateCtrl),
                        decoration: const InputDecoration(
                          labelText: 'Date *',
                          suffixIcon:
                              Icon(Icons.calendar_today_outlined, size: 18),
                        ),
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      TextField(
                        controller: _enrCommentsCtrl,
                        maxLines: 2,
                        decoration:
                            const InputDecoration(labelText: 'Comments'),
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      TextField(
                        controller: _enrReturnWhyCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Reason (if returned)',
                        ),
                      ),
                      const SizedBox(height: AlstomSpacing.lg),
                      Wrap(
                        spacing: AlstomSpacing.md,
                        runSpacing: AlstomSpacing.sm,
                        children: [
                          ElevatedButton(
                            onPressed: () async {
                              if (_enrResEngCtrl.text.trim().isEmpty) {
                                return _toast(
                                    "Enter the resident engineer's name");
                              }
                              await ctrl.endorseOrReturnEnr(
                                enr: p,
                                residentEngineerName: _enrResEngCtrl.text,
                                dateIso: _enrEndDateCtrl.text,
                                comments: _enrCommentsCtrl.text,
                                isReturn: false,
                              );
                            },
                            child: const Text(
                                'Endorsed and sent to track engineering'),
                          ),
                          OutlinedButton(
                            onPressed: () async {
                              if (_enrResEngCtrl.text.trim().isEmpty) {
                                return _toast(
                                    "Enter the resident engineer's name");
                              }
                              if (_enrReturnWhyCtrl.text.trim().isEmpty) {
                                return _toast('Write the reason');
                              }
                              await ctrl.endorseOrReturnEnr(
                                enr: p,
                                residentEngineerName: _enrResEngCtrl.text,
                                dateIso: _enrEndDateCtrl.text,
                                comments: _enrCommentsCtrl.text,
                                isReturn: true,
                                returnReason: _enrReturnWhyCtrl.text,
                              );
                            },
                            child: const Text('Returned by resident engineer'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ));
        } else {
          final decPhoto = PtwImageHelper.decodeDataUrl(_enrAppPhoto);
          panels.add(Padding(
            padding: const EdgeInsets.only(bottom: AlstomSpacing.lg),
            child: Card(
              child: ExpansionTile(
                title: Text(
                  'Or record paper approval · Track Engineering (Fallback)',
                  style: tt.titleMedium,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Step 4 · if the ENR track engineering engineer signed on paper, record the decision and attach a photo of the signed copy.',
                        style: tt.bodySmall,
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      TextField(
                        controller: _enrTrackEngCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Track engineering engineer name *',
                        ),
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      TextField(
                        controller: _enrRefNoCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Official ENR Ref No. (optional)',
                        ),
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      TextField(
                        controller: _enrAppDateCtrl,
                        readOnly: true,
                        onTap: () => _pickIsoDate(_enrAppDateCtrl),
                        decoration: const InputDecoration(
                          labelText: 'Date *',
                          suffixIcon:
                              Icon(Icons.calendar_today_outlined, size: 18),
                        ),
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      DropdownButtonFormField<String>(
                        initialValue: _enrAppDecision,
                        decoration: trDecoration(const InputDecoration(labelText: 'Decision *')),
                        items: const [
                          DropdownMenuItem(
                              value: 'Approved', child: Text('Approved')),
                          DropdownMenuItem(
                            value: 'Approved with conditions',
                            child: Text('Approved with conditions'),
                          ),
                          DropdownMenuItem(
                              value: 'Rejected', child: Text('Rejected')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _enrAppDecision = v);
                        },
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      TextField(
                        controller: _enrAppCondCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Conditions / approved dates and times',
                        ),
                      ),
                      const SizedBox(height: AlstomSpacing.md),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              final img = await _pickImage();
                              if (img != null)
                                setState(() => _enrAppPhoto = img);
                            },
                            icon: const Icon(Icons.upload_outlined,
                                size: 18),
                            label: Text(_enrAppPhoto == null
                                ? 'Upload approved copy'
                                : 'Replace photo'),
                          ),
                          if (decPhoto != null) ...[
                            const SizedBox(width: AlstomSpacing.md),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(decPhoto,
                                  width: 64, height: 48, cacheWidth: 192, fit: BoxFit.cover),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AlstomSpacing.lg),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: ElevatedButton(
                          onPressed: () async {
                            if (_enrTrackEngCtrl.text.trim().isEmpty) {
                              return _toast("Enter the engineer's name");
                            }
                            final sign = await ensureSignedForAction(
                              context: context,
                              ref: ref,
                              action: 'enr-approve',
                            );
                            if (sign == null) return;
                            await ctrl.approveEnr(
                              enr: p,
                              engineerName: _enrTrackEngCtrl.text,
                              dateIso: _enrAppDateCtrl.text,
                              decision: _enrAppDecision,
                              conditions: _enrAppCondCtrl.text,
                              enrRefNo: _enrRefNoCtrl.text,
                              photoBase64: _enrAppPhoto,
                              sign: sign,
                            );
                          },
                          child: const Text('Save decision'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ));
        }
      }
      return panels;
    }

    if (todo == 'Check the request' ||
        todo == 'Validate' ||
        todo == 'Approve use of the area') {
      final what = role == PtwRole.pic
          ? 'Check the scope, MS and RA of your company and the team.'
          : role == PtwRole.ehs
              ? 'Validate the RA and the EHS permits. You can stop any work.'
              : "Approve the Guest's use of your area.";

      panels.add(actionCard(
        todo!,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(what, style: tt.bodySmall),
            if (role == PtwRole.ehs &&
                (p.type == PermitType.tap || p.type == PermitType.gwp) &&
                p.mapField('ehsP').isEmpty) ...[
              const SizedBox(height: AlstomSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AlstomSpacing.md),
                color: AlstomColors.alertLight,
                child: Text(
                  'No EHS permit is attached to this request. Return it if the work needs one.',
                  style: tt.bodyMedium?.copyWith(color: AlstomColors.alertDark),
                ),
              ),
            ],
            if (role == PtwRole.host) ...[
              const SizedBox(height: AlstomSpacing.sm),
              Text(
                'Instructions to the Guest (printed on the form): show this SWAP to security on request · EHS supervisor for the Guest present during the work · protect existing equipment (plastic & wood) · clean the area after work and return the keys.',
                style: tt.bodySmall,
              ),
              CheckboxListTile(
                value: _keysHandedOver,
                onChanged: (v) => setState(() => _keysHandedOver = v == true),
                title: const Text('Keys handed over'),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              TextField(
                controller: _instrOtherCtrl,
                decoration:
                    const InputDecoration(labelText: 'Other instructions'),
              ),
              const SizedBox(height: AlstomSpacing.md),
              TextField(
                controller: _hostEhsCtrl,
                decoration: const InputDecoration(labelText: 'Host EHS (name)'),
              ),
            ],
            if (role == PtwRole.ehs) ...[
              const SizedBox(height: AlstomSpacing.md),
              TextField(
                controller: _ehsNotesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText:
                      'EHS notes / additional safety instructions (optional)',
                  helperText:
                      'Saved on the permit when you validate — does not return the request.',
                ),
              ),
            ],
            const SizedBox(height: AlstomSpacing.md),
            TextField(
              controller: _whyCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Reason if you return it',
              ),
            ),
            const SizedBox(height: AlstomSpacing.lg),
            Wrap(
              spacing: AlstomSpacing.md,
              runSpacing: AlstomSpacing.sm,
              children: [
                ElevatedButton(
                  onPressed: () async {
                    if (role == PtwRole.host && !_keysHandedOver) {
                      return _toast('Tick “Keys handed over”');
                    }
                    final sign = await ensureSignedForAction(
                      context: context,
                      ref: ref,
                      action: 'approve',
                    );
                    if (sign == null) return;
                    await ctrl.approve(
                      permit: p,
                      sign: sign,
                      ehsNotes: role == PtwRole.ehs ? _ehsNotesCtrl.text : null,
                      hostInfo: role == PtwRole.host
                          ? HostApprovalInfo(
                              keysHandedOver: true,
                              otherInstructions: _instrOtherCtrl.text.trim(),
                              hostEhs: _hostEhsCtrl.text.trim(),
                            )
                          : null,
                    );
                  },
                  child: Text(
                    role == PtwRole.pic
                        ? 'Checked – send to EHS'
                        : role == PtwRole.ehs
                            ? 'Validated – send on'
                            : 'Approve',
                  ),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final reason = _whyCtrl.text.trim();
                    if (reason.isEmpty) return _toast('Write the reason');
                    final sign = await ensureSignedForAction(
                      context: context,
                      ref: ref,
                      action: 'reject',
                    );
                    if (sign == null) return;
                    await ctrl.reject(permit: p, reason: reason, sign: sign);
                  },
                  child: const Text('Return to PIC'),
                ),
              ],
            ),
          ],
        ),
      ));
    } else if (eff == 'pm' && pm) {
      final staleEnr = PtwEngine.enrOf(p, state.permits) != null
          ? null
          : state.permits
              .where((x) =>
                  x.type == PermitType.enr &&
                  x.tapId == p.id &&
                  x.status != 'enr-rejected')
              .firstOrNull;
      if (todo == 'Prepare ENR Notice' || todo == 'ENR returned · revise') {
        panels.add(actionCard(
          'Prepare ENR Notice',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (staleEnr != null) ...[
                AlstomBanner(
                  tone: AlstomBannerTone.warning,
                  child: Text(
                    'The request was changed after ${staleEnr.number ?? 'the ENR Notice'} was prepared, so that notice no longer covers it. Send a new one.',
                  ),
                ),
                const SizedBox(height: AlstomSpacing.sm),
              ],
              Text(
                'Written request to the ENR resident engineer for this TAP. It gets its number when you send it.',
                style: tt.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                'To: Mr. ENR Resident Engineer · line, KPs, distance d, work and executing company are taken from the TAP.',
                style: tt.bodySmall,
              ),
              const SizedBox(height: AlstomSpacing.md),
              Text('Requested *', style: tt.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final opt in kEnrRequestedOptions)
                    ChoiceChip(
                      label: Text(
                        PtwEngine.enrOptionLabel(
                          opt,
                          track: p.strField('track'),
                        ),
                      ),
                      selected: _enrReqChoice == opt,
                      selectedColor: AlstomColors.primaryNavy,
                      labelStyle: tt.bodyMedium?.copyWith(
                        color: _enrReqChoice == opt
                            ? AlstomColors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                      onSelected: (_) => setState(() => _enrReqChoice = opt),
                    ),
                ],
              ),
              if (_enrReqChoice == 'Cut line' &&
                  PtwEngine.adjacentTrack(p.strField('track')) != null) ...[
                const SizedBox(height: AlstomSpacing.sm),
                AlstomBanner(
                  tone: AlstomBannerTone.info,
                  child: Text(
                    'Cut line on ${p.strField('track')} + Slackness 8 km/h on adjacent ${PtwEngine.adjacentTrack(p.strField('track'))} track.',
                  ),
                ),
              ],
              if (_enrReqChoice == 'Other') ...[
                const SizedBox(height: AlstomSpacing.sm),
                TextField(
                  controller: _enrReqOtherCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Other request *'),
                ),
              ],
              const SizedBox(height: AlstomSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _enrDateFromCtrl,
                      readOnly: true,
                      onTap: () => _pickIsoDate(_enrDateFromCtrl),
                      decoration: const InputDecoration(
                        labelText: 'Date from *',
                        suffixIcon:
                            Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: AlstomSpacing.md),
                  Expanded(
                    child: TextField(
                      controller: _enrDateToCtrl,
                      readOnly: true,
                      onTap: () => _pickIsoDate(_enrDateToCtrl),
                      decoration: const InputDecoration(
                        labelText: 'Date to *',
                        suffixIcon:
                            Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AlstomSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _enrTimeFromCtrl,
                      readOnly: true,
                      onTap: () => _pickTime(_enrTimeFromCtrl),
                      decoration: const InputDecoration(labelText: 'Time from'),
                    ),
                  ),
                  const SizedBox(width: AlstomSpacing.md),
                  Expanded(
                    child: TextField(
                      controller: _enrTimeToCtrl,
                      readOnly: true,
                      onTap: () => _pickTime(_enrTimeToCtrl),
                      decoration: const InputDecoration(labelText: 'Time to'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AlstomSpacing.md),
              Text('Train traffic announcement needed *', style: tt.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('No (local coordination, 24 h before)'),
                    selected: _enrAnnounce == 'No',
                    selectedColor: AlstomColors.primaryNavy,
                    labelStyle: tt.bodyMedium?.copyWith(
                      color: _enrAnnounce == 'No'
                          ? AlstomColors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                    onSelected: (_) => setState(() => _enrAnnounce = 'No'),
                  ),
                  ChoiceChip(
                    label: const Text('Yes'),
                    selected: _enrAnnounce == 'Yes',
                    selectedColor: AlstomColors.primaryNavy,
                    labelStyle: tt.bodyMedium?.copyWith(
                      color: _enrAnnounce == 'Yes'
                          ? AlstomColors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                    onSelected: (_) => setState(() => _enrAnnounce = 'Yes'),
                  ),
                ],
              ),
              if (_enrAnnounce == 'Yes') ...[
                const SizedBox(height: AlstomSpacing.md),
                TextField(
                  controller: _enrProtocolCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Site protocol No. *'),
                ),
                const SizedBox(height: AlstomSpacing.md),
                TextField(
                  controller: _enrAnnounceNoCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Announcement No. *'),
                ),
              ],
              const SizedBox(height: AlstomSpacing.lg),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ElevatedButton(
                  onPressed: () async {
                    if (_enrReqChoice == 'Other' &&
                        _enrReqOtherCtrl.text.trim().isEmpty) {
                      return _toast('Fill the fields marked *');
                    }
                    if (_enrAnnounce == 'Yes' &&
                        (_enrProtocolCtrl.text.trim().isEmpty ||
                            _enrAnnounceNoCtrl.text.trim().isEmpty)) {
                      return _toast('Fill the fields marked *');
                    }
                    final rangeErr = PtwEngine.validatePermitDateRange(
                      _enrDateFromCtrl.text,
                      _enrDateToCtrl.text,
                    );
                    if (rangeErr != null) {
                      return _toast(rangeErr);
                    }
                    final sign = await ensureSignedForAction(
                      context: context,
                      ref: ref,
                      action: 'enr-create',
                    );
                    if (sign == null) return;
                    final enr = await ctrl.createEnrNotice(
                      tap: p,
                      enrFormFields: {
                        'requested': _enrReqChoice,
                        if (_enrReqChoice == 'Other')
                          'requested_o': _enrReqOtherCtrl.text.trim(),
                        'dateFrom': _enrDateFromCtrl.text,
                        'dateTo': _enrDateToCtrl.text,
                        'timeFrom': _enrTimeFromCtrl.text,
                        'timeTo': _enrTimeToCtrl.text,
                        'announce': _enrAnnounce,
                        if (_enrAnnounce == 'Yes')
                          'protocolNo': _enrProtocolCtrl.text.trim(),
                        if (_enrAnnounce == 'Yes')
                          'announceNo': _enrAnnounceNoCtrl.text.trim(),
                      },
                      sign: sign,
                    );
                    _toast('${enr.number} sent');
                  },
                  child: const Text('Send ENR Notice'),
                ),
              ),
            ],
          ),
        ));
      } else if (todo == 'Issue permit') {
        final clashes = PtwEngine.findClashes(p, state.permits, now);
        final enrReq = p.strField('enrReq');
        final hasAutoAdj8 = PtwEngine.hasAutoAdjacentSlackness8(p.fields);
        final slackKey = hasAutoAdj8 ? 'Slackness 8 km/h' : enrReq;
        final spCount = (slackKey == 'Slackness 8 km/h' ||
                slackKey == 'Slackness 30 km/h')
            ? PtwEngine.slackOnSameDates(slackKey, p, state.permits, now)
                .length
            : 0;
        final limitReached = spCount >= 2;
        final lenWarn = PtwEngine.slackness30LengthWarning(p.fields);
        final sideWarn =
            PtwEngine.slackness30SideWarning(p, state.permits, now);

        panels.add(actionCard(
          'Issue permit',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (clashes.isNotEmpty) ...[
                AlstomBanner(
                  tone: AlstomBannerTone.warning,
                  child: Text(
                    'Possible clash with ${clashes.map((x) {
                      final loc = x.type == PermitType.tap
                          ? 'KP ${x.strField('kpFrom')}–${x.strField('kpTo')} ${x.strField('track')}'
                          : x.strField('room');
                      return '${x.number} (${PtwEngine.companyName(x.fields)}, $loc)';
                    }).join(', ')}. Check with both PICs before issuing.',
                  ),
                ),
                CheckboxListTile(
                  value: _clashChecked,
                  onChanged: (v) => setState(() => _clashChecked = v == true),
                  title: const Text(
                    'I checked the clash and the works can run together',
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
              ] else
                Text(
                  'No clash found with open permits in the same area and dates.',
                  style: tt.bodySmall,
                ),
              if (limitReached) ...[
                const SizedBox(height: AlstomSpacing.sm),
                AlstomBanner(
                  tone: AlstomBannerTone.error,
                  child: Text(
                    hasAutoAdj8
                        ? 'Adjacent track Slackness 8 km/h is already used at 2 locations on the same dates. Appendix 4 allows no more at the same time.'
                        : '$enrReq is already used at 2 locations on the same dates. Appendix 4 allows no more at the same time.',
                  ),
                ),
              ],
              if (lenWarn != null) ...[
                const SizedBox(height: AlstomSpacing.sm),
                AlstomBanner(
                  tone: AlstomBannerTone.warning,
                  child: Text(lenWarn),
                ),
              ],
              if (sideWarn != null) ...[
                const SizedBox(height: AlstomSpacing.sm),
                AlstomBanner(
                  tone: AlstomBannerTone.warning,
                  child: Text(sideWarn),
                ),
              ],
              const SizedBox(height: AlstomSpacing.sm),
              Text(
                'The permit gets the next number and is logged in the register as opened.',
                style: tt.bodySmall,
              ),
              const SizedBox(height: AlstomSpacing.md),
              TextField(
                controller: _whyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Reason if you return it',
                ),
              ),
              const SizedBox(height: AlstomSpacing.lg),
              Wrap(
                spacing: AlstomSpacing.md,
                runSpacing: AlstomSpacing.sm,
                children: [
                  if (!limitReached)
                    ElevatedButton(
                      onPressed: () async {
                        if (clashes.isNotEmpty && !_clashChecked) {
                          return _toast('Confirm you checked the clash');
                        }
                        final sign = await ensureSignedForAction(
                          context: context,
                          ref: ref,
                          action: 'issue',
                        );
                        if (sign == null) return;
                        await ctrl.issuePermit(permit: p, sign: sign);
                      },
                      child: const Text('Issue and open permit'),
                    ),
                  OutlinedButton(
                    onPressed: () async {
                      final reason = _whyCtrl.text.trim();
                      if (reason.isEmpty) return _toast('Write the reason');
                      final sign = await ensureSignedForAction(
                        context: context,
                        ref: ref,
                        action: 'reject',
                      );
                      if (sign == null) return;
                      await ctrl.reject(permit: p, reason: reason, sign: sign);
                    },
                    child: const Text('Return to PIC'),
                  ),
                ],
              ),
            ],
          ),
        ));
      } else {
        panels.add(const Padding(
          padding: EdgeInsets.only(bottom: AlstomSpacing.md),
          child: AlstomBanner(
            tone: AlstomBannerTone.warning,
            child: Text(
              'Waiting for ENR approval of the notice before the permit can be issued.',
            ),
          ),
        ));
      }
    } else if (eff == 'rejected' && role == PtwRole.pic) {
      panels.add(actionCard(
        'Revise and resubmit',
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Edit the request fields, then sign and send it again to EHS.',
              style: tt.bodySmall,
            ),
            const SizedBox(height: AlstomSpacing.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ElevatedButton.icon(
                onPressed: () => ctrl.startEditReturnedPermit(p),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit fields & resubmit'),
              ),
            ),
          ],
        ),
      ));
    } else if (eff == 'suspended' && pm) {
      panels.add(actionCard(
        'Decide restart',
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Work restarts only with the approval of the person who stopped the permit '
              '(${PtwRole.fromCode(p.suspension?.role).label} ${p.suspension?.name ?? ''}) and the Permit Manager.',
              style: tt.bodySmall,
            ),
            CheckboxListTile(
              value: _restartApproved,
              onChanged: (v) => setState(() => _restartApproved = v == true),
              title: Text(
                'Restart approved by ${p.suspension?.name ?? 'the person who stopped it'}',
              ),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            Wrap(
              spacing: AlstomSpacing.md,
              runSpacing: AlstomSpacing.sm,
              children: [
                ElevatedButton(
                  onPressed: () async {
                    if (!_restartApproved) {
                      return _toast('Confirm the restart approval');
                    }
                    final ok = await ensureSignedForAction(
                      context: context,
                      ref: ref,
                      action: 'resume',
                    );
                    if (ok == null) return;
                    await ctrl.resumePermit(permit: p);
                  },
                  child: const Text('Restart work'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final sign = await ensureSignedForAction(
                      context: context,
                      ref: ref,
                      action: 'cancel-open',
                    );
                    if (sign == null) return;
                    await ctrl.cancelOpenPermit(
                      permit: p,
                      reasonCategory: '',
                      sign: sign,
                    );
                  },
                  child: const Text('Cancel permit'),
                ),
              ],
            ),
          ],
        ),
      ));
    } else if (eff == 'closing' && todo != null) {
      final closeBlock = PtwEngine.closureBlockReason(p, now);
      panels.add(actionCard(
        'Confirm closure',
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (closeBlock != null) ...[
              AlstomBanner(
                tone: AlstomBannerTone.error,
                child: Text(closeBlock),
              ),
              const SizedBox(height: AlstomSpacing.md),
            ],
            Text(
              '${p.closure?.result ?? ''}'
              '${(p.closure?.why ?? '').isNotEmpty ? ' · ${p.closure!.why}' : ''}',
              style: tt.bodyMedium,
            ),
            if (p.type == PermitType.swap)
              CheckboxListTile(
                value: _swapHandbackChecked,
                onChanged: (v) =>
                    setState(() => _swapHandbackChecked = v == true),
                title: const Text(
                  'Area handed back clean, keys returned, condition checked against the photos',
                ),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            const SizedBox(height: AlstomSpacing.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ElevatedButton(
                onPressed: closeBlock != null
                    ? null
                    : () async {
                        if (p.type == PermitType.swap &&
                            !_swapHandbackChecked) {
                          return _toast('Confirm the handback');
                        }
                        final sign = await ensureSignedForAction(
                          context: context,
                          ref: ref,
                          action: 'close',
                        );
                        if (sign == null) return;
                        await ctrl.confirmClose(permit: p, sign: sign);
                      },
                child: const Text('Close permit'),
              ),
            ),
          ],
        ),
      ));
    } else if (const {'open', 'overdue', 'expired', 'cancelled'}
        .contains(eff)) {
      final bi = PtwEngine.activeBookIn(p);
      final needEnr = PtwEngine.needsEnr(p);
      final overdueWin = needEnr ? PtwEngine.overdueDailyWindow(p, now) : null;
      final picReqWin = (needEnr &&
              role == PtwRole.pic &&
              (eff == 'open' || eff == 'overdue'))
          ? PtwEngine.nextPicRequestableDailyWindow(p, now)
          : null;
      final pmConfirmWin =
          (needEnr && pm && (eff == 'open' || eff == 'overdue'))
              ? PtwEngine.nextPmConfirmableDailyWindow(p, now)
              : null;

      if (overdueWin != null) {
        panels.add(Padding(
          padding: const EdgeInsets.only(bottom: AlstomSpacing.md),
          child: AlstomBanner(
            tone: AlstomBannerTone.error,
            child: Text(
              'OVERDUE Daily ENR Window (${PtwFormatters.fmtDateDmy(overdueWin.date)}, '
              '${overdueWin.effectiveStart}–${overdueWin.effectiveEnd}): '
              'Line handback has not been recorded yet. Next shift is blocked until handback is closed.',
            ),
          ),
        ));
      }

      if (picReqWin != null) {
        panels.add(actionCard(
          'Request Tomorrow\'s ENR Window · ${PtwFormatters.fmtDateDmy(picReqWin.date)}',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${picReqWin.requestType} · Planned time: ${picReqWin.plannedStart}–${picReqWin.plannedEnd}. '
                'Request this daily window so the Permit Manager confirms it with ENR.',
                style: tt.bodyMedium,
              ),
              const SizedBox(height: AlstomSpacing.md),
              Wrap(
                spacing: AlstomSpacing.sm,
                runSpacing: AlstomSpacing.sm,
                children: [
                  ElevatedButton(
                    onPressed: () async {
                      final sign = await ensureSignedForAction(
                        context: context,
                        ref: ref,
                        action: 'daily-enr-request',
                      );
                      if (sign == null) return;
                      await ctrl.requestDailyWindow(
                        tap: p,
                        windowId: picReqWin.id,
                        sign: sign,
                      );
                    },
                    child: Text(
                      'Request tomorrow (${picReqWin.plannedStart}–${picReqWin.plannedEnd})',
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => _showRequestDailyWindowDialog(
                        context, p, picReqWin, ctrl),
                    child: const Text('Adjust time & request'),
                  ),
                  TextButton(
                    onPressed: () => _showSkipDailyWindowDialog(
                      context,
                      p,
                      picReqWin,
                      ctrl,
                      cancelledByEnr: false,
                    ),
                    child: const Text('No work tomorrow'),
                  ),
                ],
              ),
            ],
          ),
        ));
      }

      if (pmConfirmWin != null) {
        panels.add(actionCard(
          'Confirm Daily ENR Window · ${PtwFormatters.fmtDateDmy(pmConfirmWin.date)}',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Requested by PIC${pmConfirmWin.requestedBy != null ? ' (${pmConfirmWin.requestedBy!.name})' : ''}: '
                '${pmConfirmWin.requestType} · ${pmConfirmWin.plannedStart}–${pmConfirmWin.plannedEnd}.',
                style: tt.bodyMedium,
              ),
              const SizedBox(height: AlstomSpacing.md),
              Wrap(
                spacing: AlstomSpacing.sm,
                runSpacing: AlstomSpacing.sm,
                children: [
                  ElevatedButton(
                    onPressed: () => _showConfirmDailyWindowDialog(
                        context, p, pmConfirmWin, ctrl),
                    child: const Text('Confirm daily window'),
                  ),
                  OutlinedButton(
                    onPressed: () => _showSkipDailyWindowDialog(
                      context,
                      p,
                      pmConfirmWin,
                      ctrl,
                      cancelledByEnr: true,
                    ),
                    child: const Text('Cancelled by ENR'),
                  ),
                ],
              ),
            ],
          ),
        ));
      }

      if (bi != null &&
          bi.state == 'requested' &&
          pm &&
          (eff == 'open' || eff == 'overdue')) {
        final bpImg = PtwImageHelper.decodeDataUrl(bi.photoBase64);
        panels.add(actionCard(
          'Give go-ahead',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${bi.pic} asks to enter the track: ${bi.workers} workers, '
                'KP ${p.strField('kpFrom')} – ${p.strField('kpTo')}'
                '${bi.blockNo.isNotEmpty ? ', block permit ${bi.blockNo} (${bi.blockPost}), end ${bi.blockEnd}' : ''}.',
                style: tt.bodyMedium,
              ),
              if (bpImg != null) ...[
                const SizedBox(height: AlstomSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(bpImg,
                      height: 140, cacheHeight: 420, fit: BoxFit.contain),
                ),
              ],
              const SizedBox(height: AlstomSpacing.md),
              ElevatedButton(
                onPressed: () async {
                  final sign = await ensureSignedForAction(
                    context: context,
                    ref: ref,
                    action: 'go',
                  );
                  if (sign == null) return;
                  await ctrl.giveGoAhead(permit: p, sign: sign);
                },
                child: const Text('Go-ahead · record time'),
              ),
            ],
          ),
        ));
      }

      addBookOutPanels();

      if (eff == 'open' &&
          p.type == PermitType.tap &&
          bi == null &&
          role == PtwRole.pic) {
        final bpImg = PtwImageHelper.decodeDataUrl(_bPhoto);
        final bookInBlock =
            PtwEngine.bookOwnerBlock(p, state.currentUserName) ??
                PtwEngine.bookInBlockReason(p, now);
        final confirmedWin = PtwEngine.currentConfirmedDailyWindow(p, now);
        panels.add(actionCard(
          'Book in · Part 5 log',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (bookInBlock != null) ...[
                AlstomBanner(
                  tone: AlstomBannerTone.error,
                  child: Text(bookInBlock),
                ),
                const SizedBox(height: AlstomSpacing.md),
              ] else if (confirmedWin != null) ...[
                AlstomBanner(
                  tone: AlstomBannerTone.success,
                  child: Text(
                    'Confirmed Daily ENR Window (${PtwFormatters.fmtDateDmy(confirmedWin.date)}): '
                    '${confirmedWin.effectiveStart}–${confirmedWin.effectiveEnd}'
                    '${confirmedWin.blockNo.isNotEmpty ? ' · Block ${confirmedWin.blockNo}' : ''}',
                  ),
                ),
                const SizedBox(height: AlstomSpacing.md),
              ],
              Text(
                needEnr
                    ? 'Get the cut-line / slackness permit from the block post first, then send its photo.'
                    : 'Call before entering the track.',
                style: tt.bodySmall,
              ),
              const SizedBox(height: AlstomSpacing.md),
              TextField(
                controller: _bPostCtrl,
                decoration: InputDecoration(
                  labelText: needEnr ? 'Block post *' : 'Block post',
                ),
              ),
              const SizedBox(height: AlstomSpacing.md),
              TextField(
                controller: _bNoCtrl,
                decoration: InputDecoration(
                  labelText:
                      needEnr ? 'Block permit No. *' : 'Block permit No.',
                ),
              ),
              const SizedBox(height: AlstomSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _bStartCtrl,
                      readOnly: true,
                      onTap: () => _pickTime(_bStartCtrl),
                      decoration:
                          const InputDecoration(labelText: 'Block start'),
                    ),
                  ),
                  const SizedBox(width: AlstomSpacing.md),
                  Expanded(
                    child: TextField(
                      controller: _bEndCtrl,
                      readOnly: true,
                      onTap: () => _pickTime(_bEndCtrl),
                      decoration: InputDecoration(
                        labelText: needEnr ? 'Block end *' : 'Block end',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AlstomSpacing.md),
              TextField(
                controller: _bWorkersCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Workers *'),
              ),
              const SizedBox(height: AlstomSpacing.md),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final img = await _pickImage();
                      if (img != null) setState(() => _bPhoto = img);
                    },
                    icon: const Icon(Icons.upload_outlined, size: 18),
                    label: Text(
                      needEnr
                          ? 'Upload block permit photo *'
                          : 'Upload block permit photo',
                    ),
                  ),
                  if (bpImg != null) ...[
                    const SizedBox(width: AlstomSpacing.md),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(bpImg,
                          width: 64, height: 48, cacheWidth: 192, fit: BoxFit.cover),
                    ),
                  ],
                ],
              ),
              CheckboxListTile(
                value: _lookoutsPos,
                onChanged: (v) => setState(() => _lookoutsPos = v == true),
                title: const Text('Lookouts in position'),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ElevatedButton(
                  onPressed: bookInBlock != null
                      ? null
                      : () async {
                          if (needEnr &&
                              (_bPostCtrl.text.trim().isEmpty ||
                                  _bNoCtrl.text.trim().isEmpty ||
                                  _bEndCtrl.text.trim().isEmpty ||
                                  _bPhoto == null)) {
                            return _toast(
                              'Block post, block permit No., end time and photo are needed',
                            );
                          }
                          if (!_lookoutsPos) {
                            return _toast('Lookouts must be in position');
                          }
                          if (_bWorkersCtrl.text.trim().isEmpty) {
                            return _toast('Enter the number of workers');
                          }
                          final ok = await ensureSignedForAction(
                            context: context,
                            ref: ref,
                            action: 'bookin',
                          );
                          if (ok == null) return;
                          await ctrl.requestBookIn(
                            permit: p,
                            blockPost: _bPostCtrl.text,
                            blockNo: _bNoCtrl.text,
                            blockStart: _bStartCtrl.text,
                            blockEnd: _bEndCtrl.text,
                            workers: _bWorkersCtrl.text,
                            photoBase64: _bPhoto,
                            dailyWindowId: confirmedWin?.id,
                          );
                        },
                  child: const Text('Send book-in'),
                ),
              ),
            ],
          ),
        ));
      }

      if (todo == 'Sign weekly renewal') {
        panels.add(actionCard(
          'Weekly renewal',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Confirms the works, location, team and site conditions are unchanged. Any change needs a new permit.',
                style: tt.bodySmall,
              ),
              if (role == PtwRole.pic) ...[
                const SizedBox(height: AlstomSpacing.md),
                TextField(
                  controller: _renewWorkersCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'No. of workers *'),
                ),
              ],
              const SizedBox(height: AlstomSpacing.md),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ElevatedButton(
                  onPressed: () async {
                    if (p.renewals.where((r) => r.pm == null).isEmpty &&
                        p.renewals.length >= 4) {
                      return _toast('4 renewals done – a new permit is needed');
                    }
                    final sign = await ensureSignedForAction(
                      context: context,
                      ref: ref,
                      action: 'renew',
                    );
                    if (sign == null) return;
                    await ctrl.signWeeklyRenewal(
                      permit: p,
                      workers: _renewWorkersCtrl.text,
                      sign: sign,
                    );
                  },
                  child: const Text('Sign renewal'),
                ),
              ),
            ],
          ),
        ));
      }

      if ((eff == 'open' || eff == 'overdue') &&
          bi == null &&
          role == PtwRole.pic) {
        final condItems = p.conditionItems();
        final closeBlock = PtwEngine.closureBlockReason(p, now);
        panels.add(actionCard(
          'Request closure',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (closeBlock != null) ...[
                AlstomBanner(
                  tone: AlstomBannerTone.error,
                  child: Text(closeBlock),
                ),
                const SizedBox(height: AlstomSpacing.md),
              ],
              DropdownButtonFormField<String>(
                initialValue: _closeResult,
                decoration: trDecoration(const InputDecoration(labelText: 'Result *')),
                items: const [
                  DropdownMenuItem(
                      value: 'Completed', child: Text('Completed')),
                  DropdownMenuItem(
                    value: 'Not completed / cancelled',
                    child: Text('Not completed / cancelled'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _closeResult = v);
                },
              ),
              const SizedBox(height: AlstomSpacing.md),
              TextField(
                controller: _closeWhyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Reason if not completed',
                ),
              ),
              if (p.type == PermitType.swap) ...[
                const SizedBox(height: AlstomSpacing.md),
                Text(
                  'Part 3 · condition of the area AFTER the work (compare with the photos before).',
                  style: tt.bodySmall,
                ),
                const SizedBox(height: AlstomSpacing.sm),
                for (var i = 0; i < condItems.length; i++) ...[
                  TextField(
                    controller: _condAfterCtrls[i],
                    decoration: InputDecoration(
                      labelText:
                          '${condItems[i].item.isNotEmpty ? condItems[i].item : 'Item ${i + 1}'} · after the work',
                    ),
                  ),
                  const SizedBox(height: AlstomSpacing.sm),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final img = await _pickImage();
                          if (img != null) {
                            setState(() => _condAfterPhotos[i] = img);
                          }
                        },
                        icon: const Icon(Icons.upload_outlined, size: 18),
                        label: const Text('Upload photo after'),
                      ),
                      if (PtwImageHelper.decodeDataUrl(_condAfterPhotos[i]) !=
                          null) ...[
                        const SizedBox(width: AlstomSpacing.md),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            PtwImageHelper.decodeDataUrl(_condAfterPhotos[i])!,
                            width: 64,
                            height: 48,
                            cacheWidth: 192,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AlstomSpacing.md),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _closeDamage,
                  decoration: trDecoration(const InputDecoration(labelText: 'Damage *')),
                  items: const [
                    DropdownMenuItem(value: 'No', child: Text('No')),
                    DropdownMenuItem(
                      value: 'Yes (see Part 3)',
                      child: Text('Yes (see Part 3)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _closeDamage = v);
                  },
                ),
              ],
              CheckboxListTile(
                value: _closeSafe,
                onChanged: (v) => setState(() => _closeSafe = v == true),
                title: const Text(
                  'People, tools and materials removed; area left safe',
                ),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton(
                  onPressed: closeBlock != null
                      ? null
                      : () async {
                          if (_closeResult != 'Completed' &&
                              _closeWhyCtrl.text.trim().isEmpty) {
                            return _toast('Write the reason');
                          }
                          if (!_closeSafe) {
                            return _toast('Confirm the area is safe');
                          }
                          final sign = await ensureSignedForAction(
                            context: context,
                            ref: ref,
                            action: 'closereq',
                          );
                          if (sign == null) return;
                          final updatedCond = <AreaConditionItem>[
                            for (var i = 0; i < condItems.length; i++)
                              condItems[i].copyWith(
                                after: _condAfterCtrls[i].text.trim(),
                                afterPhotoBase64: _condAfterPhotos[i],
                              ),
                          ];
                          await ctrl.requestClosure(
                            permit: p,
                            result: _closeResult,
                            why: _closeWhyCtrl.text,
                            damage:
                                p.type == PermitType.swap ? _closeDamage : null,
                            updatedConditions:
                                p.type == PermitType.swap ? updatedCond : null,
                            sign: sign,
                          );
                        },
                  child: const Text('Request closure'),
                ),
              ),
            ],
          ),
        ));
      }

      if ((eff == 'open' || eff == 'overdue') &&
          (pm ||
              role == PtwRole.pic ||
              role == PtwRole.ehs ||
              role == PtwRole.host)) {
        panels.add(Padding(
          padding: const EdgeInsets.only(bottom: AlstomSpacing.lg),
          child: Card(
            child: ExpansionTile(
              title: Text('Stop this permit', style: tt.titleMedium),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                TextField(
                  controller: _stopWhyCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Reason'),
                ),
                const SizedBox(height: AlstomSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue:
                      _cancelReasonCat.isEmpty ? null : _cancelReasonCat,
                  isExpanded: true,
                  decoration: trDecoration(const InputDecoration(
                    labelText: 'Cancellation reason (10.1)',
                  )),
                  items: [
                    for (final c in kCancelReasons)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _cancelReasonCat = v ?? ''),
                ),
                const SizedBox(height: AlstomSpacing.md),
                Wrap(
                  spacing: AlstomSpacing.md,
                  runSpacing: AlstomSpacing.sm,
                  children: [
                    if (role != PtwRole.pic)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AlstomColors.accessibleRed,
                        ),
                        onPressed: () async {
                          if (_stopWhyCtrl.text.trim().isEmpty) {
                            return _toast('Write the reason');
                          }
                          final sign = await ensureSignedForAction(
                            context: context,
                            ref: ref,
                            action: 'suspend',
                          );
                          if (sign == null) return;
                          await ctrl.suspendPermit(
                            permit: p,
                            reason: _stopWhyCtrl.text,
                            sign: sign,
                          );
                        },
                        child: const Text('Suspend'),
                      ),
                    OutlinedButton(
                      onPressed: () async {
                        final sign = await ensureSignedForAction(
                          context: context,
                          ref: ref,
                          action: 'cancel-open',
                        );
                        if (sign == null) return;
                        final hadActiveBi = PtwEngine.activeBookIn(p) != null;
                        await ctrl.cancelOpenPermit(
                          permit: p,
                          reasonCategory: _cancelReasonCat,
                          extraReason: _stopWhyCtrl.text,
                          sign: sign,
                        );
                        if (hadActiveBi && mounted) {
                          _toast(
                            'PIC must book out immediately and inform the block post',
                          );
                        }
                      },
                      child: const Text('Cancel permit'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ));
      }
    }

    if (panels.isEmpty && !const {'closed', 'cancelled'}.contains(eff)) {
      final steps = PtwEngine.routeSteps(p, state.permits);
      final idx = steps.indexWhere((s) => s.signature == null);
      panels.add(Padding(
        padding: const EdgeInsets.only(bottom: AlstomSpacing.md),
        child: Text(
          'No action for ${role.label} now.'
          '${idx >= 0 ? ' Next: ${steps[idx].title}.' : ''}',
          style: tt.bodySmall,
        ),
      ));
    }

    return panels;
  }

  Widget _buildLinkedEnrBanner(Permit p, List<Permit> all, PtwController ctrl) {
    final e = PtwEngine.enrOf(p, all);
    final req = PtwEngine.enrSummaryLabel(p.fields);
    return AlstomBanner(
      tone: AlstomBannerTone.warning,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          Text('$req · ENR Notice '),
          if (e != null) ...[
            Text(
              e.number ?? e.displayLabel,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              ' – ${statusMeta(e.status).label}'
              '${(e.approval?.conditions ?? '').isNotEmpty ? ' · Conditions: ${e.approval!.conditions}' : ''}. ',
            ),
          ] else
            const Text('not prepared yet. '),
          const Text(
            'Valid only for the dates and times approved by ENR and the block permit.',
          ),
        ],
      ),
    );
  }

  Widget _buildLinkedTapRow(Permit p, List<Permit> all, PtwController ctrl) {
    final tp =
        p.tapId != null ? all.where((x) => x.id == p.tapId).firstOrNull : null;
    return Row(
      children: [
        const Text('Linked TAP: '),
        if (tp != null)
          InkWell(
            onTap: () =>
                ctrl.selectPermit(tp.id, switchToPermitsIfNeeded: true),
            child: Text(
              tp.displayLabel,
              style: const TextStyle(
                color: AlstomColors.electricBlue,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
              ),
            ),
          )
        else
          const Text('–'),
      ],
    );
  }

  Widget _buildDetailsContent(
      BuildContext context, Permit p, List<Permit> all) {
    final f = p.fields;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    final sections = <Widget>[];
    void addHeader(String h) {
      sections.add(Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Text(
          h.toUpperCase(),
          style: tt.labelMedium?.copyWith(
            color: cs.onSurfaceVariant,
            letterSpacing: 0.6,
          ),
        ),
      ));
    }

    void addKv(String label, String value, {bool typed = false}) {
      if (value.trim().isEmpty) return;
      sections.add(
        Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: cs.outlineVariant)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(label, style: tt.bodySmall),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: Text(value, style: tt.bodyMedium, typed: typed),
              ),
            ],
          ),
        ),
      );
    }

    // Always shown: a permit without any EHS permit must be seen.
    void addEhsPermits() {
      final chosen = p.mapField('ehsP');
      addKv(
          'EHS permits',
          chosen.isEmpty
              ? 'Not stated'
              : chosen.entries
                  .map((e) => e.key == 'Other'
                      ? 'Other: ${e.value}'
                      : '${e.key}${e.value.toString().isEmpty ? '' : ' No. ${e.value}'}')
                  .join(', '));
    }

    if (p.type == PermitType.enr) {
      final tp = p.tapId != null
          ? all.where((x) => x.id == p.tapId).firstOrNull
          : null;
      addKv(
        'Requested',
        PtwEngine.enrSummaryLabel(
          f,
          trackOverride: tp?.strField('track') ?? p.strField('track'),
        ),
      );
      addKv('Date(s)', p.strField('dates'));
      addKv('Time', p.strField('times'));
      final ann = p.strField('announce');
      addKv(
        'Train traffic announcement',
        ann == 'Yes'
            ? 'Yes – site protocol No. ${p.strField('protocolNo')} · announcement No. ${p.strField('announceNo')}'
            : (ann == 'No' ? 'No (local coordination, 24 h before)' : ann),
      );
      if (tp != null) {
        addKv('Line / section', tp.strField('line'), typed: true);
        addKv('Track', tp.strField('track'));
        addKv('KP', '${tp.strField('kpFrom')} – ${tp.strField('kpTo')}');
        addKv('Distance d', tp.strField('dist'));
      }
      addKv('Executing company / PIC',
          '${p.strField('company')} / ${p.strField('pic')}');
      addKv('Work', p.strField('desc'), typed: true);
    } else if (p.type == PermitType.tap) {
      addKv('Permit', p.strField('kind'));
      if (p.strField('kind') == 'Permit to Resume') {
        addKv('Previous permit No.', p.strField('prevNo'));
      }
      addKv('Date',
          PtwFormatters.fmtDateDmy(p.strField('reqDate'), fallback: ''));
      addHeader('PART 1 · REQUEST');
      addKv('Company', p.strField('company'));
      if (p.strField('company') == 'Subcontractor') {
        addKv('Subcontractor name', p.strField('subName'), typed: true);
        addKv('Subcontractor works for', p.strField('workFor'));
      }
      addKv('Discipline', p.strField('discipline'));
      if (p.strField('requester') != PtwEngine.picLabel(p.fields)) {
        addKv('Requester (name / mobile)', p.strField('requester'), typed: true);
      }
      addKv('PIC (name / mobile)', PtwEngine.picLabel(p.fields));
      addKv('No. of workers', p.strField('workers'));
      addKv('No. of lookouts', p.strField('lookouts'));
      addHeader('Location');
      addKv('Sector code', p.strField('numCode'));
      addKv('Line / section', p.strField('line'), typed: true);
      addKv('Station', p.strField('station'), typed: true);
      addKv('Track', p.strField('track'));
      addKv('From KP', p.strField('kpFrom'));
      addKv('To KP', p.strField('kpTo'));
      addKv('Length (m)', p.strField('length'));
      addKv(
          'Zone',
          p.strField('zone') == 'Other'
              ? 'Other: ${p.strField('zone_o')}'
              : p.strField('zone'));
      addKv('Distance d from the track',
          kDistanceLabels[p.strField('dist')] ?? p.strField('dist'));
      addHeader('Work');
      addKv(
          'Activity',
          p
              .listField('activity')
              .map((x) =>
                  x == 'Other' ? 'Other: ${p.strField('activity_o')}' : x)
              .join(', '));
      addKv('Description of the work', p.strField('desc'), typed: true);
      addKv('Equipment & tools', p.strField('equip'), typed: true);
      addKv('Date from',
          PtwFormatters.fmtDateDmy(p.strField('dateFrom'), fallback: ''));
      addKv('Date to',
          PtwFormatters.fmtDateDmy(p.strField('dateTo'), fallback: ''));
      addKv('Time from', p.strField('timeFrom'));
      addKv('Time to', p.strField('timeTo'));
      addKv('Shift', p.strField('shift'));
      addHeader('ENR requirement according to distance d');
      addKv('ENR requirement', PtwEngine.enrSummaryLabel(p.fields));
      addHeader('PART 2 · REFERENCED DOCUMENTS AND PERMITS');
      addKv('Approved MS – doc. No. / title / rev.', p.strField('ms'), typed: true);
      addKv('Approved RA – doc. No. / title / rev.', p.strField('ra'), typed: true);
      if (f['workersList'] == true) addKv('Workers list attached', 'Yes');
      addEhsPermits();
      addKv('SWAP', p.strField('swapYN'));
      if (p.strField('swapYN') == 'Yes') addKv('SWAP No.', p.strField('swap'));
      addKv('Emergency contact', p.strField('emergency'), typed: true);
      if ((p.ehsNotes ?? '').trim().isNotEmpty) {
        addKv('EHS notes / instructions', p.ehsNotes!, typed: true);
      }
    } else if (p.type == PermitType.gwp) {
      addHeader('PART 1 · REQUEST');
      addKv('Company', p.strField('company'));
      if (p.strField('company') == 'Subcontractor') {
        addKv('Subcontractor name', p.strField('subName'), typed: true);
        addKv('Subcontractor works for', p.strField('workFor'));
      }
      addKv('Discipline', p.strField('discipline'));
      if (p.strField('requester') != PtwEngine.picLabel(p.fields)) {
        addKv('Requester (name / mobile)', p.strField('requester'), typed: true);
      }
      addKv('Date',
          PtwFormatters.fmtDateDmy(p.strField('reqDate'), fallback: ''));
      addKv('PIC (name / mobile)', PtwEngine.picLabel(p.fields));
      addKv('No. of workers', p.strField('workers'));
      addKv('Building code', p.strField('numCode'));
      addKv('Building', p.strField('building'), typed: true);
      addKv('Level', p.strField('level'));
      addKv('Room name / No.', p.strField('room'), typed: true);
      addKv(
          'Room owner',
          p.strField('roomOwner') == 'Other'
              ? 'Other: ${p.strField('roomOwner_o')}'
              : p.strField('roomOwner'));
      addKv('Description of the work', p.strField('desc'), typed: true);
      addKv('Equipment & tools', p.strField('equip'), typed: true);
      addKv('Date from',
          PtwFormatters.fmtDateDmy(p.strField('dateFrom'), fallback: ''));
      addKv('Date to',
          PtwFormatters.fmtDateDmy(p.strField('dateTo'), fallback: ''));
      addKv('Time from', p.strField('timeFrom'));
      addKv('Time to', p.strField('timeTo'));
      addKv('Shift', p.strField('shift'));
      addHeader('PART 2 · REFERENCED DOCUMENTS AND PERMITS');
      addKv('Approved MS – doc. No. / title / rev.', p.strField('ms'), typed: true);
      addKv('Approved RA – doc. No. / title / rev.', p.strField('ra'), typed: true);
      if (f['workersList'] == true) addKv('Workers list attached', 'Yes');
      addEhsPermits();
      addKv('Isolation / LOTO', p.strField('loto'));
      if (p.strField('loto') == 'Required')
        addKv('LOTO No.', p.strField('lotoNo'));
      addKv('SWAP', p.strField('swapYN'));
      if (p.strField('swapYN') == 'Yes') addKv('SWAP No.', p.strField('swap'));
      addKv('Emergency contact', p.strField('emergency'), typed: true);
      if ((p.ehsNotes ?? '').trim().isNotEmpty) {
        addKv('EHS notes / instructions', p.ehsNotes!, typed: true);
      }
    } else if (p.type == PermitType.swap) {
      addKv('TAP / GWP No.', p.strField('link'));
      addKv('Date',
          PtwFormatters.fmtDateDmy(p.strField('reqDate'), fallback: ''));
      addKv(
          'HOST (owner)',
          p.strField('host') == 'Other'
              ? 'Other: ${p.strField('host_o')}'
              : p.strField('host'));
      addKv('GUEST', p.strField('company'));
      if (p.strField('company') == 'Subcontractor') {
        addKv('Subcontractor name', p.strField('subName'), typed: true);
        addKv('Subcontractor works for', p.strField('workFor'));
      }
      addHeader('PART 1 · GUEST REQUEST');
      addKv('Building code', p.strField('numCode'));
      addKv('Building / location', p.strField('building'), typed: true);
      addKv('Room name / No. (or KP)', p.strField('room'), typed: true);
      addKv('Guest PIC (name / mobile)', PtwEngine.picLabel(p.fields));
      addKv('No. of workers', p.strField('workers'));
      addKv('Emergency phone', p.strField('emergency'), typed: true);
      addKv('Description of the work (tools and method)', p.strField('desc'), typed: true);
      addKv('Date from',
          PtwFormatters.fmtDateDmy(p.strField('dateFrom'), fallback: ''));
      addKv('Date to',
          PtwFormatters.fmtDateDmy(p.strField('dateTo'), fallback: ''));
      addKv('Time from', p.strField('timeFrom'));
      addKv('Time to', p.strField('timeTo'));
      addHeader('Hazards');
      addKv(
          'Hazards',
          p
              .listField('hazards')
              .map(
                  (x) => x == 'Other' ? 'Other: ${p.strField('hazards_o')}' : x)
              .join(', '));
      addHeader('PART 3 · AREA CONDITION (with photos)');
      final condItems = p.conditionItems();
      if (condItems.isNotEmpty) {
        addKv(
          'Condition BEFORE / AFTER',
          condItems
              .map((c) => '${c.item.isNotEmpty ? c.item : 'Item'}'
                  '${c.before.isNotEmpty ? ' – before: ${c.before}' : ''}'
                  '${(c.after ?? '').isNotEmpty ? ' – after: ${c.after}' : ''}')
              .join('; '),
        );
      }
      if (p.host != null) {
        addKv(
          'Host approval',
          'Keys handed over'
              '${p.host!.otherInstructions.isNotEmpty ? ' · ${p.host!.otherInstructions}' : ''}'
              '${p.host!.hostEhs.isNotEmpty ? ' · Host EHS ${p.host!.hostEhs}' : ''}',
        );
      }
      if ((p.ehsNotes ?? '').trim().isNotEmpty) {
        addKv('EHS notes / instructions', p.ehsNotes!, typed: true);
      }
    }

    final attached = PtwEngine.attachedPhotos(p.fields);
    if (attached.isNotEmpty) {
      addHeader('Attached photos');
      sections.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (title, image) in attached)
              ActionChip(
                avatar: const Icon(Icons.image_outlined, size: 18),
                label: Text(title),
                tooltip: tr('Open photo'),
                onPressed: () => showPhotoDialog(context, image),
              ),
          ],
        ),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sections,
    );
  }

  Widget _buildEnrResponseCard(Permit p) {
    final photo = PtwImageHelper.decodeDataUrl(p.approval?.photoBase64);
    final resSig = PtwImageHelper.decodeDataUrl(p.endorse?.signatureBase64);
    final trackSig = PtwImageHelper.decodeDataUrl(p.approval?.signatureBase64);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AlstomSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (p.endorse != null) ...[
              Text(
                'Resident engineer: ${p.endorse!.name} · ${p.endorse!.date}'
                '${p.endorse!.channel == 'qr-portal' ? ' · via ENR QR Portal' : ''}'
                '${p.endorse!.verificationCode != null ? ' · #${p.endorse!.verificationCode}' : ''}'
                '${p.endorse!.why.isNotEmpty ? ' · ${p.endorse!.why}' : ''}',
              ),
              if (resSig != null) ...[
                const SizedBox(height: 6),
                Image.memory(resSig, height: 38),
              ],
            ],
            if (p.approval != null) ...[
              const SizedBox(height: 8),
              Text(
                'Track engineering engineer: ${p.approval!.name} · ${p.approval!.date}'
                '${(p.approval!.enrRefNo ?? '').isNotEmpty ? ' · Ref ${p.approval!.enrRefNo}' : ''}'
                '${p.approval!.channel == 'qr-portal' ? ' · via ENR QR Portal' : ''}'
                '${p.approval!.verificationCode != null ? ' · #${p.approval!.verificationCode}' : ''}'
                '${p.approval!.conditions.isNotEmpty ? ' · ${p.approval!.conditions}' : ''}',
              ),
              if (trackSig != null) ...[
                const SizedBox(height: 6),
                Image.memory(trackSig, height: 38),
              ],
              if (photo != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(photo,
                      height: 150, cacheHeight: 450, fit: BoxFit.contain),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showRequestDailyWindowDialog(
    BuildContext context,
    Permit tap,
    DailyEnrWindow window,
    PtwController ctrl,
  ) async {
    final startCtrl = TextEditingController(text: window.plannedStart);
    final endCtrl = TextEditingController(text: window.plannedEnd);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            'Request Daily Window · ${PtwFormatters.fmtDateDmy(window.date)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(window.requestType),
            const SizedBox(height: AlstomSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: startCtrl,
                    decoration:
                        const InputDecoration(labelText: 'From (HH:MM) *'),
                  ),
                ),
                const SizedBox(width: AlstomSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: endCtrl,
                    decoration:
                        const InputDecoration(labelText: 'To (HH:MM) *'),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (startCtrl.text.trim().isEmpty ||
                  endCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('Send Request'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final sign = await ensureSignedForAction(
        context: context,
        ref: ref,
        action: 'daily-enr-request',
      );
      if (sign != null) {
        await ctrl.requestDailyWindow(
          tap: tap,
          windowId: window.id,
          requestedStart: startCtrl.text,
          requestedEnd: endCtrl.text,
          sign: sign,
        );
      }
    }
    startCtrl.dispose();
    endCtrl.dispose();
  }

  Future<void> _showConfirmDailyWindowDialog(
    BuildContext context,
    Permit tap,
    DailyEnrWindow window,
    PtwController ctrl,
  ) async {
    final startCtrl = TextEditingController(text: window.effectiveStart);
    final endCtrl = TextEditingController(text: window.effectiveEnd);
    final postCtrl = TextEditingController(text: window.blockPost);
    final noCtrl = TextEditingController(text: window.blockNo);
    String? bpPhoto = window.blockPhotoBase64;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final photoBytes = PtwImageHelper.decodeDataUrl(bpPhoto);
          return AlertDialog(
            title: Text(
                'Confirm Daily Window · ${PtwFormatters.fmtDateDmy(window.date)}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      '${window.requestType} · Planned: ${window.plannedStart}–${window.plannedEnd}'),
                  const SizedBox(height: AlstomSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: startCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Confirmed start (HH:MM) *'),
                        ),
                      ),
                      const SizedBox(width: AlstomSpacing.sm),
                      Expanded(
                        child: TextField(
                          controller: endCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Confirmed end (HH:MM) *'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AlstomSpacing.md),
                  TextField(
                    controller: postCtrl,
                    decoration: const InputDecoration(labelText: 'Block post'),
                  ),
                  const SizedBox(height: AlstomSpacing.md),
                  TextField(
                    controller: noCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Block permit No.'),
                  ),
                  const SizedBox(height: AlstomSpacing.md),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final img = await _pickImage();
                          if (img != null) setDialogState(() => bpPhoto = img);
                        },
                        icon: const Icon(Icons.upload_outlined, size: 18),
                        label: Text(bpPhoto == null
                            ? 'Upload block permit photo'
                            : 'Replace photo'),
                      ),
                      if (photoBytes != null) ...[
                        const SizedBox(width: 8),
                        Image.memory(photoBytes,
                            width: 48, height: 36, cacheWidth: 144, fit: BoxFit.cover),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (startCtrl.text.trim().isEmpty ||
                      endCtrl.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Confirm window'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true && context.mounted) {
      final sign = await ensureSignedForAction(
        context: context,
        ref: ref,
        action: 'daily-enr-confirm',
      );
      if (sign != null) {
        await ctrl.confirmDailyWindow(
          tap: tap,
          windowId: window.id,
          confirmedStart: startCtrl.text,
          confirmedEnd: endCtrl.text,
          blockPost: postCtrl.text,
          blockNo: noCtrl.text,
          photoBase64: bpPhoto,
          sign: sign,
        );
      }
    }
    startCtrl.dispose();
    endCtrl.dispose();
    postCtrl.dispose();
    noCtrl.dispose();
  }

  Future<void> _showSkipDailyWindowDialog(
    BuildContext context,
    Permit tap,
    DailyEnrWindow window,
    PtwController ctrl, {
    required bool cancelledByEnr,
  }) async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          cancelledByEnr
              ? 'Cancelled by ENR · ${PtwFormatters.fmtDateDmy(window.date)}'
              : 'Not used (Contractor) · ${PtwFormatters.fmtDateDmy(window.date)}',
        ),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Reason *'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (reasonCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ctrl.cancelOrSkipDailyWindow(
        tap: tap,
        windowId: window.id,
        cancelledByEnr: cancelledByEnr,
        reason: reasonCtrl.text,
      );
    }
    reasonCtrl.dispose();
  }

  Widget _buildDailyWindowsSection(
    BuildContext context,
    Permit p,
    PtwState state,
    PtwController ctrl,
    bool pm,
    DateTime now,
  ) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final windows = p.dailyWindows;

    StatusMeta winMeta(DailyEnrWindow w) {
      if (PtwEngine.isWindowOverdueHandback(w, now)) {
        return const StatusMeta('OVERDUE · Handback needed', StatusKind.bad);
      }
      return switch (w.status) {
        'planned' => const StatusMeta('Planned', StatusKind.neutral),
        'requested' => const StatusMeta('Requested (D-1)', StatusKind.wait),
        'confirmed' => const StatusMeta('Confirmed', StatusKind.open),
        'active' => const StatusMeta('Active on track', StatusKind.wait),
        'handed-back' => const StatusMeta('Line handed back', StatusKind.open),
        'cancelled-enr' => const StatusMeta('Cancelled by ENR', StatusKind.bad),
        'not-used' =>
          const StatusMeta('Not used (Contractor)', StatusKind.neutral),
        _ => StatusMeta(w.status, StatusKind.neutral),
      };
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AlstomSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < windows.length; i++) ...[
              if (i > 0) Divider(color: cs.outlineVariant, height: 18),
              () {
                final w = windows[i];
                final meta = winMeta(w);
                final isPic = state.role == PtwRole.pic;
                final canPicAct = isPic && w.status == 'planned';
                final canPmAct =
                    pm && (w.status == 'requested' || w.status == 'planned');
                // ENR can still withdraw a window after confirming it.
                final canPmCancel = canPmAct ||
                    (pm && p.status == 'open' && w.status == 'confirmed');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          PtwFormatters.fmtDateDmy(w.date),
                          style: tt.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${w.effectiveStart}–${w.effectiveEnd}',
                          style: tt.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        AlstomStatusPill(label: meta.label, kind: meta.kind),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${w.requestType}'
                      '${w.blockNo.isNotEmpty ? ' · Block ${w.blockNo} (${w.blockPost})' : ''}'
                      '${w.handbackNote.isNotEmpty ? ' · ${w.handbackNote} (${w.handbackTime})' : ''}'
                      '${w.cancelReason.isNotEmpty ? ' · ${w.cancelReason}' : ''}',
                      style: tt.bodySmall,
                    ),
                    if (canPicAct || canPmCancel) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (canPicAct) ...[
                            ElevatedButton(
                              onPressed: () async {
                                final sign = await ensureSignedForAction(
                                  context: context,
                                  ref: ref,
                                  action: 'daily-enr-request',
                                );
                                if (sign == null) return;
                                await ctrl.requestDailyWindow(
                                  tap: p,
                                  windowId: w.id,
                                  sign: sign,
                                );
                              },
                              child: const Text('Request window'),
                            ),
                            TextButton(
                              onPressed: () => _showSkipDailyWindowDialog(
                                context,
                                p,
                                w,
                                ctrl,
                                cancelledByEnr: false,
                              ),
                              child: const Text('No work'),
                            ),
                          ],
                          if (canPmAct) ...[
                            OutlinedButton(
                              onPressed: () => _showConfirmDailyWindowDialog(
                                  context, p, w, ctrl),
                              child: const Text('Confirm'),
                            ),
                          ],
                          if (canPmCancel) ...[
                            TextButton(
                              onPressed: () => _showSkipDailyWindowDialog(
                                context,
                                p,
                                w,
                                ctrl,
                                cancelledByEnr: true,
                              ),
                              child: const Text('Cancelled by ENR'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                );
              }(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBookInsSection(BuildContext context, Permit p) {
    final bis = p.bookins;
    if (bis.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(AlstomSpacing.lg),
          child: Text('No book-in yet.'),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 720) {
          return Column(
            children: [
              for (final b in bis)
                Padding(
                  padding: const EdgeInsets.only(bottom: AlstomSpacing.sm),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AlstomSpacing.mdPlus),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${PtwFormatters.fmtDateDmy(b.date)} · ${b.blockPost.isNotEmpty ? b.blockPost : '–'} (${b.blockNo.isNotEmpty ? b.blockNo : '–'})',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                              'Block: ${b.blockStart} – ${b.blockEnd} · Workers: ${b.workers}'),
                          Text(
                            'Book-in: ${PtwFormatters.fmtHm(b.inAt)} · '
                            'Go-ahead: ${b.go != null ? '${PtwFormatters.fmtHm(b.go!.timestamp)} ${b.go!.name}' : b.state == 'done' ? 'not given' : 'waiting'}',
                          ),
                          Text(
                            'Book-out: ${b.outAt != null ? PtwFormatters.fmtHm(b.outAt) : '–'}${b.late ? ' (after block end)' : ''} · '
                            'Track clear: ${b.clear ? 'Yes' : '–'} · PIC: ${b.pic}',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        }

        return Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Date')),
                DataColumn(label: Text('Block post')),
                DataColumn(label: Text('Block permit')),
                DataColumn(label: Text('Block start – end')),
                DataColumn(label: Text('Book-in')),
                DataColumn(label: Text('Go-ahead')),
                DataColumn(label: Text('Workers')),
                DataColumn(label: Text('Book-out')),
                DataColumn(label: Text('Track clear')),
                DataColumn(label: Text('PIC')),
              ],
              rows: [
                for (final b in bis)
                  DataRow(
                    cells: [
                      DataCell(Text(PtwFormatters.fmtDateDmy(b.date))),
                      DataCell(
                          Text(b.blockPost.isNotEmpty ? b.blockPost : '–')),
                      DataCell(Text(b.blockNo.isNotEmpty ? b.blockNo : '–')),
                      DataCell(Text('${b.blockStart} – ${b.blockEnd}')),
                      DataCell(Text(
                          b.inAt != null ? PtwFormatters.fmtHm(b.inAt) : '–')),
                      DataCell(Text(b.go != null
                          ? '${PtwFormatters.fmtHm(b.go!.timestamp)} ${b.go!.name}'
                          : b.state == 'done' ? 'not given' : 'waiting')),
                      DataCell(Text(b.workers)),
                      DataCell(Text(
                        '${b.outAt != null ? PtwFormatters.fmtHm(b.outAt) : '–'}'
                        '${b.late ? ' (after block end)' : ''}',
                      )),
                      DataCell(Text(b.clear ? 'Yes' : '–')),
                      DataCell(Text(b.pic)),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRenewalsSection(
    BuildContext context,
    Permit p,
    String eff,
    DateTime now,
  ) {
    final rn = PtwEngine.renewalStatus(p, now);
    final rs = p.renewals;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: rs.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(AlstomSpacing.lg),
                  child: Text('No renewal yet.'),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('#')),
                      DataColumn(label: Text('PIC')),
                      DataColumn(label: Text('No. of workers')),
                      DataColumn(label: Text('EHS')),
                      DataColumn(label: Text('Permit Manager')),
                    ],
                    rows: [
                      for (var i = 0; i < rs.length; i++)
                        DataRow(
                          cells: [
                            DataCell(Text('${i + 1}')),
                            DataCell(Text(rs[i].pic != null
                                ? '${rs[i].pic!.name} · ${PtwFormatters.fmtDateTimeShort(rs[i].pic!.timestamp)}'
                                : '–')),
                            DataCell(Text(rs[i].workers ?? '–')),
                            DataCell(Text(rs[i].ehs != null
                                ? '${rs[i].ehs!.name} · ${PtwFormatters.fmtDateTimeShort(rs[i].ehs!.timestamp)}'
                                : '–')),
                            DataCell(Text(rs[i].pm != null
                                ? '${rs[i].pm!.name} · ${PtwFormatters.fmtDateTimeShort(rs[i].pm!.timestamp)}'
                                : '–')),
                          ],
                        ),
                    ],
                  ),
                ),
        ),
        if (rn != null && (eff == 'open' || eff == 'overdue')) ...[
          const SizedBox(height: 6),
          Text(
            'Next renewal due ${PtwFormatters.fmtDateTimeShort(rn.dueMs)} · ${rn.countDoneLabel}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

extension on RenewalStatusInfo {
  String get countDoneLabel => '$doneCount of 4 done.';
}
