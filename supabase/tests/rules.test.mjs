// Field and signature rules the server enforces on its own, whatever a client
// sends (functions/_shared/policy.ts).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { checkChange, isEnrCurrent, pmOf, parseKp, stampTimes, tapScope } from '../functions/_shared/policy.ts';

const c = (x) => structuredClone(x);
const name = (r) => `Sample ${r}`;
const sig = (r, t = 5) => ({ n: name(r), r, t });
const fresh = (r, t = 5) => ({ ...sig(r, t), img: 'data:image/png;base64,AAAA', hand: true });
const F = { numCode: 'Sec01', enrReq: 'Cut line', track: 'UP', kpFrom: '12+000', kpTo: '13+000', dateFrom: '2026-12-20', dateTo: '2026-12-30', timeFrom: '08:00', timeTo: '16:00', ehsP: { 'Cold work': '' }, ehsPhotos: { 'Cold work': ['data:image/jpeg;base64,AAAA'] } };
const tap = (x = {}) => ({
  id: 'permit0001', project: 'CL1', type: 'TAP', status: 'open', number: 'CL1-TAP-0001', f: { ...F },
  sig: {}, bookins: [], dailyWindows: [], renewals: [], log: [], ...x,
});
const run = (old, next, role, extra = {}) => checkChange({ old, next, actor: { role, name: name(role) }, ...extra });
const refused = (re, ...a) => { const r = run(...a); assert.equal(r.ok, false, 'accepted'); assert.match(r.error, re); };
const accepted = (...a) => { const r = run(...a); assert.equal(r.ok, true, r.error); };
const edit = (o, fn) => { const n = c(o); fn(n); return n; };

for (const status of ['open', 'suspended', 'closing', 'cancelled']) {
  test(`${status}: PIC can book out and the PM can record it, nothing else`, () => {
    const o = tap({ status, bookins: [{ id: 'b', state: 'in', dwId: 'w' }], dailyWindows: [{ id: 'w', st: 'active' }] });
    const out = edit(o, (n) => { Object.assign(n.bookins[0], { state: 'out', outAt: 9, clear: true, late: false }); n.dailyWindows[0].ht = '10:00'; });
    accepted(o, out, 'PIC');
    refused(/may not/, o, out, 'EHS');
    accepted(out, edit(out, (n) => {
      Object.assign(n.bookins[0], { state: 'done', pmOut: sig('PMP') });
      Object.assign(n.dailyWindows[0], { st: 'handed-back', hpm: sig('PMP'), ha: 5 });
    }), 'PMP');
    if (status !== 'open') {
      const w = tap({ status, bookins: [{ id: 'b', state: 'requested' }] });
      refused(/book-in/, w, edit(w, (n) => Object.assign(n.bookins[0], { state: 'in', go: sig('PMP') })), 'PMP');
    }
  });
}

test('each approval needs its signature', () => {
  for (const [from, to, role] of [['pic', 'ehs', 'PIC'], ['ehs', 'pm', 'EHS'], ['pic', 'rejected', 'PIC'], ['pm', 'open', 'PMP'], ['open', 'suspended', 'EHS'], ['open', 'closing', 'PIC']]) {
    const o = tap({ status: from });
    refused(/signature missing/, o, { ...c(o), status: to }, role, { enrApproved: true });
  }
});

test('issue, close and cancel need a new drawing', () => {
  const o = tap({ status: 'closing' });
  refused(/drawing/, o, edit(o, (n) => { n.status = 'closed'; n.sig.closed = sig('PMP'); }), 'PMP');
  accepted(o, edit(o, (n) => { n.status = 'closed'; n.sig.closed = fresh('PMP'); }), 'PMP');
});

test('a SWAP cannot skip the Host', () => {
  const o = tap({ type: 'SWAP', status: 'ehs', number: undefined, f: { host: 'RME' } });
  refused(/Host/, o, edit(o, (n) => { n.status = 'pm'; n.sig.ehs = sig('EHS'); }), 'EHS');
  accepted(o, edit(o, (n) => { n.status = 'host'; n.sig.ehs = sig('EHS'); }), 'EHS');
});

