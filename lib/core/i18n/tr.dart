import 'arabic.dart';

/// The language of the screens. Data, the register, the CSV and the official
/// PDF forms always stay in English: only what is shown is translated.
abstract final class AppLang {
  static bool isArabic = false;
}

final _arabicLetter = RegExp(r'[\u0600-\u06FF\uFB50-\uFEFC]');

bool hasArabic(String s) => _arabicLetter.hasMatch(s);

String? trN(String? s) => s == null ? null : tr(s);

/// [s] in the language of the screens. Text without a translation (names,
/// numbers, what users typed) comes back as it is.
String tr(String s) {
  if (!AppLang.isArabic || s.trim().isEmpty) return s;
  final known = _cache[s];
  if (known != null) return known;
  if (_cache.length > 5000) _cache.clear();
  return _cache[s] = _translate(s, 0) ?? s;
}

final Map<String, String> _cache = {};

final Map<String, String> _byLowerCase = {
  for (final e in kArabic.entries) e.key.toLowerCase(): e.value,
};

typedef _Template = (RegExp pattern, String arabic);

/// Sentences with values (`{}`), the most specific first.
final List<_Template> _templates = () {
  final keys = kArabic.keys.where((k) => k.contains('{}')).toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  return [
    for (final k in keys)
      (
        RegExp(
            // "{}m", "{} h": a number, or a typed "equipment room" matches.
            '^${k.split('{}').map(RegExp.escape).join(_unit.hasMatch(k) ? r'(\d+)' : '(.*?)')}\$',
            dotAll: true),
        kArabic[k]!,
      ),
  ];
}();

final _unit = RegExp(r'^(\{\} ?(h|m|min) ?)+$');

final _hole = RegExp(r'\{(\d*)\}');

String? _translate(String s, int depth) {
  final exact = kArabic[s] ?? _byLowerCase[s.toLowerCase()];
  if (exact != null) return exact;
  if (depth > 4) return null;
  if (s.endsWith(' *')) {
    final t = _translate(s.substring(0, s.length - 2), depth + 1);
    return t == null ? null : '$t *';
  }
  for (final (pattern, arabic) in _templates) {
    final m = pattern.firstMatch(s);
    if (m == null) continue;
    var next = 1;
    return arabic.replaceAllMapped(_hole, (h) {
      final n = h[1]!.isEmpty ? next++ : int.parse(h[1]!) + 1;
      final v = m[n]!;
      return _translate(v, depth + 1) ?? _isolate(v);
    });
  }
  for (final sep in ['\n', ' · ']) {
    if (!s.contains(sep)) continue;
    final parts = [
      for (final x in s.split(sep)) (x, _translate(x, depth + 1)),
    ];
    if (parts.every((p) => p.$2 == null)) return null;
    return parts.map((p) => p.$2 ?? _isolate(p.$1)).join(sep);
  }
  if (s.contains(', ')) {
    // A list of choices: all of them known, or it is text typed by a user.
    final parts = [for (final x in s.split(', ')) _translate(x, depth + 1)];
    return parts.contains(null) ? null : parts.join('، ');
  }
  return null;
}

const _ltrMark = '\u200E';

/// Keeps a left-to-right value (`08:00–14:00`, `CL1-TAP-0001`) in one piece
/// and in its order inside an Arabic sentence.
String _isolate(String v) =>
    v.trim().length < 2 || hasArabic(v) ? v : '$_ltrMark$v$_ltrMark';

/// A phone number, KP or time range.
final numberRun = RegExp(r'[+\d][\d\s+:.\-–/]*\d');

/// Numbers typed inside Arabic text keep their left-to-right order.
String isolateNumbers(String s) => hasArabic(s)
    ? s.replaceAllMapped(numberRun, (m) => '$_ltrMark${m[0]}$_ltrMark')
    : s;
