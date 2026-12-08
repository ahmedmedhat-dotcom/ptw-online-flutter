import 'dart:math' as math;

/// Parsing and formatting utilities matching `kp()`, `fmtD()`, `fmtT()`, `hm()`, `today()`.
abstract final class PtwFormatters {
  static final RegExp _kpPattern = RegExp(r'(\d+)\s*\+\s*(\d+)');
  static final math.Random _rng = math.Random();

  /// Parses rail Kilometre Point (`12+300` -> `12300.0`).
  static double parseKpMeters(String? raw) {
    final s = (raw ?? '').trim();
    if (s.isEmpty) return 0;
    final m = _kpPattern.firstMatch(s);
    if (m != null) {
      final km = int.tryParse(m.group(1) ?? '0') ?? 0;
      final meters = int.tryParse(m.group(2) ?? '0') ?? 0;
      return (km * 1000 + meters).toDouble();
    }
    return double.tryParse(s) ?? 0;
  }

  static String pad2(int n) => n.toString().padLeft(2, '0');

  /// Returns `YYYY-MM-DD` for [date] (defaults to `DateTime.now()`).
  static String isoDate([DateTime? date]) {
    final d = date ?? DateTime.now();
    return '${d.year}-${pad2(d.month)}-${pad2(d.day)}';
  }

  /// Converts `YYYY-MM-DD` to `DD/MM/YYYY` or `'–'`.
  static String fmtDateDmy(String? iso, {String fallback = '–'}) {
    if (iso == null || iso.trim().isEmpty) return fallback;
    final parts = iso.trim().split('-');
    if (parts.length != 3) return iso;
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }

  /// Formats epoch ms to `DD/MM/YYYY`.
  static String fmtEpochDmy(int? ms) {
    if (ms == null) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${pad2(d.day)}/${pad2(d.month)}/${d.year}';
  }

  /// Formats epoch ms to `DD/MM HH:MM`.
  static String fmtDateTimeShort(int? ms) {
    if (ms == null) return '–';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${pad2(d.day)}/${pad2(d.month)} ${pad2(d.hour)}:${pad2(d.minute)}';
  }

  /// Formats epoch ms to `HH:MM`.
  static String fmtHm(int? ms) {
    if (ms == null) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${pad2(d.hour)}:${pad2(d.minute)}';
  }

  static String generateUid() {
    const chars = '0123456789abcdefghijklmnopqrstuvwxyz';
    final buf = StringBuffer();
    for (var i = 0; i < 8; i++) {
      buf.write(chars[_rng.nextInt(chars.length)]);
    }
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final tail = ts.length > 4 ? ts.substring(ts.length - 4) : ts;
    buf.write(tail);
    return buf.toString();
  }

  static String generateRequestRef() {
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
    final tail = ts.length > 5 ? ts.substring(ts.length - 5) : ts.padLeft(5, '0');
    return 'R$tail';
  }
}
