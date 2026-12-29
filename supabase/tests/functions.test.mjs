// End-to-end: Edge Function handlers + real SQL (PGlite). Walks a GWP from
// request to issue and a TAP through the two-stage external ENR approval.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { migratedDb, pgliteDb } from './pglite_db.mjs';
import { handleCommit, handleEnrLink, handleVerify, LINK_TTL_MS } from '../functions/_shared/handlers.ts';

const USERS = {
  req: ['00000000-0000-4000-8000-000000000001', 'Sample Requester', 'ALSTOM', [['CL1', 'REQ']]],
  pic: ['00000000-0000-4000-8000-000000000002', 'Sample PIC', 'ALSTOM', [['CL1', 'PIC']]],
  ehs: ['00000000-0000-4000-8000-000000000003', 'Sample EHS', 'ALSTOM', [['CL1', 'EHS']]],
  pma: ['00000000-0000-4000-8000-000000000004', 'Sample ALSTOM PM', 'ALSTOM', [['CL1', 'PMA']]],
  pmp: ['00000000-0000-4000-8000-000000000005', 'Sample Partner PM', 'RME', [['CL1', 'PMP']]],
  other: ['00000000-0000-4000-8000-000000000006', 'Sample CP User', 'CP', [['CL2', 'REQ']]],
};
// Over 1 KB, so it is stored in permit_images like a real drawing.
const SIGNATURE = 'data:image/png;base64,iVBORw0KGgo' + 'A'.repeat(1500);

let db;
const store = {}; // id -> { permit, version } as the app would hold it

function req(who, body, extra = {}) {
  return {
    method: 'POST', url: 'https://x.supabase.co/functions/v1/ptw-commit', body,
    header: (n) => ({ authorization: who ? `Bearer jwt-${who}` : null, 'x-forwarded-for': extra.ip ?? '10.0.0.1' })[n.toLowerCase()] ?? null,
  };
}
const role = (who) => USERS[who][3][0][1];
const name = (who) => USERS[who][1];
const sig = (who, t) => ({ n: name(who), r: role(who), t });
const fresh = (who, t) => ({ ...sig(who, t), img: SIGNATURE, hand: true });
const DATES = { dateFrom: '2026-12-20', dateTo: '2026-12-27', timeFrom: '08:00', timeTo: '16:00', ehsP: { 'Cold work': '' }, ehsPhotos: { 'Cold work': ['data:image/jpeg;base64,AAAA'] } };
const log = (who, t, w) => ({ t, r: role(who), n: name(who), w });

async function save(who, permits, now = Date.now()) {
  const res = await handleCommit(db, req(who, {
    project: 'CL1', role: role(who), op: 'save',
    permits: permits.map((p) => ({ permit: p, version: store[p.id]?.version ?? null })),
  }), now);
  if (res.status === 200) for (const x of res.body.permits) store[x.permit.id] = x;
  return res;
}
const cur = (id) => structuredClone(store[id].permit);

async function link(method, params, ip = '10.0.0.9', now = Date.now()) {
  const url = new URL('https://x.supabase.co/functions/v1/enr-link');
  if (method === 'GET') for (const [k, v] of Object.entries(params)) url.searchParams.set(k, String(v));
  return handleEnrLink(db, {
    method, url: url.toString(), body: method === 'POST' ? params : null,
    header: (n) => (n.toLowerCase() === 'x-forwarded-for' ? ip : null),
  }, now);
}

before(async () => {
  const pg = await migratedDb();
  const tokens = {};
  for (const [k, [id, full, company, roles]] of Object.entries(USERS)) {
    tokens[`jwt-${k}`] = id;
    await pg.query('insert into auth.users (id) values ($1)', [id]);
    await pg.query('insert into public.profiles (user_id, full_name, company_code) values ($1, $2, $3)', [id, full, company]);
    for (const [p, r] of roles) await pg.query('insert into public.memberships values ($1, $2, $3)', [id, p, r]);
  }
  db = pgliteDb(pg, tokens);
});

