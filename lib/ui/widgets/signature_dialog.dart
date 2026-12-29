import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter/services.dart';

import '../../core/i18n/tr_widgets.dart';
import '../../core/services/image_compressor.dart';
import '../../core/security/pin_hasher.dart';
import '../../core/security/pin_lockout.dart';
import '../../data/models/permit_models.dart';
import '../../state/ptw_controller.dart';
import '../../theme/alstom_brand_theme.dart';
import 'alstom_widgets.dart';

/// Shows the hand-signature & 4-digit PIN dialog matching `askSig(fresh)` in `01_App/index.html`.
/// Returns `null` if the user cancels (so caller saves nothing).
Future<HandSignResult?> showAlstomSignatureDialog({
  required BuildContext context,
  required String signerName,
  required String roleCode,
  required StoredSignatureProfile? existingProfile,
  required bool forceFresh,
  required Future<void> Function(
    String imageBase64,
    String pin, {
    bool overwritePinIfExists,
  }) onPersistProfile,
}) {
  return showDialog<HandSignResult>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _SignatureDialog(
      signerName: signerName,
      roleCode: roleCode,
      existingProfile: existingProfile,
      forceFresh: forceFresh,
      onPersistProfile: onPersistProfile,
    ),
  );
}

class _SignatureDialog extends StatefulWidget {
  const _SignatureDialog({
    required this.signerName,
    required this.roleCode,
    required this.existingProfile,
    required this.forceFresh,
    required this.onPersistProfile,
  });

  final String signerName;
  final String roleCode;
  final StoredSignatureProfile? existingProfile;
  final bool forceFresh;
  final Future<void> Function(
    String imageBase64,
    String pin, {
    bool overwritePinIfExists,
  }) onPersistProfile;

  @override
  State<_SignatureDialog> createState() => _SignatureDialogState();
}

class _SignatureDialogState extends State<_SignatureDialog> {
  final List<List<Offset>> _strokes = [];
  List<Offset>? _currentStroke;
  Size _canvasSize = const Size(400, 180);

  final TextEditingController _pin1 = TextEditingController();
  final TextEditingController _pin2 = TextEditingController();