test('PIC cannot confirm a window or give the go-ahead', () => {
  const o = tap({ dailyWindows: [{ id: 'w', st: 'requested' }], bookins: [{ id: 'b', state: 'requested', dwId: 'w' }] });
  refused(/daily window/, o, edit(o, (n) => { n.dailyWindows[0].st = 'confirmed'; }), 'PIC');
  refused(/book-in/, o, edit(o, (n) => { n.bookins[0].state = 'in'; }), 'PIC');
  refused(/confirmed daily ENR/, o, edit(o, (n) => Object.assign(n.bookins[0], { state: 'in', go: sig('PMP') })), 'PMP');
});

test('book-in needs a confirmed window and a finished previous book-in', () => {
  const ask = (n) => n.bookins.push({ id: 'b2', state: 'requested', dwId: 'w', inAt: 1 });
  const planned = tap({ dailyWindows: [{ id: 'w', st: 'planned' }] });
  refused(/confirmed/, planned, edit(planned, ask), 'PIC');
  const ok = tap({ dailyWindows: [{ id: 'w', st: 'confirmed' }] });
  accepted(ok, edit(ok, ask), 'PIC');
  const busy = { ...ok, bookins: [{ id: 'b', state: 'in' }] };
  refused(/not finished/, busy, edit(busy, ask), 'PIC');
});

test('ENR withdraws a confirmed window: the waiting book-in is closed with it', () => {
  const o = tap({ dailyWindows: [{ id: 'w', st: 'confirmed' }], bookins: [{ id: 'b', state: 'requested', dwId: 'w' }] });
  const n = edit(o, (x) => { x.dailyWindows[0].st = 'cancelled-enr'; x.bookins[0].state = 'done'; });
  accepted(o, n, 'PMP');
  refused(/may not/, o, n, 'PIC');
  refused(/only with its daily window/, o, edit(o, (x) => { x.bookins[0].state = 'done'; }), 'PMP');
  const active = tap({ dailyWindows: [{ id: 'w', st: 'active' }] });
  refused(/daily window/, active, edit(active, (x) => { x.dailyWindows[0].st = 'cancelled-enr'; }), 'PMP');
});

test('30 days, readable KPs on submit and resubmit', () => {
  const make = (f) => tap({ status: 'ehs', number: undefined, f: { ...F, ...f }, sig: { req: sig('PIC'), pic: sig('PIC') } });
  accepted(null, make({ dateFrom: '2026-12-01', dateTo: '2026-12-31' }), 'PIC');
  refused(/30 days/, null, make({ dateFrom: '2026-12-01', dateTo: '2027-01-01' }), 'PIC');
  refused(/KP/, null, make({ kpTo: '12-300' }), 'PIC');
  const rej = tap({ status: 'rejected', number: undefined });
  refused(/30 days/, rej, edit(rej, (n) => { n.status = 'ehs'; n.f.dateTo = '2027-03-01'; n.sig.req = sig('PIC'); n.sig.pic = sig('PIC'); }), 'PIC');
});

test('parseKp reads what the app reads', () => {
  for (const [s, m] of [['12+300', 12300], ['12', 12000], ['KP 12.5', 12500], ['١٢+٣٠٠', 12300], ['12-300', null], ['', null]]) {
    assert.equal(parseKp(s), m, s);
  }
});

test('no closure while people are inside or the line is not handed back', () => {
  const close = (n) => { n.status = 'closing'; n.closure = sig('PIC'); };
  for (const x of [{ bookins: [{ id: 'b', state: 'in' }] }, { bookins: [{ id: 'b', state: 'out' }] }, { dailyWindows: [{ id: 'w', st: 'active' }] }]) {
    const o = tap(x);
    refused(/before closing/, o, edit(o, close), 'PIC');
  }
});

test('renewals: PIC, EHS, PM in order, at most 4', () => {
  const o = tap({ renewals: [{ pic: sig('PIC', 1) }] });
  refused(/order/, o, edit(o, (n) => { n.renewals[0].pm = sig('PMP'); }), 'PMP');
  accepted(o, edit(o, (n) => { n.renewals[0].ehs = sig('EHS'); }), 'EHS');
  const full = tap({ renewals: [1, 2, 3, 4].map((t) => ({ pic: sig('PIC', t), ehs: sig('EHS', t), pm: sig('PMP', t) })) });
  refused(/at most 4/, full, edit(full, (n) => n.renewals.push({ pic: sig('PIC', 9) })), 'PIC');
});