test('GWP: PIC request -> EHS -> PM issue, server numbers and #CODEs', async () => {
  const p = {
    id: 'gwp0000001', project: 'CL1', type: 'GWP', status: 'ehs',
    f: { company: 'ALSTOM', workFor: 'ALSTOM', numCode: 'EIS01', desc: 'Sample cable pulling', ...DATES },
    sig: { req: { ...sig('pic', 1), v: 'FAKE01' }, pic: sig('pic', 1) }, bookins: [], renewals: [], log: [log('pic', 1, 'Request submitted')],
  };
  let r = await save('pic', [p]);
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.equal(store[p.id].version, 1);
  assert.equal(store[p.id].permit.number, undefined);
  assert.match(store[p.id].permit.sig.req.v, /^[0-9A-F]{8}$/, 'server replaces the client #CODE');

  assert.match(store[p.id].permit.sig.pic.v, /^[0-9A-F]{8}$/);

  let n = cur(p.id);
  n.status = 'pm'; n.sig.ehs = sig('ehs', 3);
  assert.equal((await save('ehs', [n])).status, 200);

  n = cur(p.id);
  n.status = 'open'; n.number = 'CL1-GWP-9999'; n.sig.pm = fresh('pmp', 4);
  r = await save('pmp', [n]);
  assert.equal(r.status, 403, 'GWP for ALSTOM is issued by PMA, not PMP');

  n.sig.pm = fresh('pma', 4);
  r = await save('pma', [n]);
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.equal(store[p.id].permit.number, 'ALS-LT1-EIS01-OPC-GWP-FRM-0001', 'server number, client value ignored');
  assert.equal(store[p.id].version, 3);
});

test('wrong role, missing membership, missing token, stale version', async () => {
  const p = cur('gwp0000001');
  p.log.push(log('pic', 5, 'note'));
  // REQ is not allowed to touch an open permit.
  const asReq = { ...structuredClone(p), log: [...p.log.slice(0, -1), log('req', 5, 'x')] };
  assert.equal((await save('req', [asReq])).status, 403);

  // Claiming a role the account does not hold.
  const claim = await handleCommit(db, req('pic', {
    project: 'CL1', role: 'PMA', op: 'save', permits: [{ permit: p, version: 3 }],
  }));
  assert.equal(claim.status, 403);
  assert.match(claim.body.error, /no PMA role/);

  const other = await handleCommit(db, req('other', { project: 'CL1', role: 'REQ', op: 'save', permits: [{ permit: p }] }));
  assert.equal(other.status, 403);

  const anon = await handleCommit(db, req(null, { project: 'CL1', role: 'PIC', op: 'save', permits: [{ permit: p }] }));
  assert.equal(anon.status, 401);

  const stale = await handleCommit(db, req('pic', {
    project: 'CL1', role: 'PIC', op: 'save', permits: [{ permit: p, version: 2 }],
  }));
  assert.equal(stale.status, 409);
});

