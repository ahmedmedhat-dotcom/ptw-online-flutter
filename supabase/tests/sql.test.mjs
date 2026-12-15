// Runs the real migrations in PGlite (Postgres in WASM, no Docker) and checks
// RLS, privileges, numbering, optimistic locking, single-use links and rate limits.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { PGlite } from '@electric-sql/pglite';

const root = new URL('../', import.meta.url);
const read = (p) => readFileSync(new URL(p, root), 'utf8');

const U = {
  alice: '00000000-0000-4000-8000-00000000000a', // ALSTOM, REQ on CL1
  bob: '00000000-0000-4000-8000-00000000000b',   // RME, PMP on CL1
  carol: '00000000-0000-4000-8000-00000000000c', // CP, REQ on CL2 only
  admin: '00000000-0000-4000-8000-0000000000ad',
};

let db;

/** Runs [fn] as [role] with JWT subject [uid], inside a rolled-back transaction. */
async function as(role, uid, fn) {
  await db.exec('begin');
  try {
    await db.query(`select set_config('request.jwt.claim.sub', $1, true)`, [uid ?? '']);
    await db.exec(`set local role ${role}`);
    return await fn();
  } finally {
    await db.exec('rollback');
  }
}

const permitRow = (id, project, extra = {}) => ({
  id, project, type: 'GWP', status: 'pic', number: null, tap_id: null,
  data: { id, project, type: 'GWP', status: 'pic', f: {} },
  expected_version: null, user_id: U.alice, ...extra,
});

async function apply(permits = [], { codes = [], links = [], used = [], audit = [] } = {}) {
  const r = await db.query(
    'select public.ptw_apply_changes($1::jsonb, $2::jsonb, $3::jsonb, $4::jsonb, $5::jsonb) as v',
    [JSON.stringify(permits), JSON.stringify(codes), JSON.stringify(links), JSON.stringify(used), JSON.stringify(audit)],
  );
  return r.rows[0].v;
}

before(async () => {
  db = new PGlite();
  await db.exec(read('tests/supabase_stub.sql'));
  const dir = new URL('migrations/', root);
  for (const f of readdirSync(dir).filter((x) => x.endsWith('.sql')).sort()) {
    await db.exec(readFileSync(new URL(f, dir), 'utf8'));
  }
  await db.exec(`
    insert into auth.users (id) values ('${U.alice}'), ('${U.bob}'), ('${U.carol}'), ('${U.admin}');
    insert into public.profiles (user_id, full_name, company_code, is_admin) values
      ('${U.alice}', 'Sample Requester', 'ALSTOM', false),
      ('${U.bob}', 'Sample Partner PM', 'RME', false),
      ('${U.carol}', 'Sample CP Requester', 'CP', false),
      ('${U.admin}', 'Sample Admin', 'ALSTOM', true);
    insert into public.memberships values
      ('${U.alice}', 'CL1', 'REQ'), ('${U.bob}', 'CL1', 'PMP'), ('${U.carol}', 'CL2', 'REQ');
  `);
  await apply([permitRow('permitcl1a', 'CL1'), permitRow('permitcl2a', 'CL2', { user_id: U.carol })]);
});

test('secret is generated server-side: 64 hex chars', async () => {
  const r = await db.query('select public.ptw_code_secret() as s');
  assert.match(r.rows[0].s, /^[0-9a-f]{64}$/);
});

test('members read only their projects; anon reads nothing', async () => {
  const ids = async (role, uid) => as(role, uid, async () =>
    (await db.query('select id from public.permits order by id')).rows.map((r) => r.id));
  assert.deepEqual(await ids('authenticated', U.alice), ['permitcl1a']);
  assert.deepEqual(await ids('authenticated', U.bob), ['permitcl1a']);
  assert.deepEqual(await ids('authenticated', U.carol), ['permitcl2a']);
  await assert.rejects(ids('anon', null), /permission denied/, 'anon has no table access at all');
});