test('an ENR notice covers the TAP only as it was signed', () => {
  const t = tap();
  const enr = { id: 'enrenr0001', project: 'CL1', type: 'ENR', status: 'approved', tapId: t.id, f: { tapScope: tapScope(t) }, sig: { pm: sig('PMP', 3) } };
  assert.equal(isEnrCurrent(enr, t), true);
  const moved = edit(t, (n) => { n.f.kpTo = '14+000'; });
  assert.equal(isEnrCurrent(enr, moved), false);
  assert.equal(isEnrCurrent(enr, edit(t, (n) => { n.f.workers = '9'; })), true, 'not part of the notice');
  // Only an outdated approval may be replaced.
  refused(/approval.rec/, enr, { ...c(enr), status: 'enr-rejected' }, 'PMP', { tap: t });
  accepted(enr, { ...c(enr), status: 'enr-rejected' }, 'PMP', { tap: moved });
  // Notices from before the snapshot: outdated once the TAP is resubmitted.
  const legacy = { ...enr, f: {} };
  assert.equal(isEnrCurrent(legacy, { ...t, sig: { req: sig('REQ', 1) } }), true);
  assert.equal(isEnrCurrent(legacy, { ...t, sig: { req: sig('REQ', 9) } }), false);
});

test('signature time is the server time; an offline book-out keeps its own', () => {
  const now = 1_800_000_000_000;
  const o = tap({ status: 'pic' });
  const n = edit(o, (x) => { x.status = 'ehs'; x.sig.pic = sig('PIC', 1000); x.log = [{ ...sig('PIC', 1000), w: 'a' }, { ...sig('PIC', 1000), w: 'b' }]; });
  const off = stampTimes(o, n, now);
  assert.equal(n.sig.pic.t, now);
  assert.notEqual(n.log[0].t, n.log[1].t);
  assert.ok(off.some((x) => x.path === 'sig.pic' && x.device === 1000), 'kept for the audit log');

  const b = tap({ bookins: [{ id: 'b', state: 'in' }] });
  const hourAgo = now - 3600_000;
  const out = edit(b, (x) => { Object.assign(x.bookins[0], { state: 'out', outAt: hourAgo }); x.log = [{ ...sig('PIC', hourAgo), w: 'out' }]; });
  stampTimes(b, out, now);
  assert.equal(out.bookins[0].outAt, hourAgo);
  assert.equal(out.log[0].t, hourAgo);
  const old = edit(b, (x) => Object.assign(x.bookins[0], { state: 'out', outAt: 5 }));
  stampTimes(b, old, now);
  assert.equal(old.bookins[0].outAt, now, 'implausible time');
});

test('a TAP and its ENR notice follow whose work it is', () => {
  const waiting = (f, x = {}) => tap({ status: 'pm', number: undefined, f: { ...F, ...f }, ...x });
  assert.equal(pmOf(waiting({ company: 'ALSTOM' })), 'PMA');
  assert.equal(pmOf(waiting({ company: 'Subcontractor', workFor: 'ALSTOM' })), 'PMA');
  assert.equal(pmOf(waiting({ company: 'Subcontractor', workFor: 'RME' })), 'PMP');
  assert.equal(pmOf(waiting({ company: 'RME' })), 'PMP');
  assert.equal(pmOf(tap({ f: { company: 'ALSTOM' }, sig: { pm: sig('PMP') } })), 'PMP', 'stays with its issuer');
  assert.equal(pmOf(waiting({ company: 'ALSTOM' }, { sig: { pm: sig('REQ') } })), 'PMA', 'only a PM signature counts');

  const t = waiting({ company: 'ALSTOM' });
  const enr = (r) => ({ id: 'enrenr0001', project: 'CL1', type: 'ENR', status: 'enr-sent', tapId: t.id, f: { tapScope: tapScope(t) }, sig: { pm: sig(r) } });
  accepted(null, enr('PMA'), 'PMA', { tap: t });
  refused(/may not create/, null, enr('PMP'), 'PMP', { tap: t });

  // The work moved from the partner to ALSTOM: ALSTOM's PM replaces the notice.
  const old = { ...enr('PMP'), f: { tapScope: tapScope(waiting({ company: 'RME' })) } };
  for (const status of ['enr-sent', 'enr-endorsed', 'approved']) {
    const o = { ...c(old), status };
    accepted(o, { ...c(o), status: 'enr-rejected' }, 'PMA', { tap: t });
    refused(/may not|approval.rec/, enr('PMP'), { ...enr('PMP'), status: 'enr-rejected' }, 'PMA', { tap: t });
  }
});

