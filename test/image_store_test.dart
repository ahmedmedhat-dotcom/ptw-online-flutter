import 'dart:convert';

import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/repositories/local_permit_repository.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';
import 'package:alstom_ptw_online/data/storage/image_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A fake ~100 KB photo (content does not matter for storage).
String _photo(String seed) =>
    'data:image/jpeg;base64,${base64Encode(List.filled(75000, seed.codeUnitAt(0)))}';

List<Permit> _withPhotos(List<Permit> permits, String a, String b) {
  final p0 = permits[0];
  final p1 = permits[1];
  return [
    p0.copyWith(fields: {
      ...p0.fields,
      'sitePhoto': a
    }, signatures: {
      ...p0.signatures,
      'req': SignatureRecord(
          name: 'A. Sample', role: 'REQ', timestamp: 1, imageBase64: a),
    }),
    p1.copyWith(fields: {...p1.fields, 'sitePhoto': b}),
    ...permits.skip(2),
  ];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(const {}));

  test('photos are stored outside the permit JSON and come back on load',
      () async {
    final images = MemoryImageStore();
    final repo = LocalPermitRepository(images: images);
    final a = _photo('a'), b = _photo('b');
    final permits = _withPhotos(buildSamplePermits(), a, b);
    await repo.savePermits(permits);

    final raw = (await SharedPreferences.getInstance())
        .getString(LocalPermitRepository.keyPermits)!;
    expect(raw, isNot(contains('data:image/jpeg')));
    expect(raw.length, lessThan(a.length),
        reason: 'JSON holds references only');
    expect(images.items.length, 2,
        reason: 'same photo used twice is stored once');

    final loaded = await LocalPermitRepository(images: images).loadPermits();
    expect(jsonEncode(loaded.map((p) => p.toJson()).toList()),
        jsonEncode(permits.map((p) => p.toJson()).toList()));
  });

  test('old data with inline photos still loads and moves out on next save',
      () async {
    final a = _photo('a'), b = _photo('b');
    final permits = _withPhotos(buildSamplePermits(), a, b);
    final legacy = jsonEncode({
      'schema': LocalPermitRepository.schemaVersion,
      'permits': permits.map((p) => p.toJson()).toList(),
    });
    SharedPreferences.setMockInitialValues(
        {LocalPermitRepository.keyPermits: legacy});
    final images = MemoryImageStore();
    final repo = LocalPermitRepository(images: images);

    final loaded = await repo.loadPermits();
    expect(loaded[0].fields['sitePhoto'], a);
    await repo.savePermits(loaded);
    final raw = (await SharedPreferences.getInstance())
        .getString(LocalPermitRepository.keyPermits)!;
    expect(raw, isNot(contains('data:image/jpeg')));
    expect(images.items.length, 2);
  });

  test('unused images are removed, images in the device backup are kept',
      () async {
    final images = MemoryImageStore();
    final repo = LocalPermitRepository(images: images);
    final a = _photo('a'), b = _photo('b');
    await repo.savePermits(_withPhotos(buildSamplePermits(), a, b));
    expect(images.items.length, 2);

    // Reset keeps a backup of the photo data, so its images must survive.
    // The demo permits bring two pictures of their own.
    await repo.resetToSample();
    expect(images.items.length, 4);

    // A plain save without photos and without a backup reference drops them.
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(LocalPermitRepository.keyBackup);
    await repo.savePermits(buildSamplePermits());
    expect(images.items, isEmpty);
  });

  test('export carries the photos themselves', () async {
    final images = MemoryImageStore();
    final repo = LocalPermitRepository(images: images);
    final a = _photo('a'), b = _photo('b');
    await repo.savePermits(_withPhotos(buildSamplePermits(), a, b));
    final backup = await repo.exportBackup();
    expect(backup, contains(a));
    expect(backup, isNot(contains(LocalPermitRepository.imageRefPrefix)));
  });

  test('if the image store fails, photos are kept inline (nothing lost)',
      () async {
    final repo = LocalPermitRepository(images: _BrokenStore());
    final a = _photo('a'), b = _photo('b');
    final permits = _withPhotos(buildSamplePermits(), a, b);
    await repo.savePermits(permits);
    final raw = (await SharedPreferences.getInstance())
        .getString(LocalPermitRepository.keyPermits)!;
    expect(raw, contains(a));
    final loaded =
        await LocalPermitRepository(images: _BrokenStore()).loadPermits();
    expect(loaded[0].fields['sitePhoto'], a);
  });

  test('default store (mobile/desktop) keeps images in their own keys',
      () async {
    final repo = LocalPermitRepository();
    final a = _photo('a'), b = _photo('b');
    final permits = _withPhotos(buildSamplePermits(), a, b);
    await repo.savePermits(permits);
    final loaded = await LocalPermitRepository().loadPermits();
    expect(loaded[1].fields['sitePhoto'], b);
  });
}

class _BrokenStore implements ImageStore {
  @override
  Future<void> putAll(Map<String, String> items) async =>
      throw StateError('no IndexedDB');
  @override
  Future<Map<String, String>> getAll(Set<String> keys) async =>
      throw StateError('no IndexedDB');
  @override
  Future<void> deleteExcept(Set<String> keep) async =>
      throw StateError('no IndexedDB');
}