test('deactivated user loses read access', async () => {
  await db.query('update public.profiles set active = false where user_id = $1', [U.bob]);
  try {
    const rows = await as('authenticated', U.bob, async () =>
      (await db.query('select id from public.permits')).rows);
    assert.equal(rows.length, 0);
  } finally {
    await db.query('update public.profiles set active = true where user_id = $1', [U.bob]);
  }
});

test('clients cannot write permits, codes or audit directly', async () => {
  for (const sql of [
    `insert into public.permits (id, project, type, status, data) values ('forgedxyz1', 'CL1', 'GWP', 'open', '{}')`,
    `update public.permits set status = 'open' where id = 'permitcl1a'`,
    `delete from public.permits where id = 'permitcl1a'`,
    `insert into public.signature_codes (code, permit_id, act, signer_name, signer_role, signed_at) values ('ABCDEF12', 'permitcl1a', 'x', 'x', 'PMP', now())`,
    `insert into public.audit_log (actor_name, actor_role, action) values ('x', 'PMP', 'x')`,
  ]) {
    await assert.rejects(as('authenticated', U.alice, () => db.query(sql)), /permission denied/, sql);
  }
});

test('clients cannot reach private schema or service RPCs', async () => {
  for (const sql of [
    'select * from private.enr_links',
    'select * from private.settings',
    'select public.ptw_code_secret()',
    `select public.next_permit_number('CL1', 'GWP')`,
    `select public.ptw_apply_changes('[]', '[]', '[]', '[]', '[]')`,
    `select * from public.ptw_enr_link_lookup('x')`,
    `select public.ptw_rate_limit('x', 1, 60)`,
  ]) {
    for (const [role, uid] of [['authenticated', U.alice], ['anon', null]]) {
      await assert.rejects(as(role, uid, () => db.query(sql)), /permission denied/, `${role}: ${sql}`);
    }
  }
});

test('users cannot make themselves admin or add memberships', async () => {
  await as('authenticated', U.alice, async () => {
    const r = await db.query('update public.profiles set is_admin = true where user_id = $1', [U.alice]);
    assert.equal(r.affectedRows ?? 0, 0);
    await assert.rejects(
      db.query(`insert into public.memberships values ($1, 'CL2', 'PMA')`, [U.alice]),
      /row-level security/,
    );
  });
  const r = await db.query('select is_admin from public.profiles where user_id = $1', [U.alice]);
  assert.equal(r.rows[0].is_admin, false);
});

test('profiles: co-members visible, other projects hidden', async () => {
  const names = await as('authenticated', U.alice, async () =>
    (await db.query('select full_name from public.profiles order by full_name')).rows.map((r) => r.full_name));
  assert.deepEqual(names, ['Sample Partner PM', 'Sample Requester']);
});

test('numbering is per project/type and never repeats', async () => {
  const next = async (p, t) => (await db.query('select public.next_permit_number($1, $2) as n', [p, t])).rows[0].n;
  assert.equal(await next('CL1', 'TAP'), 'CL1-TAP-0001');
  assert.equal(await next('CL1', 'TAP'), 'CL1-TAP-0002');
  assert.equal(await next('CL2', 'TAP'), 'CL2-TAP-0001');
  assert.equal(await next('CL1', 'GWP'), 'CL1-GWP-0001');
});

test('stale version is rejected (no lost updates)', async () => {
  const v = await apply([permitRow('permitver1', 'CL1')]);
  assert.equal(v.permitver1, 1);
  const upd = (ver) => permitRow('permitver1', 'CL1', { status: 'ehs', expected_version: ver });
  assert.equal((await apply([upd(1)])).permitver1, 2);
  await assert.rejects(apply([upd(1)]), /ptw_conflict/);
});

