import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../utils/hash_utils.dart';
import 'secure_token.dart';

/// Salted PBKDF2-HMAC-SHA256 hashing for the 4-digit signature PIN.
///
/// Stored format: `pbkdf2$<iterations>$<saltHex>$<hashHex>`.
/// Legacy profiles (prototype `h53` hex hashes) are still verified so existing
/// users keep working; callers should re-hash them on the next successful
/// verification (see [needsUpgrade]).
///
/// A 4-digit PIN only has 10,000 values, so the KDF slows offline guessing but
/// cannot make it infeasible on its own. The on-device lockout
/// (`PinLockoutStore`) and, eventually, server-side verification are the
/// primary defences.
abstract final class PinHasher {
  static const String _prefix = 'pbkdf2';
  static const int defaultIterations = 20000;
  static const int _saltBytes = 16;
  static const int _keyBytes = 32;

  static String hash(String pin, {int iterations = defaultIterations, Uint8List? salt}) {
    final s = salt ?? SecureToken.randomBytes(_saltBytes);
    final dk = pbkdf2(utf8.encode(pin), s, iterations, _keyBytes);
    return '$_prefix\$$iterations\$${_hex(s)}\$${_hex(dk)}';
  }

  /// Verifies [pin] for [signerName] against [stored] (new or legacy format).
  static bool verify({
    required String signerName,
    required String pin,
    required String stored,
  }) {
    if (stored.startsWith('$_prefix\$')) {
      final parts = stored.split('\$');
      if (parts.length != 4) return false;
      final iterations = int.tryParse(parts[1]);
      if (iterations == null || iterations < 1 || iterations > 1000000) {
        return false;
      }
      final salt = _unhex(parts[2]);
      final expected = _unhex(parts[3]);
      if (salt == null || expected == null || expected.isEmpty) return false;
      final dk = pbkdf2(utf8.encode(pin), salt, iterations, expected.length);
      return constantTimeEquals(dk, expected);
    }
    if (stored.isEmpty) return false;
    final legacy = PtwHashUtils.pinHash(signerName, pin);
    return constantTimeEquals(utf8.encode(legacy), utf8.encode(stored));
  }

  /// True when [stored] uses the legacy unsalted prototype hash.
  static bool needsUpgrade(String stored) => !stored.startsWith('$_prefix\$');

  static Uint8List pbkdf2(List<int> password, List<int> salt, int iterations, int keyLength) {
    final hmac = Hmac(sha256, password);
    const hLen = 32;
    final blocks = (keyLength + hLen - 1) ~/ hLen;
    final out = BytesBuilder(copy: false);
    for (var i = 1; i <= blocks; i++) {
      final block = Uint8List(salt.length + 4)
        ..setRange(0, salt.length, salt)
        ..[salt.length] = (i >> 24) & 0xff
        ..[salt.length + 1] = (i >> 16) & 0xff
        ..[salt.length + 2] = (i >> 8) & 0xff
        ..[salt.length + 3] = i & 0xff;
      var u = Uint8List.fromList(hmac.convert(block).bytes);
      final t = Uint8List.fromList(u);
      for (var j = 1; j < iterations; j++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (var k = 0; k < t.length; k++) {
          t[k] ^= u[k];
        }
      }
      out.add(t);
    }
    return Uint8List.sublistView(out.takeBytes(), 0, keyLength);
  }

  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static String _hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static Uint8List? _unhex(String s) {
    if (s.length.isOdd) return null;
    final out = Uint8List(s.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      final v = int.tryParse(s.substring(i * 2, i * 2 + 2), radix: 16);
      if (v == null) return null;
      out[i] = v;
    }
    return out;
  }
}
