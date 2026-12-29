import 'dart:convert';

import 'package:alstom_ptw_online/core/config/ptw_config.dart';
import 'package:alstom_ptw_online/core/security/pin_hasher.dart';
import 'package:alstom_ptw_online/core/security/pin_lockout.dart';
import 'package:alstom_ptw_online/core/security/signing_key.dart';
import 'package:alstom_ptw_online/core/utils/csv_exporter.dart';
import 'package:alstom_ptw_online/core/utils/hash_utils.dart';
import 'package:alstom_ptw_online/data/models/permit_models.dart';
import 'package:alstom_ptw_online/data/repositories/local_permit_repository.dart';
import 'package:alstom_ptw_online/data/repositories/permit_repository.dart';
import 'package:alstom_ptw_online/data/seed/sample_permits.dart';
import 'package:alstom_ptw_online/domain/access_policy.dart';
import 'package:alstom_ptw_online/domain/enr_link_policy.dart';
import 'package:alstom_ptw_online/domain/signature_registry.dart';
import 'package:alstom_ptw_online/main.dart' show userFacingMessage;
import 'package:alstom_ptw_online/state/ptw_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

const _sign = HandSignResult(imageBase64: '', isHandDrawn: false, pin: '1234');

Future<PtwController> _controller([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  final c = PtwController(LocalPermitRepository());
  await c.init();
  return c;
}

/// Simulates a browser whose localStorage is full (or nearly full).
class _LimitedRepo extends LocalPermitRepository {
  bool full = false;
  int? reportChars;

  @override
  Future<void> savePermits(List<Permit> permits) async {
    if (full) throw const PermitStoreFull(6000000, 'QuotaExceededError');
    await super.savePermits(permits);
    if (reportChars != null) storedChars = reportChars!;
  }
}

void main() {
  group('PinHasher', () {
    test('PBKDF2-HMAC-SHA256 matches published test vectors', () {
      expect(
        _hex(PinHasher.pbkdf2(utf8.encode('password'), utf8.encode('salt'), 1, 32)),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
      );
      expect(
        _hex(PinHasher.pbkdf2(utf8.encode('password'), utf8.encode('salt'), 2, 32)),
        'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
      );
    });

    test('salted hash verifies the right PIN only and never repeats', () {
      final a = PinHasher.hash('1234');
      final b = PinHasher.hash('1234');
      expect(a, startsWith('pbkdf2\$'));
      expect(a, isNot(b), reason: 'random salt per hash');
      expect(PinHasher.verify(signerName: 'A. Samir', pin: '1234', stored: a), isTrue);
      expect(PinHasher.verify(signerName: 'A. Samir', pin: '1235', stored: a), isFalse);
      expect(PinHasher.needsUpgrade(a), isFalse);
    });

    test('legacy h53 hashes still verify and are flagged for upgrade', () {
      final legacy = PtwHashUtils.pinHash('A. Samir', '4321');
      expect(PinHasher.verify(signerName: 'a. samir ', pin: '4321', stored: legacy), isTrue);
      expect(PinHasher.verify(signerName: 'A. Samir', pin: '0000', stored: legacy), isFalse);
      expect(PinHasher.needsUpgrade(legacy), isTrue);
    });

    test('malformed stored hashes are rejected', () {
      for (final bad in ['', 'pbkdf2\$x\$00\$00', 'pbkdf2\$10\$zz\$00', 'pbkdf2\$10\$00']) {
        expect(PinHasher.verify(signerName: 'x', pin: '1234', stored: bad), isFalse);
      }
    });
  });

  group('PinLockoutStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('locks after 5 wrong PINs, escalates, and unlocks after the wait', () async {
      var now = DateTime(2026, 1, 1, 8);
      final store = PinLockoutStore(clock: () => now);
      for (var i = 0; i < 4; i++) {
        expect(await store.recordFailure('M. Adel'), isNull);
      }
      expect(await store.attemptsLeft('M. Adel'), 1);
      expect(await store.recordFailure('M. Adel'), const Duration(minutes: 5));
      expect(await store.lockedFor('m. adel'), isNotNull, reason: 'name is case-insensitive');

      now = now.add(const Duration(minutes: 6));
      expect(await store.lockedFor('M. Adel'), isNull);
      expect(await store.recordFailure('M. Adel'), const Duration(minutes: 10));

      await store.recordSuccess('M. Adel');
      expect(await store.lockedFor('M. Adel'), isNull);
      expect(await store.attemptsLeft('M. Adel'), PinLockoutStore.maxAttempts);
    });

    test('lock is capped at one hour', () async {
      final store = PinLockoutStore(clock: () => DateTime(2026));
      Duration? last;
      for (var i = 0; i < 20; i++) {
        last = await store.recordFailure('x');
      }
      expect(last, PinLockoutStore.maxLock);
    });
  });

  group('EnrLinkPolicy', () {
    final now = DateTime(2026, 3, 1, 9);
    Permit enr(String status, Map<String, dynamic> fields) => Permit(
          id: 'e1',
          project: ProjectCode.cl1,
          type: PermitType.enr,
          number: 'CL1-ENR-0009',
          status: status,
          updated: 0,
          fields: fields,
          signatures: const {},
        );

    test('issues 256-bit random tokens with expiry', () {
      final f1 = EnrLinkPolicy.issue(1, now.millisecondsSinceEpoch);
      final f2 = EnrLinkPolicy.issue(1, now.millisecondsSinceEpoch);
      final t = f1[EnrLinkPolicy.stage1TokenKey] as String;
      expect(t, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(t, isNot(f2[EnrLinkPolicy.stage1TokenKey]));
      expect(
        f1[EnrLinkPolicy.stage1ExpiresKey],
        now.add(EnrLinkPolicy.linkTtl).millisecondsSinceEpoch,
      );
    });

    test('checks token, stage, expiry and single use', () {
      final fields = EnrLinkPolicy.issue(1, now.millisecondsSinceEpoch);
      final token = fields[EnrLinkPolicy.stage1TokenKey] as String;
      final sent = enr('enr-sent', fields);

      EnrLinkCheck check(Permit? p, int stage, String tok, [DateTime? at]) =>
          EnrLinkPolicy.check(enr: p, stage: stage, token: tok, now: at ?? now);

      expect(check(sent, 1, token), EnrLinkCheck.valid);
      expect(check(sent, 1, 'x$token'), EnrLinkCheck.invalid);
      expect(check(sent, 1, ''), EnrLinkCheck.invalid);
      expect(check(sent, 2, token), EnrLinkCheck.invalid, reason: 'Link #1 token is not Link #2');
      expect(check(null, 1, token), EnrLinkCheck.invalid);
      expect(check(sent, 1, token, now.add(const Duration(days: 8))), EnrLinkCheck.expired);

      final used = enr('enr-sent', {...fields, EnrLinkPolicy.stage1UsedKey: 1});
      expect(check(used, 1, token), EnrLinkCheck.completed);

      final legacy = enr('enr-sent', {EnrLinkPolicy.stage1TokenKey: 'ABC123'});
      expect(check(legacy, 1, 'ABC123'), EnrLinkCheck.expired, reason: 'no expiry = legacy guessable token');

      final s2 = EnrLinkPolicy.issue(2, now.millisecondsSinceEpoch);
      final s2Token = s2[EnrLinkPolicy.stage2TokenKey] as String;
      expect(check(enr('enr-sent', {...fields, ...s2}), 2, s2Token), EnrLinkCheck.notReady);
      expect(check(enr('enr-endorsed', {...fields, ...s2}), 2, s2Token), EnrLinkCheck.valid);
      expect(check(enr('approved', {...fields, ...s2}), 2, s2Token), EnrLinkCheck.completed);
    });

    test('parses deep links and rejects malformed ones', () {
      final link = EnrLinkPolicy.parse('/enr-approve?stage=2&no=CL1-ENR-0001&token=abc');
      expect(link?.stage, 2);
      expect(link?.number, 'CL1-ENR-0001');
      expect(link?.token, 'abc');
      expect(EnrLinkPolicy.parse('/'), isNull);
      expect(EnrLinkPolicy.parse('/enr-approve?stage=1&no=X'), isNull);
      expect(EnrLinkPolicy.parse('/enr-approve?stage=x&no=X&token=t'), isNull);
      expect(EnrLinkPolicy.parse('/other?stage=1&no=X&token=t'), isNull);
    });
  });

  group('CSV export', () {
    test('neutralizes formula injection and escapes quotes', () {
      expect(CsvRegisterExporter.neutralizeFormula('=HYPERLINK("http://x")'), "'=HYPERLINK(\"http://x\")");
      for (final p in ['+1', '-1+2', '@SUM(A1)', '\tx', '\rx']) {
        expect(CsvRegisterExporter.neutralizeFormula(p), "'$p");
      }
      expect(CsvRegisterExporter.neutralizeFormula('RME / A. Samir'), 'RME / A. Samir');

      const row = RegisterRowData(
        permitId: 'id',
        permitNo: 'CL1-TAP-0001',
        type: 'TAP',
        companyPic: '=cmd|"/c calc"!A1',
        location: 'KP 12+000–14+000',
        dates: '',
        enrNoticeNo: '',
        enrRequirement: '',
        swapNo: '',
        status: 'Open',
        opened: '',
        closed: '',
      );
      final csv = CsvRegisterExporter.toCsv([row]);
      expect(csv, contains('"\'=cmd|""/c calc""!A1"'));
    });
  });

  group('LocalPermitRepository', () {
    test('corrupt data is preserved, never re-seeded', () async {
      SharedPreferences.setMockInitialValues({LocalPermitRepository.keyPermits: '{broken'});
      final repo = LocalPermitRepository();
      await expectLater(repo.loadPermits(), throwsA(isA<PermitStoreCorrupt>()));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LocalPermitRepository.keyPermits), '{broken');
      expect(prefs.getString(LocalPermitRepository.keyCorrupt), '{broken');

      // A second failure keeps the first preserved copy.
      await expectLater(repo.loadPermits(), throwsA(isA<PermitStoreCorrupt>()));
      expect(prefs.getString(LocalPermitRepository.keyCorrupt), '{broken');
    });

    test('legacy bare-list data migrates to the versioned envelope', () async {
      final legacy = jsonEncode(buildSamplePermits().map((p) => p.toJson()).toList());
      SharedPreferences.setMockInitialValues({LocalPermitRepository.keyPermits: legacy});
      final repo = LocalPermitRepository();
      final permits = await repo.loadPermits();
      expect(permits, hasLength(7));
      await repo.savePermits(permits);
      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(prefs.getString(LocalPermitRepository.keyPermits)!);
      expect(stored['schema'], LocalPermitRepository.schemaVersion);
    });

    test('export/import round-trips and invalid imports change nothing', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = LocalPermitRepository();
      final original = await repo.loadPermits();
      final backup = await repo.exportBackup();

      for (final bad in ['not json', '{"format":"other"}', '{"format":"alstom-ptw-backup","schema":3,"permits":[1]}']) {
        await expectLater(repo.importBackup(bad), throwsA(isA<FormatException>()));
      }
      expect(await repo.loadPermits(), hasLength(original.length));

      await repo.savePermits(original.take(2).toList());
      final restored = await repo.importBackup(backup);
      expect(restored, hasLength(original.length));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LocalPermitRepository.keyBackup), contains('before-import'));
    });

    test('reset keeps a device backup of the previous data', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = LocalPermitRepository();
      await repo.loadPermits();
      await repo.resetToSample();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LocalPermitRepository.keyBackup), contains('reset-to-sample'));
    });
  });

  group('PtwController guards', () {
    test('corrupt storage surfaces an error instead of wiping data', () async {
      final c = await _controller({LocalPermitRepository.keyPermits: '[{"bad":'});
      expect(c.state.storageError, isNotNull);
      expect(c.state.permits, isEmpty);
    });

    test('actions are refused for the wrong role', () async {
      final c = await _controller();
      final ehsPermit = c.state.permits.firstWhere((p) => p.status == 'ehs');
      final pmTap = c.state.permits.firstWhere((p) => p.id == 's7');

      c.setRole(PtwRole.host);
      await expectLater(c.approve(permit: ehsPermit, sign: _sign), throwsA(isA<PtwAccessDenied>()));
      c.setRole(PtwRole.pic);
      await expectLater(c.approve(permit: ehsPermit, sign: _sign), throwsA(isA<PtwAccessDenied>()));
      c.setRole(PtwRole.pma);
      await expectLater(
        c.createEnrNotice(tap: pmTap, enrFormFields: const {}, sign: _sign),
        throwsA(isA<PtwAccessDenied>()),
      );
      c.setRole(PtwRole.pmp);
      await expectLater(
        c.issuePermit(permit: pmTap, sign: _sign),
        throwsA(isA<PtwAccessDenied>()),
        reason: 'TAP needing ENR cannot be issued before the Master ENR is approved',
      );
      c.setRole(PtwRole.ehs);
      await c.approve(permit: ehsPermit, sign: _sign);
      expect(c.state.permits.firstWhere((p) => p.id == ehsPermit.id).status, isNot('ehs'));
    });

    test('ENR two-stage links are single use and stage-bound', () async {
      final c = await _controller();
      final tap = c.state.permits.firstWhere((p) => p.id == 's7');
      c.setRole(PtwRole.pmp);
      final enr = await c.createEnrNotice(tap: tap, enrFormFields: const {}, sign: _sign);
      final t1 = EnrLinkPolicy.tokenFor(enr, 1);
      expect(t1, matches(RegExp(r'^[0-9a-f]{64}$')));

      Future<void> endorse(String token) => c.endorseOrReturnEnr(
            enr: enr,
            residentEngineerName: 'Eng. Resident',
            dateIso: '2026-03-01',
            comments: '',
            isReturn: false,
            signatureBase64: 'data:image/png;base64,AA==',
            channel: 'qr-portal',
            linkToken: token,
          );

      await expectLater(endorse('wrong'), throwsA(isA<StateError>()));
      await endorse(t1);
      await expectLater(endorse(t1), throwsA(isA<StateError>()), reason: 'Link #1 is single use');

      final endorsed = c.state.permits.firstWhere((p) => p.id == enr.id);
      expect(endorsed.status, 'enr-endorsed');
      final t2 = EnrLinkPolicy.tokenFor(endorsed, 2);
      expect(t2, isNot(t1));

      Future<void> approve(String token) => c.approveEnrExternal(
            enr: endorsed,
            engineerName: 'Eng. Track',
            dateIso: '2026-03-01',
            decision: 'Approved',
            conditions: '',
            signatureBase64: 'data:image/png;base64,AA==',
            linkToken: token,
          );
      await expectLater(approve(t1), throwsA(isA<StateError>()), reason: 'Link #1 cannot approve');
      await approve(t2);
      await expectLater(approve(t2), throwsA(isA<StateError>()), reason: 'Link #2 is single use');
      expect(c.state.permits.firstWhere((p) => p.id == enr.id).status, 'approved');

      // Now the TAP may be issued by its PM.
      await c.issuePermit(permit: c.state.permits.firstWhere((p) => p.id == 's7'), sign: _sign);
      expect(c.state.permits.firstWhere((p) => p.id == 's7').status, 'open');
    });

    test('re-issuing a link disables the old one', () async {
      final c = await _controller();
      c.setRole(PtwRole.pmp);
      final enr = await c.createEnrNotice(
        tap: c.state.permits.firstWhere((p) => p.id == 's7'),
        enrFormFields: const {},
        sign: _sign,
      );
      final old = EnrLinkPolicy.tokenFor(enr, 1);
      await c.reissueEnrLink(enr: enr);
      final fresh = c.state.permits.firstWhere((p) => p.id == enr.id);
      expect(EnrLinkPolicy.check(enr: fresh, stage: 1, token: old, now: DateTime.now()), EnrLinkCheck.invalid);
      expect(
        EnrLinkPolicy.check(enr: fresh, stage: 1, token: EnrLinkPolicy.tokenFor(fresh, 1), now: DateTime.now()),
        EnrLinkCheck.valid,
      );
      c.setRole(PtwRole.host);
      await expectLater(c.reissueEnrLink(enr: fresh), throwsA(isA<PtwAccessDenied>()));
    });

    test('new PIN profiles are stored with salted PBKDF2', () async {
      final c = await _controller();
      await c.saveSignatureProfile(name: 'A. Samir', imageBase64: 'img', pin: '2468');
      final stored = c.state.signatures['A. Samir']!.pinHash;
      expect(stored, startsWith('pbkdf2\$'));
      expect(PinHasher.verify(signerName: 'A. Samir', pin: '2468', stored: stored), isTrue);
    });
  });

  group('Verification #CODE', () {
    test('keyed codes depend on the secret and differ from the public hash', () {
      String code(String key) => PtwHashUtils.keyedVerificationCode(
            key: key,
            formFields: const {'a': 1},
            signerName: 'M. Adel',
            signerRole: 'PMP',
            timestampMs: 1000,
          );
      expect(code('k1'), matches(RegExp(r'^[0-9A-F]{6}$')));
      expect(code('k1'), code('k1'));
      expect(code('k1'), isNot(code('k2')));
    });

    test('controller signs with a device key and codes are found in the register', () async {
      final c = await _controller();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(SigningKeyStore.storageKey), matches(RegExp(r'^[0-9a-f]{64}$')));

      final ehsPermit = c.state.permits.firstWhere((p) => p.status == 'ehs');
      c.setRole(PtwRole.ehs);
      await c.setCurrentUserName('EHS Sample');
      await c.approve(permit: ehsPermit, sign: _sign);
      final signed = c.state.permits.firstWhere((p) => p.id == ehsPermit.id);
      final code = signed.signatures['ehs']!.verificationCode!;

      final legacy = PtwHashUtils.verificationCode(
        formFields: ehsPermit.fields,
        signerName: 'EHS Sample',
        signerRole: 'EHS',
        timestampMs: signed.signatures['ehs']!.timestamp,
      );
      expect(code, isNot(legacy), reason: 'not reproducible from the public algorithm');

      final hits = SignatureRegistry.findByCode(c.state.permits, '#${code.toLowerCase()}');
      expect(hits, hasLength(1));
      expect(hits.single.name, 'EHS Sample');
      expect(SignatureRegistry.findByCode(c.state.permits, '#ZZZZZZ'), isEmpty);
      expect(SignatureRegistry.findByCode(c.state.permits, 'AB'), isEmpty);
    });
  });

  group('Device storage limit', () {
    test('a save that does not fit is undone on screen and reported', () async {
      SharedPreferences.setMockInitialValues(const {});
      final repo = _LimitedRepo();
      final c = PtwController(repo);
      await c.init();
      final ehsPermit = c.state.permits.firstWhere((p) => p.status == 'ehs');
      c.setRole(PtwRole.ehs);
      repo.full = true;

      Object? error;
      try {
        await c.approve(permit: ehsPermit, sign: _sign);
      } catch (e) {
        error = e;
      }
      expect(error, isA<PermitStoreFull>());
      expect(c.state.permits.firstWhere((p) => p.id == ehsPermit.id).status, 'ehs',
          reason: 'the screen must not show a change that is not stored');
      expect(userFacingMessage(error!), startsWith('Not saved: this device'));

      // The stored copy is unchanged too.
      final reloaded = PtwController(LocalPermitRepository());
      await reloaded.init();
      expect(reloaded.state.permits.firstWhere((p) => p.id == ehsPermit.id).status, 'ehs');
    });

    test('warns before the storage is full', () async {
      SharedPreferences.setMockInitialValues(const {});
      final repo = _LimitedRepo();
      final c = PtwController(repo);
      await c.init();
      expect(c.state.storageNearlyFull, isFalse);
      repo.reportChars = LocalPermitRepository.warnChars;
      c.setRole(PtwRole.ehs);
      await c.approve(
          permit: c.state.permits.firstWhere((p) => p.status == 'ehs'), sign: _sign);
      expect(c.state.storageNearlyFull, isTrue);
    });
  });
}
