import 'package:shared_preferences/shared_preferences.dart';

import 'secure_token.dart';

/// Device secret used to key verification `#CODE`s (HMAC-SHA256), so a code
/// cannot be reproduced by someone who only knows the algorithm.
///
/// Until a backend exists the key lives on the device; with a backend it must
/// move server-side and codes be issued/verified there.
abstract final class SigningKeyStore {
  static const String storageKey = 'ptw.sigkey';

  static Future<String> loadOrCreate() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(storageKey);
    if (existing != null && RegExp(r'^[0-9a-f]{64}$').hasMatch(existing)) {
      return existing;
    }
    final key = SecureToken.generate();
    await prefs.setString(storageKey, key);
    return key;
  }
}
