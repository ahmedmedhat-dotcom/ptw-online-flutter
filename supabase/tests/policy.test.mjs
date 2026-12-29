// Server workflow rules (functions/_shared/policy.ts), run with Node's
// built-in TypeScript type stripping.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  checkChange, permitNumber, pmOf, needsEnr, collectSignatures, serverCode, hmacHex, stripServerFields, setAtPath,
} from '../functions/_shared/policy.ts';

const clone = (x) => structuredClone(x);
const sig = (n, r, t) => ({ n, r, t, result: 'Approved', why: '' });
const fresh = (n, r, t) => ({ ...sig(n, r, t), img: 'data:image/png;base64,AAAA', hand: true });

function gwp(extra = {}) {
  return {
    id: 'permit0001', project: 'CL1', type: 'GWP', status: 'pic',
    f: { company: 'ALSTOM', workFor: 'ALSTOM', title: 'Sample work', numCode: 'EIS01', dateFrom: '2026-12-20', dateTo: '2026-12-27', timeFrom: '08:00', timeTo: '16:00', ehsP: { 'Cold work': '' }, ehsPhotos: { 'Cold work': ['data:image/jpeg;base64,AAAA'] } },
    sig: { req: sig('Sample Requester', 'REQ', 1) },
    bookins: [], renewals: [], log: [],
    ...extra,
  };
}
const actor = (role, name) => ({ role, name });

test('pmOf / needsEnr mirror the app engine', () => {
  assert.equal(pmOf(gwp()), 'PMA');
  assert.equal(pmOf(gwp({ f: { company: 'RME' } })), 'PMP');
  assert.equal(pmOf(gwp({ f: { company: 'Subcontractor', workFor: 'ALSTOM' } })), 'PMA');
  assert.equal(pmOf({ ...gwp(), type: 'SWAP', f: { host: 'RME' } }), 'PMP');
  assert.equal(pmOf({ ...gwp(), type: 'TAP' }), 'PMA');
  assert.equal(pmOf({ ...gwp(), type: 'TAP', f: { company: 'RME' } }), 'PMP');
  assert.equal(needsEnr({ ...gwp(), type: 'TAP', f: { enrReq: 'Cut line' } }), true);
  assert.equal(needsEnr({ ...gwp(), type: 'TAP', f: { enrReq: 'None' } }), false);
});

const requested = (extra = {}) => gwp({
  status: 'ehs', sig: { req: sig('Sample PIC', 'PIC', 1), pic: sig('Sample PIC', 'PIC', 1) }, ...extra,
});

test('LOT 1 permits need a sector or building code, other projects do not', () => {
  const pic = actor('PIC', 'Sample PIC');
  const make = (project, type, numCode) => checkChange({ old: null, actor: pic,
    next: requested({ project, type, f: { ...gwp().f, kpFrom: '12+000', kpTo: '13+000', numCode } }) });
  for (const [type, code] of [['TAP', 'Sec01'], ['GWP', 'EIS01'], ['GWP', 'SER12'], ['SWAP', 'L003']]) {
    assert.equal(make('CL1', type, code).ok, true, `${type} ${code}`);
  }
  for (const [type, code] of [['TAP', undefined], ['TAP', 'EIS01'], ['TAP', 'sec01'], ['GWP', 'Sec01'], ['GWP', 'EIS01-X'], ['SWAP', '']]) {
    assert.match(make('CL1', type, code).error ?? '', /code/, `${type} ${code}`);
  }
  assert.equal(make('CL2', 'TAP', undefined).ok, true);
});

test('permitNumber: LOT 1 format of the procedure, others unchanged', () => {
  const p = (project, type, numCode) => ({ ...gwp(), project, type, f: { numCode } });
  assert.equal(permitNumber(p('CL1', 'TAP', 'Sec01'), 'CL1-TAP-0012'), 'ALS-LT1-Sec01-OPC-TAP-FRM-0012');
  assert.equal(permitNumber(p('CL1', 'SWAP', 'EIS01'), 'CL1-SWAP-0001'), 'ALS-LT1-EIS01-OPC-SWAP-FRM-0001');
  assert.equal(permitNumber(p('CL1', 'TAP'), 'CL1-TAP-0012'), 'CL1-TAP-0012', 'request sent before the code');
  assert.equal(permitNumber(p('CL1', 'ENR', 'Sec01'), 'CL1-ENR-0001'), 'CL1-ENR-0001');
  assert.equal(permitNumber(p('CL2', 'TAP', 'Sec01'), 'CL2-TAP-0001'), 'CL2-TAP-0001');
});