test('the PIC requests: one act signs both boxes and goes to EHS', () => {
  const both = { req: sig('PIC'), pic: sig('PIC') };
  const make = (x) => tap({ status: 'ehs', number: undefined, sig: both, ...x });
  accepted(null, make(), 'PIC');
  refused(/only the PIC/, null, make({ sig: { req: sig('REQ'), pic: sig('REQ') } }), 'REQ');
  refused(/signature missing: sig.pic/, null, make({ sig: { req: sig('PIC') } }), 'PIC');
  refused(/signature missing: sig.req/, null, make({ sig: { pic: sig('PIC') } }), 'PIC');
  refused(/start at EHS/, null, make({ status: 'pm' }), 'PIC');

  // Returned by EHS: the PIC revises it, and EHS sees it again.
  const rej = make({ status: 'rejected', rej: sig('EHS', 6), sig: { req: sig('PIC', 1), pic: sig('PIC', 1) } });
  const again = edit(rej, (n) => { n.status = 'ehs'; n.f.kpTo = '14+000'; n.sig = { req: sig('PIC', 9), pic: sig('PIC', 9) }; });
  accepted(rej, again, 'PIC');
  refused(/may not/, rej, again, 'EHS');
  refused(/signature missing/, rej, edit(again, (n) => { delete n.sig.pic; }), 'PIC');

  // A request sent before this change still waits for the PIC's check.
  const old = tap({ status: 'pic', number: undefined, sig: { req: sig('REQ', 1) } });
  accepted(old, edit(old, (n) => { n.status = 'ehs'; n.sig.pic = sig('PIC'); }), 'PIC');
});

test('only the PIC who requested the permit books in and out', () => {
  const other = { role: 'PIC', name: 'Second PIC' };
  const by = (old, next, actor) => checkChange({ old, next, actor });
  const o = tap({ sig: { pic: sig('PIC', 1) } });
  const ask = edit(o, (n) => n.bookins.push({ id: 'b', state: 'requested', inAt: 1 }));
  accepted(o, ask, 'PIC');
  assert.match(by(o, ask, other).error, /who requested/);

  const inside = { ...o, bookins: [{ id: 'b', state: 'in' }] };
  const out = edit(inside, (n) => Object.assign(n.bookins[0], { state: 'out', outAt: 9, clear: true, late: false }));
  assert.match(by(inside, out, other).error, /who requested/);
  accepted(inside, out, 'PIC');
  // Booked in by another PIC before this rule: that PIC can still leave.
  const theirs = { ...o, bookins: [{ id: 'b', state: 'in', pic: 'Second PIC' }] };
  const left = edit(theirs, (n) => Object.assign(n.bookins[0], { state: 'out', outAt: 9, clear: true, late: false }));
  assert.equal(by(theirs, left, other).ok, true, by(theirs, left, other).error);
});