test('TAP + two-stage external ENR, then issue', async () => {
  const tap = {
    id: 'tap0000001', project: 'CL1', type: 'TAP', status: 'ehs',
    f: { company: 'RME', numCode: 'Sec01', enrReq: 'Cut line', track: 'UP', line: 'Sample line', kpFrom: '12+000', kpTo: '13+000', ...DATES,
      workersPhotos: ['data:image/jpeg;base64,' + 'W'.repeat(3000)] },
    sig: { req: sig('pic', 10), pic: sig('pic', 10) }, bookins: [], renewals: [], log: [],
  };
  assert.equal((await save('pic', [tap])).status, 200);
  let n = cur(tap.id); n.status = 'pm'; n.sig.ehs = sig('ehs', 12);
  assert.equal((await save('ehs', [n])).status, 200);

  n = cur(tap.id); n.status = 'open'; n.dailyWindows = [{ id: 'w1', date: '2026-12-21', ps: '08:00', pe: '14:00', st: 'planned' }]; n.sig.pm = fresh('pmp', 13);
  const early = await save('pmp', [n]);
  assert.equal(early.status, 403);
  assert.match(early.body.error, /Master ENR/);

  // PM creates the ENR notice (client-sent tokens are dropped).
  const enr = {
    id: 'enr0000001', project: 'CL1', type: 'ENR', status: 'enr-sent', tapId: tap.id, number: 'CL1-ENR-7777',
    f: { track: 'UP', stage1Token: 'forged', stage1ExpiresAt: 9e15 }, sig: { pm: sig('pmp', 14) }, log: [],
  };
  const tapLog = cur(tap.id); tapLog.log.push(log('pmp', 14, 'ENR Notice prepared'));
  let r = await save('pmp', [enr, tapLog]);
  assert.equal(r.status, 200, JSON.stringify(r.body));
  const storedEnr = store[enr.id].permit;
  assert.equal(storedEnr.number, 'CL1-ENR-0001');
  assert.equal(storedEnr.f.stage1Token, undefined);
  assert.ok(storedEnr.f.stage1ExpiresAt > Date.now() && storedEnr.f.stage1ExpiresAt < 9e15);

  // Only the TAP's PM gets the link token.
  const denied = await handleCommit(db, req('pma', { project: 'CL1', role: 'PMA', op: 'enr-link', permitId: enr.id, stage: 1 }));
  assert.equal(denied.status, 403);
  const l1 = await handleCommit(db, req('pmp', { project: 'CL1', role: 'PMP', op: 'enr-link', permitId: enr.id, stage: 1 }));
  assert.equal(l1.status, 200);
  const t1 = l1.body.token;
  assert.match(t1, /^[0-9a-f]{64}$/);
  assert.equal((await handleCommit(db, req('pmp', { project: 'CL1', role: 'PMP', op: 'enr-link', permitId: enr.id, stage: 1 }))).body.token, t1, 'same token until re-issued');
  assert.equal((await handleCommit(db, req('pmp', { project: 'CL1', role: 'PMP', op: 'enr-link', permitId: enr.id, stage: 2 }))).status, 409);

  // External engineer opens Link #1.
  const no = 'CL1-ENR-0001';
  assert.equal((await link('GET', { no, stage: 1, token: 'f'.repeat(64) })).status, 404);
  assert.equal((await link('GET', { no: 'CL1-ENR-0002', stage: 1, token: t1 })).status, 404);
  r = await link('GET', { no, stage: 1, token: t1 });
  assert.equal(r.status, 200);
  assert.equal(r.body.state, 'valid');
  assert.equal(r.body.enr.log, undefined, 'no internal log in public view');
  assert.ok(!/workersPhotos|WWWW/.test(JSON.stringify(r.body)), 'no attached photos in public view');
  assert.equal((await link('GET', { no, stage: 1, token: t1 }, '10.0.0.9', Date.now() + LINK_TTL_MS + 1)).status, 410);

  // Stage 2 not usable yet.
  assert.equal((await link('POST', { no, stage: 2, token: t1, decision: 'Approved', name: 'X', signature: SIGNATURE })).status, 404);

  r = await link('POST', { no, stage: 1, token: t1, action: 'endorse', name: 'Sample Resident Engineer', date: '2026-12-15', signature: SIGNATURE });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.match(r.body.code, /^[0-9A-F]{8}$/);
  const endorseCode = r.body.code;
  r = await link('POST', { no, stage: 1, token: t1, action: 'endorse', name: 'Sample Resident Engineer', signature: SIGNATURE });
  assert.equal(r.status, 409, 'Link #1 is single use');
  const done = await link('GET', { no, stage: 1, token: t1 });
  assert.equal(done.body.state, 'completed');
  assert.equal(done.body.enr.endorse.sig, SIGNATURE, 'portal sees the drawing, not a reference');
  const row = (await db.permits([enr.id]))[0].data;
  assert.match(row.endorse.sig, /^ptwimg:[0-9a-f]{64}$/, 'stored outside the permit');

  // PM re-issues Link #2: the first one stops working.
  const l2a = (await handleCommit(db, req('pmp', { project: 'CL1', role: 'PMP', op: 'enr-link', permitId: enr.id, stage: 2 }))).body.token;
  const re = await handleCommit(db, req('pmp', { project: 'CL1', role: 'PMP', op: 'enr-link', permitId: enr.id, stage: 2, reissue: true }));
  assert.equal(re.status, 200);
  const t2 = re.body.token;
  assert.notEqual(t2, l2a);
  assert.equal((await link('GET', { no, stage: 2, token: l2a })).status, 410);

  r = await link('POST', { no, stage: 2, token: t2, decision: 'Approved', name: 'sample resident engineer', signature: SIGNATURE });
  assert.equal(r.status, 400, 'track engineer must differ');
  r = await link('POST', { no, stage: 2, token: t2, decision: 'Maybe', name: 'Sample Track Engineer', signature: SIGNATURE });
  assert.equal(r.status, 400);
  r = await link('POST', { no, stage: 2, token: t2, decision: 'Approved', name: 'Sample Track Engineer', signature: 'short' });
  assert.equal(r.status, 400);
  r = await link('POST', { no, stage: 2, token: t2, decision: 'Approved', name: 'Sample Track Engineer', signature: 'data:text/html;base64,' + 'A'.repeat(300) });
  assert.equal(r.status, 400, 'only PNG data URIs');
  r = await link('POST', { no, stage: 2, token: t2, decision: 'Approved with conditions', conditions: 'Speed 30', name: 'Sample Track Engineer', enrRefNo: 'REF-1', signature: SIGNATURE });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.equal(r.body.enr.status, 'approved');

  // Verify the printed #CODE.
  const v = await handleVerify(db, { method: 'GET', url: `https://x/verify-code?code=%23${endorseCode.toLowerCase()}`, header: () => '10.0.0.7' });
  assert.equal(v.status, 200);
  assert.equal(v.body.valid, true);
  assert.equal(v.body.matches[0].number, no);
  assert.equal(v.body.matches[0].signer_role, 'ENR');
  const bad = await handleVerify(db, { method: 'GET', url: 'https://x/verify-code?code=00000000', header: () => '10.0.0.7' });
  assert.equal(bad.body.valid, false);

  // Now the TAP can be issued.
  n = cur(tap.id); n.status = 'open'; n.dailyWindows = [{ id: 'w1', date: '2026-12-21', ps: '08:00', pe: '14:00', st: 'planned' }]; n.sig.pm = fresh('pmp', 20);
  r = await save('pmp', [n]);
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.equal(store[tap.id].permit.number, 'ALS-LT1-Sec01-OPC-TAP-FRM-0001');
});

