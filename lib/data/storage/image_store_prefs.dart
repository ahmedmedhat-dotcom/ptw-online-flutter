import 'package:shared_preferences/shared_preferences.dart';

import 'image_store.dart';

/// Android / iOS / desktop: SharedPreferences has no 5 MB site limit there,
/// so each image is simply its own key.
ImageStore createPlatformImageStore(bool serverCache) =>
    PrefsImageStore(serverCache ? 'ptw.simg.' : 'ptw.img.');

class PrefsImageStore implements ImageStore {
  PrefsImageStore([this.prefix = 'ptw.img.']);

  final String prefix;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<void> putAll(Map<String, String> items) async {
    final prefs = await _prefs;
    for (final e in items.entries) {
      if (!prefs.containsKey('$prefix${e.key}')) {
        await prefs.setString('$prefix${e.key}', e.value);
      }
    }
  }

  @override
  Future<Map<String, String>> getAll(Set<String> keys) async {
    final prefs = await _prefs;
    return {
      for (final k in keys)
        if (prefs.getString('$prefix$k') != null)
          k: prefs.getString('$prefix$k')!,
    };
  }

  @override
  Future<void> deleteExcept(Set<String> keep) async {
    final prefs = await _prefs;
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith(prefix) &&
          !keep.contains(key.substring(prefix.length))) {
        await prefs.remove(key);
      }
    }
  }
}
