import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';

import '../../data/models/permit_models.dart';
import '../../theme/alstom_brand_theme.dart';

/// Builds the shareable external ENR approval portal link for a Master ENR Notice.
String buildEnrPortalUrl(Permit enr) {
  final no = Uri.encodeComponent(enr.number ?? enr.id);
  final token = Uri.encodeComponent(enr.strField('portalToken'));
  return 'https://ahmedmedhat-dotcom.github.io/ptw-online-flutter/#/enr-approve?no=$no&token=$token';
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
