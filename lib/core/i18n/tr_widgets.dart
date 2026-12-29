import 'package:flutter/material.dart' as m;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Text;

import 'tr.dart';

/// Screens import `material.dart` with `hide Text, TextField` and use these
/// instead: the same widgets, translated when the screens are in Arabic.
const kArabicFont = 'NotoNaskhArabic';

bool _isArabic(BuildContext context) =>
    Localizations.maybeLocaleOf(context)?.languageCode == 'ar';

/// Letter spacing would break the joined Arabic letters.
const _arabicStyle =
    TextStyle(letterSpacing: 0, fontFamilyFallback: [kArabicFont]);

/// The first letter of the text is Arabic.
final _startsArabic = RegExp(r'^[^A-Za-z\u0600-\u06FF]*[\u0600-\u06FF]');

class Text extends StatelessWidget {
  const Text(
    String this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.overflow,
    this.maxLines,
    this.softWrap,
    this.typed = false,
  }) : span = null;

  const Text.rich(
    InlineSpan this.span, {
    super.key,
    this.style,
    this.textAlign,
    this.overflow,
    this.maxLines,
    this.softWrap,
  })  : data = null,
        typed = false;

  final String? data;
  final InlineSpan? span;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextOverflow? overflow;
  final int? maxLines;
  final bool? softWrap;

  /// Written by a user: shown as it is, never translated.
  final bool typed;

  @override
  Widget build(BuildContext context) {
    final arabicUi = _isArabic(context);
    final shown = data == null ? span!.toPlainText() : (typed ? data! : tr(data!));
    final arabicText = hasArabic(shown);
    final s = arabicUi || arabicText
        ? (style ?? const TextStyle()).merge(_arabicStyle)
        : style;
    // A text without Arabic letters (number, name, time range) reads from
    // left to right, but stays on the right side of the screen.
    // On the English screen a sentence that starts in Arabic still reads from
    // right to left, or its words are shuffled around the numbers in it.
    final arabicSentence =
        !arabicUi && data != null && _startsArabic.hasMatch(shown);
    final direction = !arabicUi
        ? (arabicSentence ? TextDirection.rtl : null)
        : arabicText || span != null
            ? TextDirection.rtl
            : TextDirection.ltr;
    final align = textAlign ??
        (arabicUi
            ? DefaultTextStyle.of(context).textAlign ?? TextAlign.right
            : arabicSentence
                ? DefaultTextStyle.of(context).textAlign ?? TextAlign.left
                : null);
    if (span != null) {
      return m.Text.rich(
        arabicUi ? _trSpan(span!) : span!,
        style: s,
        textAlign: align,
        textDirection: direction,
        overflow: overflow,
        maxLines: maxLines,
        softWrap: softWrap,
      );
    }
    return m.Text(
      arabicText ? isolateNumbers(shown) : shown,
      style: s,
      textAlign: align,
      textDirection: direction,
      overflow: overflow,
      maxLines: maxLines,
      softWrap: softWrap,
    );
  }

  static InlineSpan _trSpan(InlineSpan span) => span is! TextSpan
      ? span
      : TextSpan(
          text: span.text == null ? null : isolateNumbers(tr(span.text!)),
          style: span.style,
          recognizer: span.recognizer,
          children: [for (final c in span.children ?? const []) _trSpan(c)],
        );
}

/// [d] with its texts translated.
m.InputDecoration trDecoration(m.InputDecoration d) => d.copyWith(
      labelText: trN(d.labelText),
      hintText: trN(d.hintText),
      helperText: trN(d.helperText),
      errorText: trN(d.errorText),
    );

class TextField extends StatelessWidget {
  const TextField({
    super.key,
    this.controller,
    this.focusNode,
    this.textCapitalization = TextCapitalization.none,
    this.decoration = const m.InputDecoration(),
    this.keyboardType,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.enabled,
    this.readOnly = false,
    this.obscureText = false,
    this.autofocus = false,
    this.textAlign,
    this.style,
    this.autofillHints,
    this.inputFormatters,
    this.onTap,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final TextCapitalization textCapitalization;
  final m.InputDecoration decoration;
  final TextInputType? keyboardType;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final bool? enabled;
  final bool readOnly;
  final bool obscureText;
  final bool autofocus;
  final TextAlign? textAlign;
  final TextStyle? style;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    if (controller == null) return _field(context, '');
    return ValueListenableBuilder(
      valueListenable: controller!,
      builder: (context, value, _) => _field(context, value.text),
    );
  }

  Widget _field(BuildContext context, String text) {
    final arabicUi = _isArabic(context);
    final arabicText = hasArabic(text);
    return m.TextField(
      controller: controller,
      focusNode: focusNode,
      textCapitalization: textCapitalization,
      decoration: arabicUi ? trDecoration(decoration) : decoration,
      keyboardType: keyboardType,
      maxLines: maxLines,
      minLines: minLines,
      maxLength: maxLength,
      enabled: enabled,
      readOnly: readOnly,
      obscureText: obscureText,
      autofocus: autofocus,
      style: arabicUi || arabicText
          ? (style ?? const TextStyle()).merge(_arabicStyle)
          : style,
      // Phone numbers, KPs and times are typed and read from left to right.
      textDirection: arabicText
          ? TextDirection.rtl
          : text.isEmpty
              ? null
              : TextDirection.ltr,
      textAlign: textAlign ??
          (arabicUi || arabicText ? TextAlign.right : TextAlign.start),
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      onTap: onTap,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
  }
}
