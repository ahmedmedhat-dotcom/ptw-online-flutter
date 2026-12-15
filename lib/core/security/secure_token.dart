import 'dart:math';
import 'dart:typed_data';

/// Cryptographically secure random values (`Random.secure()`).
abstract final class SecureToken {
  static final Random _rng = Random.secure();

  static Uint8List randomBytes(int length) {
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = _rng.nextInt(256);
    }
    return out;
  }

  /// 256-bit URL-safe hex token for external approval links.
  static String generate({int bytes = 32}) =>
      randomBytes(bytes).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}