test('daily working time is required and at most 12 hours, for every type', () => {
  for (const type of ['TAP', 'GWP', 'SWAP']) {
    const make = (timeFrom, timeTo) => tap({
      type, status: 'ehs', number: undefined, f: { ...F, numCode: type === 'TAP' ? 'Sec01' : 'EIS01', timeFrom, timeTo }, sig: { req: sig('PIC'), pic: sig('PIC') },
    });
    for (const [a, b] of [['08:00', '20:00'], ['20:00', '08:00'], ['23:30', '02:00']]) accepted(null, make(a, b), 'PIC');
    for (const [a, b] of [['08:00', '08:00'], ['08:00', '20:01'], ['20:00', '08:30']]) refused(/12 hours/, null, make(a, b), 'PIC');
    for (const [a, b] of [['', '10:00'], ['08:00', undefined], ['25:00', '10:00'], ['x', 'y']]) refused(/Time from and Time to/, null, make(a, b), 'PIC');
  }
  const rej = tap({ status: 'rejected', number: undefined });
  refused(/12 hours/, rej, edit(rej, (n) => { n.status = 'ehs'; n.f.timeTo = '08:00'; n.sig = { req: sig('PIC'), pic: sig('PIC') }; }), 'PIC');
});

test('attached photos: images only, and not too many', () => {
  const img = 'data:image/jpeg;base64,AAAA';
  const make = (f) => tap({ status: 'ehs', number: undefined, f: { ...F, ...f }, sig: { req: sig('PIC'), pic: sig('PIC') } });
  accepted(null, make({ workersPhotos: [img, 'ptwimg:' + 'a'.repeat(64)], ehsP: { 'Hot work': '' }, ehsPhotos: { 'Hot work': [img] } }), 'PIC');
  refused(/photo/, null, make({ workersPhotos: Array(7).fill(img) }), 'PIC');
  refused(/photo/, null, make({ ehsPhotos: { 'Hot work': Array(4).fill(img) } }), 'PIC');
  for (const bad of [['https://example.com/x.jpg'], 'x', [{ a: 1 }]]) {
    refused(/photo/, null, make({ workersPhotos: bad }), 'PIC');
    refused(/photo/, null, make({ ehsPhotos: { 'Hot work': bad } }), 'PIC');
  }
  refused(/photo/, null, make({ ehsPhotos: ['x'] }), 'PIC');
});

test('TAP and GWP: the PIC names each EHS permit with its photo, at least one', () => {
  const img = 'data:image/jpeg;base64,AAAA';
  for (const type of ['TAP', 'GWP']) {
    const make = (f) => {
      const { ehsP, ehsPhotos, ...rest } = F;
      return tap({ type, status: 'ehs', number: undefined, sig: { req: sig('PIC'), pic: sig('PIC') },
        f: { ...rest, numCode: type === 'TAP' ? 'Sec01' : 'EIS01', ...f } });
    };
    const hot = { ehsP: { 'Hot work': '' }, ehsPhotos: { 'Hot work': [img] } };
    accepted(null, make(hot), 'PIC');
    accepted(null, make({ ehsP: { Other: 'Diving' }, ehsPhotos: { Other: [img] } }), 'PIC');
    for (const f of [{}, { ehsP: {} }, { ehsNone: true }, { ehsP: 'x' }, { ehsP: ['x'] },
      { ehsP: { 'Hot work': '' } }, { ehsP: { 'Hot work': '' }, ehsPhotos: { 'Hot work': [] } },
      { ehsP: { 'Hot work': '', Lifting: '' }, ehsPhotos: { 'Hot work': [img] } },
      { ehsP: { Other: ' ' }, ehsPhotos: { Other: [img] } }]) {
      refused(/EHS permit/, null, make(f), 'PIC');
    }
  }
  // Returned before this rule: attached when it is sent again.
  const { ehsP, ehsPhotos, ...before } = F;
  const rej = tap({ status: 'rejected', number: undefined, f: before });
  const again = edit(rej, (n) => { n.status = 'ehs'; n.sig = { req: sig('PIC'), pic: sig('PIC') }; });
  refused(/EHS permit/, rej, again, 'PIC');
  accepted(rej, edit(again, (n) => { n.f.ehsP = ehsP; n.f.ehsPhotos = ehsPhotos; }), 'PIC');
  // Already in approval: carries on as it is.
  const waiting = tap({ status: 'ehs', number: undefined, f: before, sig: { req: sig('PIC', 1), pic: sig('PIC', 1) } });
  accepted(waiting, edit(waiting, (n) => { n.status = 'pm'; n.sig.ehs = sig('EHS'); }), 'EHS');
});
