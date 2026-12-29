// Runs the real Edge Function handlers on real SQL (PGlite) for the app's
// contract test (test/server_contract_test.dart): one JSON request per stdin
// line, one JSON answer per stdout line. One sample account with every role.
import { createInterface } from 'node:readline';
import { migratedDb, pgliteDb } from './pglite_db.mjs';
import { handleCommit, handleEnrLink } from '../functions/_shared/handlers.ts';

const ROLES = ['REQ', 'PIC', 'EHS', 'HOST', 'PMA', 'PMP'];
const pg = await migratedDb();
const id = '00000000-0000-4000-8000-000000000001';
await pg.query('insert into auth.users (id) values ($1)', [id]);
await pg.query('insert into public.profiles (user_id, full_name, company_code) values ($1, $2, $3)', [id, 'Sample User', 'RME']);
for (const r of ROLES) await pg.query('insert into public.memberships values ($1, $2, $3)', [id, 'CL1', r]);
const db = pgliteDb(pg, { sample: id });
console.log('ready');

for await (const line of createInterface({ input: process.stdin })) {
  const { fn, method, body, query } = JSON.parse(line);
  if (fn === 'permits') { // what the app reads through RLS
    console.log(JSON.stringify({ status: 200, body: { rows: (await pg.query('select data as permit, version from public.permits')).rows } }));
    continue;
  }
  const url = new URL(`https://x.supabase.co/functions/v1/${fn}`);
  for (const [k, v] of Object.entries(query ?? {})) url.searchParams.set(k, String(v));
  const req = {
    method, url: url.toString(), body: body ?? null,
    header: (n) => ({ authorization: fn === 'enr-link' ? null : 'Bearer sample', 'x-forwarded-for': '10.0.0.1' })[n.toLowerCase()] ?? null,
  };
  console.log(JSON.stringify(await (fn === 'enr-link' ? handleEnrLink : handleCommit)(db, req)));
}
