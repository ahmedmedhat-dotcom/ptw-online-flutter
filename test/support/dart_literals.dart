/// The string literals of Dart source: adjacent literals joined, each
/// interpolation shown as `{}` (literals inside it are listed too).
Set<String> dartLiterals(String s) => _Scan(s).run();

class _Scan {
  _Scan(this.s);

  final String s;
  final List<(int end, StringBuffer text)> out = [];

  Set<String> run() {
    code(0);
    return {for (final o in out) o.$2.toString()};
  }

  static final _word = RegExp(r'\w');
  static final _unicode = RegExp(r'\\u\{?([0-9A-Fa-f]+)\}?');
  static final _name = RegExp(r'\$\w+');

  (int, String) string(int i) {
    final raw = s[i] == 'r';
    if (raw) i++;
    final three = s.startsWith("'''", i) || s.startsWith('"""', i);
    final q = s.substring(i, i + (three ? 3 : 1));
    i += q.length;
    final t = StringBuffer();
    while (!s.startsWith(q, i)) {
      if (s[i] == r'\' && !raw) {
        final u = _unicode.matchAsPrefix(s, i);
        if (u != null) {
          t.writeCharCode(int.parse(u[1]!, radix: 16));
          i = u.end;
        } else {
          t.write(s[i + 1] == 'n' ? '\n' : s[i + 1]);
          i += 2;
        }
      } else if (s[i] == r'$' && !raw) {
        i = s[i + 1] == '{' ? code(i + 2) + 1 : _name.matchAsPrefix(s, i)!.end;
        t.write('{}');
      } else {
        t.write(s[i++]);
      }
    }
    return (i + q.length, t.toString());
  }

  /// Reads code up to the `}` that closes it (or the end of the file).
  int code(int i) {
    var depth = 0;
    int? last;
    while (i < s.length) {
      if (s.startsWith('//', i)) {
        final end = s.indexOf('\n', i);
        i = end < 0 ? s.length : end;
        continue;
      }
      final c = s[i];
      final isRaw = c == 'r' &&
          i + 1 < s.length &&
          (s[i + 1] == "'" || s[i + 1] == '"') &&
          !_word.hasMatch(s[i - 1]);
      if (c == "'" || c == '"' || isRaw) {
        final start = i;
        final (end, text) = string(i);
        i = end;
        if (last != null &&
            s.substring(out[last].$1, start).trim().isEmpty) {
          out[last] = (end, out[last].$2..write(text));
        } else {
          last = out.length;
          out.add((end, StringBuffer(text)));
        }
        continue;
      }
      if (c == '{') depth++;
      if (c == '}' && depth-- == 0) return i;
      i++;
    }
    return i;
  }
}