test('a failed batch writes nothing (atomic)', async () => {
  await assert.rejects(apply(
    [permitRow('permitatom1', 'CL1')],
    { used: [{ token_hash: 'does-not-exist' }] },
  ), /ptw_link_used/);
  const r = await db.query(`select count(*)::int as n from public.permits where id = 'permitatom1'`);
  assert.equal(r.rows[0].n, 0);
});

test('ENR link: single use, revocation, lookup', async () => {
  const link = (hash, stage, extra = {}) => ({
    token_hash: hash, token: `tok-${hash}`, permit_id: 'permitcl1a', stage,
    expires_at_ms: Date.now() + 7 * 864e5, created_by: U.bob, ...extra,
  });
  await apply([], { links: [link('h1', 1)] });
  const cur = (await db.query(`select * from public.ptw_enr_link_current('permitcl1a', 1::smallint)`)).rows;
  assert.equal(cur[0].token, 'tok-h1');

  await apply([], { used: [{ token_hash: 'h1' }] });
  await assert.rejects(apply([], { used: [{ token_hash: 'h1' }] }), /ptw_link_used/);
  const used = (await db.query(`select * from public.ptw_enr_link_lookup('h1')`)).rows[0];
  assert.ok(used.used_at);

  await apply([], { links: [link('h2', 1)] });
  await apply([], { links: [link('h3', 1, { revoke_stage: 1 })] });
  const h2 = (await db.query(`select * from public.ptw_enr_link_lookup('h2')`)).rows[0];
  assert.ok(h2.revoked_at, 'reissue revokes the previous unused link');
  await assert.rejects(apply([], { used: [{ token_hash: 'h2' }] }), /ptw_link_used/);
  assert.equal(
    (await db.query(`select token from public.ptw_enr_link_current('permitcl1a', 1::smallint)`)).rows[0].token,
    'tok-h3',
  );
});

test('rate limit allows N hits per window', async () => {
  const hit = async () => (await db.query(`select public.ptw_rate_limit('ip:test', 2, 600) as ok`)).rows[0].ok;
  assert.equal(await hit(), true);
  assert.equal(await hit(), true);
  assert.equal(await hit(), false);
});

test('codes and audit rows are stored by the service batch', async () => {
  await apply([], {
    codes: [{ code: 'A1B2C3D4', permit_id: 'permitcl1a', act: 'sig.pic', signer_name: 'Sample PIC',
      signer_role: 'PIC', signed_at_ms: Date.now(), user_id: U.bob }],
    audit: [{ user_id: U.bob, actor_name: 'Sample PIC', actor_role: 'PIC', action: 'approve',
      permit_id: 'permitcl1a', old_status: 'pic', new_status: 'ehs', detail: {} }],
  });
  const seen = await as('authenticated', U.alice, async () =>
    (await db.query(`select code from public.signature_codes where code = 'A1B2C3D4'`)).rows.length);
  assert.equal(seen, 1);
  const hidden = await as('authenticated', U.carol, async () =>
    (await db.query(`select code from public.signature_codes where code = 'A1B2C3D4'`)).rows.length);
  assert.equal(hidden, 0);
});

test('images: members read their project only; clients cannot write', async () => {
  const h = 'a'.repeat(64);
  await db.query(`insert into public.permit_images (project, hash, data) values ('CL1', $1, 'data:image/png;base64,AAAA')`, [h]);
  const read = async (uid) => as('authenticated', uid, async () =>
    (await db.query('select hash from public.permit_images')).rows.map((r) => r.hash));
  assert.deepEqual(await read(U.alice), [h]);
  assert.deepEqual(await read(U.carol), [], 'CL2 member sees no CL1 images');
  await assert.rejects(as('authenticated', U.alice, () =>
    db.query(`insert into public.permit_images (project, hash, data) values ('CL1', $1, 'data:image/png;base64,BB')`, ['b'.repeat(64)])),
    /permission denied/);
  await assert.rejects(as('anon', null, () => db.query('select hash from public.permit_images')), /permission denied/);
  await db.query('delete from public.permit_images where hash = $1', [h]);
});
