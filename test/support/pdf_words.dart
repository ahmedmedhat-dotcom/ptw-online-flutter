import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:alstom_ptw_online/pdf/form_shared.dart';
import 'package:pdf/widgets.dart' as pw;

/// Logos and fonts for forms built in tests (no asset bundle).
PdfLogoBundle testPdfLogos() {
  pw.Font font(String f) =>
      pw.Font.ttf(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync()));
  final logo = pw.MemoryImage(File('assets/logos/alstom.png').readAsBytesSync());
  return PdfLogoBundle(
    alstom: logo,
    rowad: logo,
    cp: logo,
    theme: pw.ThemeData.withFont(
      base: font('Roboto-Regular.ttf'),
      bold: font('Roboto-Bold.ttf'),
      italic: font('Roboto-Italic.ttf'),
      boldItalic: font('Roboto-BoldItalic.ttf'),
      fontFallback: [font('NotoNaskhArabic-Regular.ttf')],
    ),
  );
}

/// How many pieces of text the PDF draws (at least one per word).
int pdfWords(List<int> bytes) {
  final text = latin1.decode(bytes);
  var n = 0;
  for (final m in RegExp(r'stream\r?\n').allMatches(text)) {
    if (text.substring(m.start - 3, m.start) == 'end') continue;
    final end = text.indexOf('endstream', m.end);
    try {
      final body = latin1.decode(zlib.decode(bytes.sublist(m.end, end)));
      n += RegExp(r'\bTJ\b').allMatches(body).length;
    } on FormatException {
      continue; // not a compressed page (an image or a font)
    }
  }
  return n;
}
