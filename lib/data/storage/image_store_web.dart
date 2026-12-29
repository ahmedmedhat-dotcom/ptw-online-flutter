import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../core/config/backend_config.dart';
import 'image_store.dart';

ImageStore createPlatformImageStore(bool serverCache) =>
    IndexedDbImageStore(serverCache
        ? 'ptw-server-images'
        : BackendConfig.isSharedDemo
            ? 'ptw-demo-images'
            : 'ptw-images');

/// Web: IndexedDB database [_dbName] (`ptw-images` on-device permits,
/// `ptw-server-images` cache of server images), object store `images`
/// (key = SHA-256 hex, value = data URL string).
class IndexedDbImageStore implements ImageStore {
  IndexedDbImageStore([this._dbName = 'ptw-images']);

  final String _dbName;
  static const _store = 'images';

  Future<web.IDBDatabase>? _db;

  Future<web.IDBDatabase> get _open => _db ??= _openDb();

  Future<web.IDBDatabase> _openDb() {
    final done = Completer<web.IDBDatabase>();
    final req = web.window.indexedDB.open(_dbName, 1);
    req.onupgradeneeded = ((web.Event _) {
      final db = req.result as web.IDBDatabase;
      if (!db.objectStoreNames.contains(_store)) db.createObjectStore(_store);
    }).toJS;
    req.onsuccess =
        ((web.Event _) => done.complete(req.result as web.IDBDatabase)).toJS;
    req.onerror = ((web.Event _) => done.completeError(
        StateError('IndexedDB open failed: ${req.error?.message}'))).toJS;
    return done.future;
  }

  static Future<void> _finished(web.IDBTransaction tx) {
    final done = Completer<void>();
    tx.oncomplete = ((web.Event _) => done.complete()).toJS;
    tx.onerror = ((web.Event _) => done.completeError(
        StateError('IndexedDB write failed: ${tx.error?.message}'))).toJS;
    tx.onabort = ((web.Event _) => done.completeError(
        StateError('IndexedDB write aborted: ${tx.error?.message}'))).toJS;
    return done.future;
  }

  static Future<JSAny?> _result(web.IDBRequest req) {
    final done = Completer<JSAny?>();
    req.onsuccess = ((web.Event _) => done.complete(req.result)).toJS;
    req.onerror = ((web.Event _) => done.completeError(
        StateError('IndexedDB read failed: ${req.error?.message}'))).toJS;
    return done.future;
  }

  @override
  Future<void> putAll(Map<String, String> items) async {
    if (items.isEmpty) return;
    final db = await _open;
    final tx = db.transaction(_store.toJS, 'readwrite');
    final store = tx.objectStore(_store);
    for (final e in items.entries) {
      store.put(e.value.toJS, e.key.toJS);
    }
    await _finished(tx);
  }

  @override
  Future<Map<String, String>> getAll(Set<String> keys) async {
    if (keys.isEmpty) return {};
    final db = await _open;
    final store = db.transaction(_store.toJS, 'readonly').objectStore(_store);
    final out = <String, String>{};
    for (final k in keys) {
      final v = await _result(store.get(k.toJS));
      if (v != null && v.isA<JSString>()) out[k] = (v as JSString).toDart;
    }
    return out;
  }

  @override
  Future<void> deleteExcept(Set<String> keep) async {
    final db = await _open;
    final keysReq = db
        .transaction(_store.toJS, 'readonly')
        .objectStore(_store)
        .getAllKeys();
    final all = await _result(keysReq);
    if (all == null) return;
    final stale = <String>[
      for (final k in (all as JSArray<JSAny?>).toDart)
        if (k != null && k.isA<JSString>()) (k as JSString).toDart,
    ]..removeWhere(keep.contains);
    if (stale.isEmpty) return;
    final tx = db.transaction(_store.toJS, 'readwrite');
    final store = tx.objectStore(_store);
    for (final k in stale) {
      store.delete(k.toJS);
    }
    await _finished(tx);
  }
}
