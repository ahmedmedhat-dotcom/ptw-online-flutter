import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/i18n/tr_widgets.dart';
import '../../core/config/ptw_config.dart';
import '../../core/services/image_compressor.dart';
import '../../core/utils/kp_parser.dart';
import '../../data/models/permit_models.dart';
import '../../core/logging/error_log.dart';
import '../../domain/enr_link_policy.dart';
import '../../domain/ptw_engine.dart';
import '../../state/ptw_controller.dart';
import '../../theme/alstom_brand_theme.dart';
import '../widgets/alstom_qr_widget.dart';
import '../widgets/alstom_widgets.dart';
import '../widgets/pdf_preview_screen.dart';

/// Accountless, zero-PIN bilingual EN/AR External Approval Portal for ENR engineers:
/// Stage 1 (`Link #1`): Resident Engineer signs & forwards -> auto-generates `Link #2`.
/// Stage 2 (`Link #2`): Track Engineering Engineer reviews Resident endorsement & signs decision.
class EnrExternalPortalScreen extends ConsumerStatefulWidget {
  const EnrExternalPortalScreen({
    super.key,
    required this.enrPermitId,
    required this.stage,
    required this.token,
  });

  final String enrPermitId;
  final int stage; // 1 = Resident Eng. (Link #1), 2 = Track Eng. (Link #2)

  /// Link token; every view and action is checked against it.
  final String token;

  @override
  ConsumerState<EnrExternalPortalScreen> createState() =>
      _EnrExternalPortalScreenState();
}