test('only the PIC creates, sent to EHS, without a number', () => {
  const p = requested();
  const pic = actor('PIC', 'Sample PIC');
  assert.equal(checkChange({ old: null, next: p, actor: pic }).ok, true);
  assert.equal(checkChange({ old: null, next: p, actor: actor('REQ', 'Sample PIC') }).ok, false);
  assert.equal(checkChange({ old: null, next: { ...p, status: 'open' }, actor: pic }).ok, false);
  assert.equal(checkChange({ old: null, next: { ...p, number: 'CL1-GWP-0099' }, actor: pic }).ok, false);
});

test('signature must belong to the signed-in actor', () => {
  const p = requested({ sig: { req: sig('Someone Else', 'PIC', 1), pic: sig('Sample PIC', 'PIC', 1) } });
  const r = checkChange({ old: null, next: p, actor: actor('PIC', 'Sample PIC') });
  assert.equal(r.ok, false);
  assert.match(r.error, /must be signed by/);
});

test('approval chain follows roles', () => {
  const old = gwp();
  const next = clone(old);
  next.status = 'ehs';
  next.sig.pic = sig('Sample PIC', 'PIC', 2);
  assert.equal(checkChange({ old, next, actor: actor('PIC', 'Sample PIC') }).ok, true);
  assert.equal(checkChange({ old, next, actor: actor('EHS', 'Sample PIC') }).ok, false);

  const skip = clone(old);
  skip.status = 'open';
  assert.match(checkChange({ old, next: skip, actor: actor('PMA', 'x') }).error, /not allowed/);
});

test('issue: only the right PM, number assigned by server, ENR required for TAP', () => {
  const old = gwp({ status: 'pm' });
  const next = clone(old);
  next.status = 'open';
  next.sig.pm = fresh('Sample PM', 'PMA', 5);
  const ok = checkChange({ old, next, actor: actor('PMA', 'Sample PM') });
  assert.equal(ok.ok, true);
  assert.equal(ok.assignNumber, true);
  assert.equal(ok.newSignatures.length, 1);
  assert.equal(checkChange({ old, next, actor: actor('PMP', 'Sample PM') }).ok, false);

  const tapOld = { ...gwp({ status: 'pm' }), type: 'TAP', f: { enrReq: 'Cut line', dateFrom: '2026-12-20', dateTo: '2026-12-27' } };
  const tapNext = {
    ...clone(tapOld), status: 'open', sig: { ...tapOld.sig, pm: fresh('Sample PM', 'PMP', 5) },
    dailyWindows: [{ id: 'w1', date: '2026-12-21', st: 'planned' }],
  };
  assert.match(checkChange({ old: tapOld, next: tapNext, actor: actor('PMP', 'Sample PM') }).error, /Master ENR/);
  assert.equal(checkChange({ old: tapOld, next: tapNext, actor: actor('PMP', 'Sample PM'), enrApproved: true }).ok, true);
});

test('form fields locked outside resubmit; conditions editable on closure request', () => {
  const old = gwp({ status: 'open', number: 'CL1-GWP-0001' });
  const tampered = clone(old);
  tampered.f.title = 'Changed';
  assert.match(checkChange({ old, next: tampered, actor: actor('PIC', 'Sample PIC') }).error, /form fields/);

  const closing = clone(old);
  closing.status = 'closing';
  closing.f.cond = [{ area: 'A', ok: true }];
  closing.closure = sig('Sample PIC', 'PIC', 9);
  assert.equal(checkChange({ old, next: closing, actor: actor('PIC', 'Sample PIC') }).ok, true);

  const rej = gwp({ status: 'rejected', rej: sig('Sample PIC', 'PIC', 3) });
  const resub = clone(rej);
  resub.status = 'ehs';
  resub.f.title = 'Fixed scope';
  resub.sig.req = sig('Sample PIC', 'PIC', 4);
  resub.sig.pic = sig('Sample PIC', 'PIC', 4);
  assert.equal(checkChange({ old: rej, next: resub, actor: actor('PIC', 'Sample PIC') }).ok, true);
});

test('existing signatures cannot be removed or altered', () => {
  const old = gwp({ status: 'open', number: 'CL1-GWP-0001' });
  old.sig.pm = sig('Sample PM', 'PMA', 5);
  const removed = clone(old);
  delete removed.sig.pm;
  assert.match(checkChange({ old, next: removed, actor: actor('PMA', 'Sample PM') }).error, /removed/);

  const altered = clone(old);
  altered.sig.pm.why = 'edited';
  assert.match(checkChange({ old, next: altered, actor: actor('PMA', 'Sample PM') }).error, /changed/);
});

