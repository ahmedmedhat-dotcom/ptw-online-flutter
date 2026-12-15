import 'image_store_prefs.dart'
    if (dart.library.js_interop) 'image_store_web.dart' as platform;

/// Holds permit photos and signature images outside the permit JSON, keyed
/// by the SHA-256 of the data URL. On the web this is IndexedDB (hundreds of
/// MB) instead of localStorage (~5 MB for the whole site).
abstract interface class ImageStore {
  /// Stores each data URL under its key. Existing keys are left as they are
  /// (same key = same content).
  Future<void> putAll(Map<String, String> items);

  /// Returns the data URLs for [keys] that exist.
  Future<Map<String, String>> getAll(Set<String> keys);

  /// Removes every stored image whose key is not in [keep].
  Future<void> deleteExcept(Set<String> keep);
}

ImageStore createImageStore() => platform.createPlatformImageStore(false);

/// Device cache of images downloaded from the PTW server (kept apart from the
/// local-demo store, whose clean-up only knows local permits).
ImageStore createServerImageCache() => platform.createPlatformImageStore(true);

/// In-memory store for tests.
class MemoryImageStore implements ImageStore {
  final Map<String, String> items = {};

  @override
  Future<void> putAll(Map<String, String> add) async => items.addAll(add);

  @override
  Future<Map<String, String>> getAll(Set<String> keys) async => {
        for (final k in keys)
          if (items[k] != null) k: items[k]!,
      };

  @override
  Future<void> deleteExcept(Set<String> keep) async =>
      items.removeWhere((k, _) => !keep.contains(k));
}
