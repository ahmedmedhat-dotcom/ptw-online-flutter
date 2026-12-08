import 'dart:convert';

/// 53-bit deterministic hash matching `h53`, `pinH`, and `vcode` in `01_App/index.html`.
/// Prototype-level hashing using 32-bit masked multiplication (`Math.imul` equivalent).
abstract final class PtwHashUtils {
  static const int _mask32 = 0xFFFFFFFF;

  static int _imul(int a, int b) {
    final aLow = a & 0xFFFF;
    final aHigh = (a >>> 16) & 0xFFFF;
    final bLow = b & 0xFFFF;
    final bHigh = (b >>> 16) & 0xFFFF;
    final low = aLow * bLow;
    final mid = ((aHigh * bLow) + (aLow * bHigh)) & 0xFFFF;
    return (low + (mid << 16)) & _mask32;
  }

  static String h53(String str, {int seed = 0}) {
    var a = (0xdeadbeef ^ seed) & _mask32;
    var b = (0x41c6ce57 ^ seed) & _mask32;
    for (var i = 0; i < str.length; i++) {
      final c = str.codeUnitAt(i);
      a = _imul(a ^ c, 2654435761);
      b = _imul(b ^ c, 1597334677);
    }
    a = (_imul(a ^ (a >>> 16), 2246822507) ^ _imul(b ^ (b >>> 13), 3266489909)) &
        _mask32;
    b = (_imul(b ^ (b >>> 16), 2246822507) ^ _imul(a ^ (a >>> 13), 3266489909)) &
        _mask32;

    final combined = BigInt.from(4294967296) * BigInt.from(2097151 & b) +
        BigInt.from(a & _mask32);
    return combined.toRadixString(16).toUpperCase().padLeft(14, '0');
  }

  static String pinHash(String name, String pin) {
    return h53('pin|${name.trim().toLowerCase()}|$pin', seed: 7);
  }

  static String verificationCode({
    required Map<String, dynamic> formFields,
    required String signerName,
    required String signerRole,
    required int timestampMs,
  }) {
    final hash = h53(
      '${jsonEncode(formFields)}|$signerName|$signerRole|$timestampMs',
    );
    return hash.length >= 6 ? hash.substring(hash.length - 6) : hash;
  }
}