  late bool _drawMode;
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _drawMode = widget.forceFresh || widget.existingProfile == null;
  }

  @override
  void dispose() {
    _pin1.dispose();
    _pin2.dispose();
    super.dispose();
  }

  bool get _hasInk => _strokes.any((s) => s.isNotEmpty);

  void _clearPad() {
    setState(() {
      _strokes.clear();
      _currentStroke = null;
      _error = null;
    });
  }

  Future<String> _renderCroppedPngBase64() async {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = 0.0;
    var maxY = 0.0;

    for (final stroke in _strokes) {
      for (final p in stroke) {
        if (p.dx < minX) minX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy > maxY) maxY = p.dy;
      }
    }

    const pad = 10.0;
    minX = math.max(0, minX - pad);
    minY = math.max(0, minY - pad);
    maxX = math.min(_canvasSize.width, maxX + pad);
    maxY = math.min(_canvasSize.height, maxY + pad);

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

    final dotPaint = ui.Paint()
      ..color = AlstomColors.signatureInk
      ..style = ui.PaintingStyle.fill;

    for (final stroke in _strokes) {
      if (stroke.isEmpty) continue;
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 1.4, dotPaint);
      } else {
        final path = ui.Path()..moveTo(stroke.first.dx, stroke.first.dy);
        for (var i = 1; i < stroke.length; i++) {
          path.lineTo(stroke[i].dx, stroke[i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(outW, outH);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    return 'data:image/png;base64,${base64Encode(bytes)}';
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final pin = _pin1.text.trim();
    if (_drawMode && !_hasInk) {
      setState(() => _error = 'Draw your signature in the box');
      return;
    }
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _error = 'Enter a 4-digit PIN');
      return;
    }

    final prof = widget.existingProfile;
    var upgradeLegacyPin = false;
    if (prof != null) {
      final lockout = PinLockoutStore();
      final locked = await lockout.lockedFor(widget.signerName);
      if (locked != null) {
        if (!mounted) return;
        setState(() => _error =
            'Too many wrong PINs. Try again in ${_fmtWait(locked)}.');
        return;
      }
      setState(() => _submitting = true);
      final ok = PinHasher.verify(
        signerName: widget.signerName,
        pin: pin,
        stored: prof.pinHash,
      );
      if (!ok) {
        final lock = await lockout.recordFailure(widget.signerName);
        final left = await lockout.attemptsLeft(widget.signerName);
        if (!mounted) return;
        setState(() {
          _submitting = false;
          _error = lock != null
              ? 'Wrong PIN. Locked for ${_fmtWait(lock)}.'
              : 'Wrong PIN · $left attempt${left == 1 ? '' : 's'} left';
        });
        return;
      }
      await lockout.recordSuccess(widget.signerName);
      upgradeLegacyPin = PinHasher.needsUpgrade(prof.pinHash);
      if (!mounted) return;
    } else {
      if (pin != _pin2.text.trim()) {
        setState(() => _error = 'The two PINs are different');
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final imgBase64 =
        _drawMode ? await _renderCroppedPngBase64() : prof!.imageBase64;

    if (prof == null || (_drawMode && !widget.forceFresh)) {
      await widget.onPersistProfile(
        imgBase64,
        pin,
        overwritePinIfExists: upgradeLegacyPin,
      );
    } else if (upgradeLegacyPin) {
      // Re-hash a legacy unsalted PIN with PBKDF2, keeping the stored image.
      await widget.onPersistProfile(
        prof.imageBase64,
        pin,
        overwritePinIfExists: true,
      );
    }

    if (!mounted) return;
    Navigator.of(context).pop(
      HandSignResult(
        imageBase64: imgBase64,
        isHandDrawn: _drawMode,
        pin: pin,
      ),
    );
  }

  static String _fmtWait(Duration d) {
    if (d.inMinutes >= 1) {
      final m = d.inMinutes + (d.inSeconds % 60 > 0 ? 1 : 0);
      return '$m min';
    }
    return '${d.inSeconds.clamp(1, 59)} s';
  }

  @override
  Widget build(BuildContext context) {
    final prof = widget.existingProfile;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    final title = widget.forceFresh
        ? 'Sign by hand – required for this step'
        : (_drawMode
            ? (prof != null ? 'Draw a new signature' : 'Register your signature')
            : 'Confirm your signature');

    final savedBytes =
        (!_drawMode && prof != null) ? PtwImageHelper.decodeDataUrl(prof.imageBase64) : null;

    return AlertDialog(
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AlstomRadii.card),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      title: Text(title, style: tt.headlineSmall),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.forceFresh) ...[
                const AlstomBanner(
                  tone: AlstomBannerTone.warning,
                  child: Text(
                    'Issue, close and cancel need a fresh hand signature.',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: AlstomSpacing.md),
              ],
              Text(
                _drawMode
                    ? '${widget.signerName} · ${widget.roleCode} — sign inside the box with your finger or a stylus.'
                    : '${widget.signerName} · ${widget.roleCode}',
                style: tt.bodySmall,
              ),
              const SizedBox(height: AlstomSpacing.md),
              if (_drawMode)
                Container(
                  height: 185,
                  decoration: BoxDecoration(
                    color: AlstomColors.white,
                    borderRadius: BorderRadius.circular(AlstomRadii.card),
                    border: Border.all(
                      color: AlstomColors.borderMedium,
                      width: 1.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AlstomRadii.card),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        _canvasSize = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (details) {
                            setState(() {
                              _error = null;
                              final pt = details.localPosition;
                              _currentStroke = [pt];
                              _strokes.add(_currentStroke!);
                            });
                          },
                          onPanUpdate: (details) {
                            setState(() {
                              final pt = details.localPosition;
                              if (pt.dx >= 0 &&
                                  pt.dy >= 0 &&
                                  pt.dx <= _canvasSize.width &&
                                  pt.dy <= _canvasSize.height) {
                                _currentStroke?.add(pt);
                              }
                            });
                          },
                          onPanEnd: (_) => _currentStroke = null,
                          child: CustomPaint(
                            size: _canvasSize,
                            painter: _SignaturePadPainter(strokes: _strokes),
                          ),
                        );
                      },
                    ),
                  ),
                )
              else
                Container(
                  height: 120,
                  padding: const EdgeInsets.all(AlstomSpacing.sm),
                  decoration: BoxDecoration(
                    color: AlstomColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AlstomRadii.card),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: savedBytes != null
                      ? Image.memory(savedBytes, fit: BoxFit.contain)
                      : const Center(child: Text('Saved signature')),
                ),
              const SizedBox(height: AlstomSpacing.md),
              Wrap(
                spacing: AlstomSpacing.md,
                runSpacing: AlstomSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 170,
                    child: TextField(
                      controller: _pin1,
                      autofocus: !_drawMode,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: prof != null ? 'Your PIN' : 'Choose 4-digit PIN',
                        counterText: '',
                      ),
                    ),
                  ),
                  if (prof == null)
                    SizedBox(
                      width: 170,
                      child: TextField(
                        controller: _pin2,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Repeat PIN',
                          counterText: '',
                        ),
                      ),
                    ),
                  if (!_drawMode)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _drawMode = true;
                          _error = null;
                        });
                      },
                      child: const Text('Draw a new signature'),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: AlstomSpacing.sm),
                Text(
                  _error!,
                  style: tt.bodySmall?.copyWith(
                    color: AlstomColors.accessibleRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        if (_drawMode)
          OutlinedButton(
            onPressed: _submitting ? null : _clearPad,
            child: const Text('Clear'),
          ),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          child: const Text('Sign'),
        ),
      ],
    );
  }
}

class _SignaturePadPainter extends CustomPainter {
  const _SignaturePadPainter({required this.strokes});

  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AlstomColors.signatureInk
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = AlstomColors.signatureInk
      ..style = PaintingStyle.fill;

    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 1.4, dotPaint);
      } else {
        final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
        for (var i = 1; i < stroke.length; i++) {
          path.lineTo(stroke[i].dx, stroke[i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePadPainter oldDelegate) => true;
}