class _EnrExternalPortalScreenState
    extends ConsumerState<EnrExternalPortalScreen> {
  // Stage 1: Resident Engineer
  final _resNameCtrl = TextEditingController();
  final _resCommentsCtrl = TextEditingController();
  final _resReturnWhyCtrl = TextEditingController();
  bool _resReturn = false;

  // Stage 2: Track Engineering Engineer
  final _trackNameCtrl = TextEditingController();
  final _enrRefNoCtrl = TextEditingController();
  final _trackCondCtrl = TextEditingController();
  String _trackDecision = 'Approved';

  // Inline signature strokes
  final List<List<Offset>> _strokes = [];
  List<Offset>? _activeStroke;
  Size _padSize = const Size(420, 165);
  bool _busy = false;
  bool _justEndorsedInStage1 = false;

  @override
  void dispose() {
    _resNameCtrl.dispose();
    _resCommentsCtrl.dispose();
    _resReturnWhyCtrl.dispose();
    _trackNameCtrl.dispose();
    _enrRefNoCtrl.dispose();
    _trackCondCtrl.dispose();
    super.dispose();
  }

  bool get _hasInk => _strokes.any((s) => s.isNotEmpty);

  void _clearPad() {
    setState(() {
      _strokes.clear();
      _activeStroke = null;
    });
  }

  Future<String> _renderSignaturePngBase64() async {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = 0.0;
    var maxY = 0.0;

    for (final s in _strokes) {
      for (final p in s) {
        if (p.dx < minX) minX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy > maxY) maxY = p.dy;
      }
    }

    const pad = 10.0;
    minX = math.max(0, minX - pad);
    minY = math.max(0, minY - pad);
    maxX = math.min(_padSize.width, maxX + pad);
    maxY = math.min(_padSize.height, maxY + pad);

    final rawW = math.max(20.0, maxX - minX);
    final rawH = math.max(20.0, maxY - minY);
    final scale = [1.0, 320.0 / rawW, 120.0 / rawH].reduce(math.min);
    final outW = math.max(1, (rawW * scale).round());
    final outH = math.max(1, (rawH * scale).round());

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
    );
    canvas.scale(scale);
    canvas.translate(-minX, -minY);

    final paint = ui.Paint()
      ..color = AlstomColors.signatureInk
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round
      ..strokeWidth = 2.6
      ..style = ui.PaintingStyle.stroke;

    for (final s in _strokes) {
      if (s.isEmpty) continue;
      if (s.length == 1) {
        canvas.drawCircle(
          s.first,
          1.4,
          ui.Paint()..color = AlstomColors.signatureInk,
        );
      } else {
        final path = ui.Path()..moveTo(s.first.dx, s.first.dy);
        for (var i = 1; i < s.length; i++) {
          path.lineTo(s[i].dx, s[i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(outW, outH);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return 'data:image/png;base64,${base64Encode(byteData!.buffer.asUint8List())}';
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ptwControllerProvider);
    final ctrl = ref.read(ptwControllerProvider.notifier);
    final enr = state.permits
        .where((x) => x.id == widget.enrPermitId)
        .firstOrNull;

    final linkCheck = EnrLinkPolicy.check(
      enr: enr,
      stage: widget.stage,
      token: widget.token,
      now: DateTime.now(),
    );
    final justSigned = _justEndorsedInStage1 && widget.stage == 1;
    if (enr == null ||
        linkCheck == EnrLinkCheck.invalid ||
        (linkCheck == EnrLinkCheck.expired && !justSigned)) {
      return EnrLinkProblemScreen(
        expired: enr != null && linkCheck == EnrLinkCheck.expired,
      );
    }

    final tap = enr.tapId != null
        ? state.permits.where((x) => x.id == enr.tapId).firstOrNull
        : null;
    final st = statusMeta(enr.status);
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final effectiveStage = widget.stage;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AlstomColors.primaryNavy,
        foregroundColor: AlstomColors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              effectiveStage == 2
                  ? 'Link #2 · Track Engineering Portal · هندسة السكة'
                  : 'Link #1 · Resident Engineer Portal · المهندس المقيم',
              style: tt.titleMedium?.copyWith(
                color: AlstomColors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${enr.number ?? enr.displayLabel} · No account or PIN needed',
              style: tt.labelSmall?.copyWith(color: Colors.white70),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PdfPreviewScreen(
                    permit: enr,
                    allPermits: state.permits,
                  ),
                ),
              );
            },
            icon: const Icon(
              Icons.picture_as_pdf_outlined,
              color: Colors.white,
              size: 18,
            ),
            label: const Text('PDF', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AlstomSpacing.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const AlstomPermitChip(type: PermitType.enr),
                    Text(
                      enr.number ?? enr.displayLabel,
                      style: tt.headlineMedium,
                    ),
                    AlstomStatusPill(label: st.label, kind: st.kind),
                  ],
                ),
                const SizedBox(height: AlstomSpacing.md),
                _buildNoticeSummaryCard(enr, tap, tt),
                const SizedBox(height: AlstomSpacing.lg),
                if (linkCheck == EnrLinkCheck.notReady)
                  _buildWaitingForStage1Card(enr, tap, tt)
                else if (linkCheck == EnrLinkCheck.valid && effectiveStage == 1)
                  _buildResidentEngineerForm(enr, ctrl, tt, cs)
                else if (enr.status == 'enr-endorsed') ...[
                  if (enr.endorse != null) ...[
                    _buildDoneEndorsementCard(enr.endorse!, tt),
                    const SizedBox(height: AlstomSpacing.md),
                  ],
                  if (linkCheck == EnrLinkCheck.valid && effectiveStage == 2)
                    _buildTrackEngineerForm(enr, ctrl, tt, cs)
                  else if (justSigned)
                    _buildLink2ReadyHandoffCard(enr, tap, tt)
                  else
                    const AlstomBanner(
                      tone: AlstomBannerTone.info,
                      child: Text(
                        'Endorsement recorded. Waiting for Track Engineering (Link #2).\n'
                        'تم تسجيل التوقيع. في انتظار هندسة السكة.',
                      ),
                    ),
                ] else
                  _buildCompletedPortalCard(enr, state.permits, tt),
                const SizedBox(height: AlstomSpacing.huge),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoticeSummaryCard(
    Permit enr,
    Permit? tap,
    TextTheme tt,
  ) {
    final workDays = enr.workingDays();
    const dayNames = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    final dayLabel = workDays.map((d) => dayNames[d] ?? '').join(', ');
    final tf = PtwEngine.enrTapFields(enr, tap);
    final track = (tf['track'] ?? enr.strField('track')).toString();
    final reqSummary = PtwEngine.enrSummaryLabel(
      enr.fields,
      trackOverride: track,
    );

    Widget row(String label, String val) {
      if (val.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: Text(label, style: tt.bodySmall)),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Text(
                val,
                style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AlstomSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Master ENR Notice Summary · ملخص الإفادة الرئيسية',
              style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const Divider(),
            row('Linked TAP / التصريح المرتبط', tap?.displayLabel ?? '–'),
            row('Requested / المطلوب', reqSummary),
            row(
              'Line & Track / الخط والسكة',
              '${tf['line'] ?? ''} · $track',
            ),
            row(
              'KP & Distance d / الكيلومتراج',
              'KP ${tf['kpFrom'] ?? ''} – ${tf['kpTo'] ?? ''} (${tf['dist'] ?? ''})',
            ),
            row('Dates / الفترة', enr.strField('dates')),
            row('Working days / أيام العمل', dayLabel),
            row('Daily Time Frame / المدة اليومية', enr.strField('times')),
            row(
              'Company / PIC · الشركة / المسؤول',
              '${enr.strField('company')} / ${enr.strField('pic')}',
            ),
            row('Description / وصف الأعمال', enr.strField('desc')),
          ],
        ),
      ),
    );
  }

  Widget _buildWaitingForStage1Card(
    Permit enr,
    Permit? tap,
    TextTheme tt,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AlstomSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AlstomBanner(
              tone: AlstomBannerTone.warning,
              child: Text(
                'Waiting for ENR Resident Engineer signature (Link #1) before Track Engineering can sign.\n'
                'في انتظار توقيع المهندس المقيم على الرابط الأول أولاً.',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLink2ReadyHandoffCard(
    Permit enr,
    Permit? tap,
    TextTheme tt,
  ) {
    final link2Url = buildEnrStage2Url(enr);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AlstomSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlstomBanner(
              tone: AlstomBannerTone.success,
              child: Text(
                'Resident Engineer signed! Link #2 for Track Engineering has been generated automatically.\n'
                'تم توقيع المهندس المقيم وتوليد الرابط الثاني لمهندس هندسة السكة تلقائياً.',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: AlstomSpacing.lg),
            Wrap(
              spacing: AlstomSpacing.lg,
              runSpacing: AlstomSpacing.md,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AlstomQrCode(data: link2Url, size: 124),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Link #2 · ENR Track Engineering',
                        style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(link2Url, style: tt.bodySmall),
                      const SizedBox(height: AlstomSpacing.md),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () {
                              Share.share(
                                buildEnrWhatsAppMessage(enr, tap, stage: 2),
                              );
                            },
                            icon: const Icon(Icons.share_outlined, size: 18),
                            label: const Text(
                              'Send Link #2 (WhatsApp) · إرسال لهندسة السكة',
                            ),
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
      ),
    );
  }

  Widget _buildSignatureBox(TextTheme tt, ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Hand Signature / التوقيع اليدوي *',
              style: tt.labelLarge,
            ),
            TextButton(
              onPressed: _busy ? null : _clearPad,
              child: const Text('Clear / مسح'),
            ),
          ],
        ),
        Container(
          height: 165,
          decoration: BoxDecoration(
            color: AlstomColors.white,
            borderRadius: BorderRadius.circular(AlstomRadii.card),
            border: Border.all(color: AlstomColors.borderMedium, width: 1.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AlstomRadii.card),
            child: LayoutBuilder(
              builder: (context, constraints) {
                _padSize = Size(constraints.maxWidth, constraints.maxHeight);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (d) {
                    setState(() {
                      _activeStroke = [d.localPosition];
                      _strokes.add(_activeStroke!);
                    });
                  },
                  onPanUpdate: (d) {
                    final pt = d.localPosition;
                    if (pt.dx >= 0 &&
                        pt.dy >= 0 &&
                        pt.dx <= _padSize.width &&
                        pt.dy <= _padSize.height) {
                      setState(() => _activeStroke?.add(pt));
                    }
                  },
                  onPanEnd: (_) => _activeStroke = null,
                  child: CustomPaint(
                    size: _padSize,
                    painter: _PortalSigPainter(strokes: _strokes),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResidentEngineerForm(
    Permit enr,
    PtwController ctrl,
    TextTheme tt,
    ColorScheme cs,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AlstomSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Part 2 · ENR Resident Engineer · المهندس المقيم',
              style: tt.headlineSmall,
            ),
            const SizedBox(height: AlstomSpacing.md),
            TextField(
              controller: _resNameCtrl,
              decoration: const InputDecoration(
                labelText: 'Resident Engineer Name / اسم المهندس المقيم *',
              ),
            ),
            const SizedBox(height: AlstomSpacing.md),
            TextField(
              controller: _resCommentsCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Comments / ملاحظات',
              ),
            ),
            const SizedBox(height: AlstomSpacing.md),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Recommend & Forward · توصية وإحالة'),
                  selected: !_resReturn,
                  selectedColor: AlstomColors.primaryNavy,
                  labelStyle: TextStyle(
                    color: !_resReturn ? AlstomColors.white : cs.onSurface,
                  ),
                  onSelected: (_) => setState(() => _resReturn = false),
                ),
                ChoiceChip(
                  label: const Text('Return · إعادة للملاحظات'),
                  selected: _resReturn,
                  selectedColor: AlstomColors.accessibleRed,
                  labelStyle: TextStyle(
                    color: _resReturn ? AlstomColors.white : cs.onSurface,
                  ),
                  onSelected: (_) => setState(() => _resReturn = true),
                ),
              ],
            ),
            if (_resReturn) ...[
              const SizedBox(height: AlstomSpacing.md),
              TextField(
                controller: _resReturnWhyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Return reason / سبب الإعادة *',
                ),
              ),
            ],
            const SizedBox(height: AlstomSpacing.md),
            _buildSignatureBox(tt, cs),
            const SizedBox(height: AlstomSpacing.lg),
            ElevatedButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      if (_resNameCtrl.text.trim().isEmpty) {
                        return _toast('Enter Resident Engineer name');
                      }
                      if (_resReturn && _resReturnWhyCtrl.text.trim().isEmpty) {
                        return _toast('Enter return reason');
                      }
                      if (!_hasInk) {
                        return _toast('Draw signature in the box');
                      }
                      setState(() => _busy = true);
                      try {
                        final sigPng = await _renderSignaturePngBase64();
                        await ctrl.endorseOrReturnEnr(
                          enr: enr,
                          residentEngineerName: _resNameCtrl.text,
                          dateIso: PtwFormatters.isoDate(),
                          comments: _resCommentsCtrl.text,
                          isReturn: _resReturn,
                          returnReason: _resReturnWhyCtrl.text,
                          signatureBase64: sigPng,
                          channel: 'qr-portal',
                          linkToken: widget.token,
                        );
                      } catch (e, st) {
                        ErrorLog.record('enr-portal.stage1', e, st);
                        if (mounted) setState(() => _busy = false);
                        return _toast(
                          'This link can no longer be signed. Ask the Permit Manager for a new link.',
                        );
                      }
                      if (mounted) {
                        setState(() {
                          _busy = false;
                          _strokes.clear();
                          if (!_resReturn) {
                            _justEndorsedInStage1 = true;
                          }
                        });
                        _toast(
                          _resReturn
                              ? 'Returned via ENR Portal'
                              : 'Endorsed · Link #2 ready for Track Engineering',
                        );
                      }
                    },
              icon: const Icon(Icons.draw_outlined),
              label: Text(
                _resReturn
                    ? 'Submit Return · إرسال الإعادة'
                    : 'Sign & Generate Link #2 · توقيع وتوليد رابط هندسة السكة',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDoneEndorsementCard(EnrEndorsement endorse, TextTheme tt) {
    final sigBytes = PtwImageHelper.decodeDataUrl(endorse.signatureBase64);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AlstomSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Part 2 · Resident Engineer Endorsement (Signed)',
              style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '${endorse.name} · ${endorse.result} · ${endorse.date}'
              '${endorse.verificationCode != null ? ' · #${endorse.verificationCode}' : ''}',
            ),
            if (endorse.comments.isNotEmpty)
              Text('Comments: ${endorse.comments}'),
            if (sigBytes != null) ...[
              const SizedBox(height: 6),
              Image.memory(sigBytes, height: 42),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTrackEngineerForm(
    Permit enr,
    PtwController ctrl,
    TextTheme tt,
    ColorScheme cs,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AlstomSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Part 3 · Track Engineering Engineer · مهندس هندسة السكة',
              style: tt.headlineSmall,
            ),
            const SizedBox(height: AlstomSpacing.md),
            TextField(
              controller: _trackNameCtrl,
              decoration: const InputDecoration(
                labelText: 'Track Engineering Engineer Name / الاسم *',
              ),
            ),
            const SizedBox(height: AlstomSpacing.md),
            TextField(
              controller: _enrRefNoCtrl,
              decoration: const InputDecoration(
                labelText: 'Official ENR Ref No. / رقم قيد الإفادة (اختياري)',
              ),
            ),
            const SizedBox(height: AlstomSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _trackDecision,
              decoration: trDecoration(const InputDecoration(
                labelText: 'Decision / القرار *',
              )),
              items: const [
                DropdownMenuItem(
                  value: 'Approved',
                  child: Text('Approved · موافق'),
                ),
                DropdownMenuItem(
                  value: 'Approved with conditions',
                  child: Text('Approved with conditions · موافق بشروط'),
                ),
                DropdownMenuItem(
                  value: 'Rejected',
                  child: Text('Rejected · مرفوض'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _trackDecision = v);
              },
            ),
            const SizedBox(height: AlstomSpacing.md),
            TextField(
              controller: _trackCondCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText:
                    'Conditions / approved dates & times · الشروط والمواعيد',
              ),
            ),
            const SizedBox(height: AlstomSpacing.md),
            _buildSignatureBox(tt, cs),
            const SizedBox(height: AlstomSpacing.lg),
            ElevatedButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      if (_trackNameCtrl.text.trim().isEmpty) {
                        return _toast('Enter Track Engineering engineer name');
                      }
                      final resName =
                          (enr.endorse?.name ?? '').trim().toLowerCase();
                      if (resName.isNotEmpty &&
                          _trackNameCtrl.text.trim().toLowerCase() == resName) {
                        return _toast(
                          'Track Engineering must be a different person from the Resident Engineer',
                        );
                      }
                      if (!_hasInk) {
                        return _toast('Draw signature in the box');
                      }
                      setState(() => _busy = true);
                      try {
                        final sigPng = await _renderSignaturePngBase64();
                        await ctrl.approveEnrExternal(
                          enr: enr,
                          engineerName: _trackNameCtrl.text,
                          dateIso: PtwFormatters.isoDate(),
                          decision: _trackDecision,
                          conditions: _trackCondCtrl.text,
                          enrRefNo: _enrRefNoCtrl.text,
                          signatureBase64: sigPng,
                          linkToken: widget.token,
                        );
                      } catch (e, st) {
                        ErrorLog.record('enr-portal.stage2', e, st);
                        if (mounted) setState(() => _busy = false);
                        return _toast(
                          'This link can no longer be signed. Ask the Permit Manager for a new link.',
                        );
                      }
                      if (mounted) {
                        setState(() {
                          _busy = false;
                          _strokes.clear();
                        });
                        _toast('ENR decision saved');
                      }
                    },
              icon: const Icon(Icons.verified_outlined),
              label: const Text('Sign & Save Decision · توقيع واعتماد القرار'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompletedPortalCard(
    Permit enr,
    List<Permit> allPermits,
    TextTheme tt,
  ) {
    final resBytes = PtwImageHelper.decodeDataUrl(enr.endorse?.signatureBase64);
    final trackBytes =
        PtwImageHelper.decodeDataUrl(enr.approval?.signatureBase64);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AlstomSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AlstomBanner(
              tone: enr.status == 'approved'
                  ? AlstomBannerTone.success
                  : AlstomBannerTone.error,
              child: Text(
                'Status: ${statusMeta(enr.status).label}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (enr.endorse != null) ...[
              const SizedBox(height: AlstomSpacing.md),
              Text(
                'Resident Engineer: ${enr.endorse!.name} · ${enr.endorse!.result}'
                '${enr.endorse!.verificationCode != null ? ' · #${enr.endorse!.verificationCode}' : ''}',
                style: tt.bodyMedium,
              ),
              if (resBytes != null) ...[
                const SizedBox(height: 6),
                Image.memory(resBytes, height: 42),
              ],
            ],
            if (enr.approval != null) ...[
              const SizedBox(height: AlstomSpacing.md),
              Text(
                'Track Engineering: ${enr.approval!.name} · ${enr.approval!.decision}'
                '${(enr.approval!.enrRefNo ?? '').isNotEmpty ? ' · Ref ${enr.approval!.enrRefNo}' : ''}'
                '${enr.approval!.verificationCode != null ? ' · #${enr.approval!.verificationCode}' : ''}',
                style: tt.bodyMedium,
              ),
              if (enr.approval!.conditions.isNotEmpty)
                Text('Conditions: ${enr.approval!.conditions}'),
              if (trackBytes != null) ...[
                const SizedBox(height: 6),
                Image.memory(trackBytes, height: 42),
              ],
            ],
            const SizedBox(height: AlstomSpacing.lg),
            Wrap(
              spacing: AlstomSpacing.md,
              runSpacing: AlstomSpacing.sm,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PdfPreviewScreen(
                          permit: enr,
                          allPermits: allPermits,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('View Official PDF'),
                ),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done · إغلاق'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PortalSigPainter extends CustomPainter {
  const _PortalSigPainter({required this.strokes});

  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AlstomColors.signatureInk
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke;

    for (final s in strokes) {
      if (s.isEmpty) continue;
      if (s.length == 1) {
        canvas.drawCircle(
          s.first,
          1.4,
          Paint()..color = AlstomColors.signatureInk,
        );
      } else {
        final path = Path()..moveTo(s.first.dx, s.first.dy);
        for (var i = 1; i < s.length; i++) {
          path.lineTo(s[i].dx, s[i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PortalSigPainter oldDelegate) => true;
}

/// Shown for unknown, tampered, expired or already-replaced ENR links.
/// Deliberately reveals nothing about the permit.
class EnrLinkProblemScreen extends StatelessWidget {
  const EnrLinkProblemScreen({super.key, this.expired = false});

  final bool expired;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AlstomColors.primaryNavy,
        foregroundColor: AlstomColors.white,
        title: const Text('ENR External Portal'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AlstomSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: AlstomBanner(
              tone: AlstomBannerTone.warning,
              child: Text(
                expired
                    ? 'This approval link has expired. Ask the Permit Manager to re-issue it.\n'
                        'انتهت صلاحية رابط التوقيع. برجاء طلب رابط جديد من مدير التصاريح.'
                    : 'This approval link is not valid on this device, or it was replaced by a newer link.\n'
                        'رابط التوقيع غير صالح أو تم استبداله برابط أحدث.',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
