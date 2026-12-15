import 'package:barcode/barcode.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../core/config/ptw_config.dart';
import '../../data/models/permit_models.dart';
import '../../domain/enr_link_policy.dart';
import '../../domain/ptw_engine.dart';
import '../../theme/alstom_brand_theme.dart';

/// Public address of the deployed app. On the web the current origin/path is
/// used, so links keep working on a custom domain or localhost.
const String kDefaultPublicAppUrl =
    'https://ahmedmedhat-dotcom.github.io/ptw-online-flutter/';

String enrPortalBaseUrl() {
  if (!kIsWeb) return kDefaultPublicAppUrl;
  final b = Uri.base;
  return '${b.scheme}://${b.authority}${b.path}';
}

String _buildEnrStageUrl(Permit enr, int stage) {
  final no = Uri.encodeComponent(enr.number ?? enr.id);
  final token = Uri.encodeComponent(EnrLinkPolicy.tokenFor(enr, stage));
  return '${enrPortalBaseUrl()}#/enr-approve?stage=$stage&no=$no&token=$token';
}

String buildEnrStage1Url(Permit enr) => _buildEnrStageUrl(enr, 1);

String buildEnrStage2Url(Permit enr) => _buildEnrStageUrl(enr, 2);

/// Returns Stage 2 link once endorsed by the Resident Engineer, otherwise Stage 1 link.
String buildEnrPortalUrl(Permit enr) {
  if (enr.status == 'enr-endorsed' &&
      enr.strField('stage2Token').isNotEmpty) {
    return buildEnrStage2Url(enr);
  }
  return buildEnrStage1Url(enr);
}

/// Builds a clean bilingual WhatsApp-ready message for Stage 1 or Stage 2 ENR engineers.
String buildEnrWhatsAppMessage(
  Permit enr,
  Permit? tap, {
  required int stage,
}) {
  final proj = kProjects[enr.project]!;
  final url = stage == 2 ? buildEnrStage2Url(enr) : buildEnrStage1Url(enr);
  final track = tap?.strField('track') ?? enr.strField('track');
  final reqSummary = PtwEngine.enrSummaryLabel(
    enr.fields,
    trackOverride: track,
  );
  final kpLine = tap != null
      ? 'KP ${tap.strField('kpFrom')} – ${tap.strField('kpTo')} (${tap.strField('line')})'
      : '';

  if (stage == 2) {
    final resName = enr.endorse?.name ?? 'Resident Engineer';
    return 'ALSTOM PTW Online (${proj.prefix}) – Track Engineering Approval\n'
        'تحية طيبة مهندس هندسة السكة، برجاء مراجعة وتوقيع الإفادة رقم ${enr.number ?? enr.displayLabel}\n'
        '• Requested: $reqSummary\n'
        '${kpLine.isNotEmpty ? '• Location: $kpLine\n' : ''}'
        '• Dates: ${enr.strField('dates')} (${enr.strField('times')})\n'
        '• Endorsed by Resident Eng.: $resName\n'
        'رابط التوقيع المباشر (بدون حساب):\n$url';
  }

  return 'ALSTOM PTW Online (${proj.prefix}) – Resident Engineer Review\n'
      'تحية طيبة السيد المهندس المقيم، برجاء مراجعة وتوصية الإفادة رقم ${enr.number ?? enr.displayLabel}\n'
      '• Requested: $reqSummary\n'
      '${kpLine.isNotEmpty ? '• Location: $kpLine\n' : ''}'
      '• Dates: ${enr.strField('dates')} (${enr.strField('times')})\n'
      '• Company / PIC: ${enr.strField('company')} / ${enr.strField('pic')}\n'
      'رابط التوقيع المباشر (بدون حساب):\n$url';
}

/// Pure-Dart vector QR code widget with zero platform-view dependencies.
class AlstomQrCode extends StatelessWidget {
  const AlstomQrCode({
    super.key,
    required this.data,
    this.size = 156,
    this.foregroundColor = AlstomColors.primaryNavy,
  });

  final String data;
  final double size;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size + 16,
      height: size + 16,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AlstomColors.white,
        borderRadius: BorderRadius.circular(AlstomRadii.card),
        border: Border.all(color: AlstomColors.borderLight),
      ),
      child: CustomPaint(
        size: Size.square(size),
        painter: _QrPainter(
          data: data,
          size: size,
          color: foregroundColor,
        ),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter({
    required this.data,
    required this.size,
    required this.color,
  });

  final String data;
  final double size;
  final Color color;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final ops = Barcode.qrCode().make(
      data,
      width: canvasSize.width,
      height: canvasSize.height,
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    for (final op in ops) {
      if (op.width <= 0 || op.height <= 0) continue;
      canvas.drawRect(
        Rect.fromLTWH(op.left, op.top, op.width, op.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.size != size ||
      oldDelegate.color != color;
}