test('open permit: each act only by its owner role', () => {
  const old = gwp({ status: 'open', number: 'CL1-GWP-0001', renewals: [{}], dailyWindows: [{ id: 'w1', st: 'requested' }] });
  const pmConfirmsWindow = clone(old);
  pmConfirmsWindow.dailyWindows[0].st = 'confirmed';
  pmConfirmsWindow.dailyWindows[0].cb = sig('Sample PM', 'PMA', 9);
  assert.equal(checkChange({ old, next: pmConfirmsWindow, actor: actor('PMA', 'Sample PM') }).ok, true);

  const picConfirmsWindow = clone(old);
  picConfirmsWindow.dailyWindows[0].cb = sig('Sample PIC', 'PIC', 9);
  assert.match(checkChange({ old, next: picConfirmsWindow, actor: actor('PIC', 'Sample PIC') }).error, /may not sign/);

  const picSignsRenewalPm = clone(old);
  picSignsRenewalPm.renewals[0].pm = sig('Sample PIC', 'PIC', 9);
  assert.match(checkChange({ old, next: picSignsRenewalPm, actor: actor('PIC', 'Sample PIC') }).error, /may not sign/);

  const hostGoAhead = clone(old);
  hostGoAhead.bookins = [{ id: 'b1', go: sig('Sample Host', 'HOST', 9) }];
  assert.match(checkChange({ old, next: hostGoAhead, actor: actor('HOST', 'Sample Host') }).error, /may not sign/);
});

test('immutable identity fields', () => {
  const old = gwp({ status: 'open', number: 'CL1-GWP-0001' });
  for (const [k, v] of [['project', 'CL2'], ['type', 'TAP'], ['number', 'CL1-GWP-0002']]) {
    const next = { ...clone(old), [k]: v };
    assert.equal(checkChange({ old, next, actor: actor('PIC', 'Sample PIC') }).ok, false, k);
  }
});

test('ENR create: only the TAP PM while TAP waits at pm', () => {
  const tap = { ...gwp({ status: 'pm' }), id: 'taptap0001', type: 'TAP', f: { enrReq: 'Cut line' } };
  const enr = {
    id: 'enrenr0001', project: 'CL1', type: 'ENR', status: 'enr-sent', tapId: 'taptap0001',
    f: {}, sig: { pm: sig('Sample PM', 'PMP', 6) },
  };
  assert.equal(checkChange({ old: null, next: enr, actor: actor('PMP', 'Sample PM'), tap }).ok, true);
  assert.equal(checkChange({ old: null, next: enr, actor: actor('PMA', 'Sample PM'), tap }).ok, false);
  assert.equal(checkChange({ old: null, next: enr, actor: actor('PMP', 'Sample PM'), tap: { ...tap, status: 'open' } }).ok, false);
});

test('portal-channel ENR responses cannot be posted by a signed-in user', () => {
  const old = { id: 'enrenr0001', project: 'CL1', type: 'ENR', status: 'enr-sent', tapId: 't', f: {}, sig: {} };
  const next = { ...clone(old), status: 'enr-endorsed', endorse: { n: 'Sample RE', t: 7, ch: 'qr-portal' } };
  assert.match(checkChange({ old, next, actor: actor('PMP', 'Sample PM') }).error, /ENR link/);
  const paper = { ...clone(old), status: 'enr-endorsed', endorse: { n: 'Sample RE', t: 7, rec: sig('Sample PM', 'PMP', 8) } };
  assert.equal(checkChange({ old, next: paper, actor: actor('PMP', 'Sample PM') }).ok, true);
});

test('client cannot set link tokens', () => {
  const p = gwp();
  p.f.stage1Token = 'forged';
  assert.equal(stripServerFields(p).f.stage1Token, undefined);
});

test('collectSignatures finds nested records but skips form fields', () => {
  const p = gwp({ bookins: [{ go: sig('Sample PIC', 'PIC', 3) }], f: { x: { n: 'not a sig', t: 1 } } });
  const paths = collectSignatures(p).map((s) => s.path).sort();
  assert.deepEqual(paths, ['bookins[0].go', 'sig.req']);
});

test('HMAC matches RFC 4231 case 2 and #CODE is stable', async () => {
  const keyHex = Buffer.from('Jefe').toString('hex');
  assert.equal(
    await hmacHex(keyHex, 'what do ya want for nothing?'),
    '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843',
  );
  const s = { path: 'sig.issue', sig: sig('Sample PM', 'PMA', 5) };
  const a = await serverCode('ab'.repeat(32), 'permit0001', s);
  assert.match(a, /^[0-9A-F]{8}$/);
  assert.equal(a, await serverCode('ab'.repeat(32), 'permit0001', s));
  assert.notEqual(a, await serverCode('cd'.repeat(32), 'permit0001', s));
});

test('setAtPath writes into nested arrays', () => {
  const p = { bookins: [{ go: { n: 'a', t: 1 } }] };
  setAtPath(p, 'bookins[0].go', 'v', 'ABCD1234');
  assert.equal(p.bookins[0].go.v, 'ABCD1234');
});
