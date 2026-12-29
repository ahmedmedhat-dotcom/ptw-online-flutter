import 'package:bidi/bidi.dart' as bidi;
import 'package:pdf/widgets.dart' as pw;

import '../core/i18n/tr.dart';

/// Arabic typed by users, on forms printed in English. The builders import
/// `widgets.dart` with `hide Text, TextSpan` and get these instead.

const _ltrMark = '\u200E';

/// "0100 000 0001" stays one number, in its order, when the line runs from
/// right to left.
String _keepNumbers(String s) =>
    s.replaceAllMapped(numberRun, (m) => '$_ltrMark${m[0]!}');

/// [s] as drawn from left to right: Arabic letters joined and reordered.
String visualArabic(String s) {
  if (!hasArabic(s)) return s;
  return s.split('\n').map((line) {
    if (!hasArabic(line)) return line;
    return [
      for (final p in bidi.BidiString.fromLogical(_keepNumbers(line)).paragraphs)
        String.fromCharCodes(p.bidiText),
    ].join().replaceAll(_ltrMark, '');
  }).join('\n');
}

class Text extends pw.StatelessWidget {
  Text(this.text, {this.style, this.textAlign, this.maxLines, this.overflow});

  final String text;
  final pw.TextStyle? style;
  final pw.TextAlign? textAlign;
  final int? maxLines;
  final pw.TextOverflow? overflow;

  @override
  pw.Widget build(pw.Context context) {
    if (!hasArabic(text)) {
      return pw.Text(text,
          style: style,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: overflow);
    }
    // The library breaks Arabic into single letters when a line also has
    // Latin letters or numbers, so words are placed here, from the right.
    final size = (style ?? pw.Theme.of(context).defaultTextStyle).fontSize ?? 8;
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final line in text.split('\n'))
          pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Wrap(
              spacing: size * 0.28,
              runSpacing: 1,
              crossAxisAlignment: pw.WrapCrossAlignment.end,
              children: [
                for (final w in arabicWords(line))
                  pw.Padding(
                    // Same base line: the Arabic font goes lower.
                    padding: pw.EdgeInsets.only(
                        bottom: hasArabic(w) ? 0 : size * 0.39),
                    child: pw.Text(
                      visualArabic(w),
                      style: style,
                      textDirection: pw.TextDirection.ltr,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The words of [line] in reading order; neighbours without Arabic letters
/// ("KP 12+300", "0100 000 0001") stay together, read from left to right.
List<String> arabicWords(String line) {
  final out = <String>[];
  var latin = false;
  for (final w in line.split(RegExp(r'\s+')).where((w) => w.isNotEmpty)) {
    final isLatin = !hasArabic(w) && RegExp('[A-Za-z0-9]').hasMatch(w);
    if (isLatin && latin) {
      out.last = '${out.last} $w';
    } else {
      out.add(w);
    }
    latin = isLatin;
  }
  return out;
}

class TextSpan extends pw.TextSpan {
  TextSpan({super.style, String? text, super.children})
      : super(text: text == null ? null : visualArabic(text));
}