test('no second ENR notice once the TAP is issued', async () => {
  const enr = {
    id: 'enr0000009', project: 'CL1', type: 'ENR', status: 'enr-sent', tapId: 'tap0000001',
    f: {}, sig: { pm: sig('pmp', 30) }, log: [],
  };
  // TAP is open now, so a new ENR is refused.
  assert.equal((await save('pmp', [enr])).status, 403);
});

test('public endpoints are rate limited per IP', async () => {
  let last;
  for (let i = 0; i < 31; i++) {
    last = await handleVerify(db, { method: 'GET', url: 'https://x/verify-code?code=ABCDEF12', header: () => '10.9.9.9' });
  }
  assert.equal(last.status, 429);
  const elsewhere = await handleVerify(db, { method: 'GET', url: 'https://x/verify-code?code=ABCDEF12', header: () => '10.9.9.8' });
  assert.equal(elsewhere.status, 200);
});

test('photos and drawings are stored once, outside the permit', async () => {
  const photo = 'data:image/jpeg;base64,' + 'B'.repeat(5000);
  const drawing = 'data:image/png;base64,' + 'C'.repeat(3000);
  const p = {
    id: 'gwpimg0001', project: 'CL1', type: 'GWP', status: 'ehs',
    f: { company: 'ALSTOM', workFor: 'ALSTOM', numCode: 'EIS01', desc: 'Sample photo test', photos: [photo], ...DATES },
    sig: { req: { ...sig('pic', 40), img: drawing }, pic: { ...sig('pic', 40), img: drawing } }, bookins: [], renewals: [], log: [log('pic', 40, 'Request submitted')],
  };
  let r = await save('pic', [p]);
  assert.equal(r.status, 200, JSON.stringify(r.body));
  const stored = store[p.id].permit;
  assert.match(stored.f.photos[0], /^ptwimg:[0-9a-f]{64}$/);
  assert.match(stored.sig.req.img, /^ptwimg:[0-9a-f]{64}$/);
  assert.ok(!JSON.stringify(stored).includes('BBBB'), 'no photo bytes in the permit row');
  const hash = stored.f.photos[0].slice('ptwimg:'.length);
  assert.deepEqual(await db.images('CL1', [hash]), { [hash]: photo });
  assert.equal((await db.images('CL2', [hash]))[hash], undefined, 'images are per project');

  // EHS sends the references back (no re-upload); the server accepts them.
  let n = cur(p.id);
  n.status = 'pm'; n.sig.ehs = sig('ehs', 41);
  r = await save('ehs', [n]);
  assert.equal(r.status, 200, JSON.stringify(r.body));

  // A reference to an image the project does not have is refused.
  const ghost = { ...structuredClone(p), id: 'gwpimg0002', f: { ...p.f, photos: ['ptwimg:' + 'f'.repeat(64)] } };
  r = await save('pic', [ghost]);
  assert.equal(r.status, 409);
  assert.match(r.body.error, /missing on the server/);

  n = cur(p.id);
  n.f.photos = ['ptwimg:../../etc'];
  assert.equal((await save('ehs', [n])).status, 400);
});
