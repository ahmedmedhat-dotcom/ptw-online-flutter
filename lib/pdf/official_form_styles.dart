import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Frozen official paper-form styling matching `05_Official_Forms_and_Procedure/`
/// and `#sheet` / `.page` in `01_App/index.html`.
/// DO NOT restyle with app brand colors.
abstract final class OfficialFormStyles {
  static const PdfColor navyBar = PdfColor.fromInt(0xFF142846);
  /// Title bars of the SWAP and of the ENR Notice.
  static const PdfColor swapBar = PdfColor.fromInt(0xFF6B2FB3);
  static const PdfColor enrBar = PdfColor.fromInt(0xFFC72618);
  static const PdfColor noteText = PdfColor.fromInt(0xFF7A2E0E);
  static const PdfColor dataBlue = PdfColor.fromInt(0xFF0B3D91);
  static const PdfColor verifyBlue = PdfColor.fromInt(0xFF1D3FBF);
  static const PdfColor lightBlue = PdfColor.fromInt(0xFFF3F5FD);
  static const PdfColor greyHeader = PdfColor.fromInt(0xFFF3F5FD);
  static const PdfColor noteYellow = PdfColor.fromInt(0xFFFEEFC7);
  static const PdfColor cellBorder = PdfColor.fromInt(0xFF9DB0C8);
  static const PdfColor hdrBorder = PdfColor.fromInt(0xFFBFBFBF);
  static const PdfColor black = PdfColors.black;
  static const PdfColor white = PdfColors.white;

  static final pw.EdgeInsets pageMargin = pw.EdgeInsets.fromLTRB(
    14 * PdfPageFormat.mm,
    9 * PdfPageFormat.mm,
    14 * PdfPageFormat.mm,
    8 * PdfPageFormat.mm,
  );

  static pw.TextStyle baseText({
    double size = 8.0,
    bool bold = false,
    bool italic = false,
    PdfColor color = black,
  }) {
    return pw.TextStyle(
      fontSize: size,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      fontStyle: italic ? pw.FontStyle.italic : pw.FontStyle.normal,
      color: color,
      lineSpacing: 1.2,
    );
  }

  static pw.TextStyle valueText({double size = 8.0, bool bold = true}) =>
      baseText(size: size, bold: bold, color: dataBlue);

  static pw.TextStyle smallText({
    bool bold = false,
    bool italic = false,
    PdfColor color = black,
  }) =>
      baseText(size: 7.2, bold: bold, italic: italic, color: color);

  static pw.TextStyle verifyText({pw.Font? monoFont}) => pw.TextStyle(
        font: monoFont,
        fontSize: 6.2,
        color: verifyBlue,
      );
}
