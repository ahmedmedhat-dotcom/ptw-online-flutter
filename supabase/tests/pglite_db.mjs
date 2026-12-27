// Test harness: real migrations in PGlite + a Db adapter equivalent to
// functions/_shared/supabase_db.ts, so handlers run against real SQL.
import { readFileSync, readdirSync } from 'node:fs';
import { PGlite } from '@electric-sql/pglite';

const root = new URL('../', import.meta.url);

export async function migratedDb() {
  const pg = new PGlite();
  await pg.exec(readFileSync(new URL('tests/supabase_stub.sql', root), 'utf8'));
  const dir = new URL('migrations/', root);
  for (const f of readdirSync(dir).filter((x) => x.endsWith('.sql')).sort()) {
    await pg.exec(readFileSync(new URL(f, dir), 'utf8'));
  }
  return pg;
}

/** [tokens] maps a fake JWT to a user id. Service RPCs run as service_role. */
export function pgliteDb(pg, tokens) {
  const q = async (sql, params = []) => (await pg.query(sql, params)).rows;
  const service = async (sql, params = []) => {
    await pg.exec('begin; set local role service_role;');
    try {
      const rows = await q(sql, params);
      await pg.exec('commit');
      return rows;
    } catch (e) {
      await pg.exec('rollback');
      throw e;
    }
  };
  const cols = 'id, project, type, status, number, version, data';
  return {
    async userIdForToken(jwt) { return tokens[jwt] ?? null; },
    async profile(userId) {
      return (await q('select full_name, active from public.profiles where user_id = $1', [userId]))[0] ?? null;
    },
    async hasMembership(userId, project, role) {
      return (await q('select 1 from public.memberships where user_id = $1 and project = $2 and role = $3',
        [userId, project, role])).length > 0;
    },
    async permits(ids) {
      return ids.length ? q(`select ${cols} from public.permits where id = any($1::text[])`, [ids]) : [];
    },
    async approvedEnrsFor(tapId) {
      return (await q(`select data from public.permits where tap_id = $1 and type = 'ENR' and status = 'approved'`, [tapId])).map((r) => r.data);
    },
    async nextNumber(project, type) {
      return (await service('select public.next_permit_number($1, $2) as n', [project, type]))[0].n;
    },
    async codeSecret() { return (await service('select public.ptw_code_secret() as s'))[0].s; },
    async linkLookup(hash) {
      const r = (await service('select * from public.ptw_enr_link_lookup($1)', [hash]))[0];
      return r ? { ...r, expires_at: r.expires_at?.toISOString(), used_at: r.used_at, revoked_at: r.revoked_at } : null;
    },
    async linkCurrent(id, stage) {
      const r = (await service('select * from public.ptw_enr_link_current($1, $2::smallint)', [id, stage]))[0];
      return r ? { token: r.token, expires_at: r.expires_at.toISOString() } : null;
    },
    async rateLimit(bucket, limit, w) {
      return (await service('select public.ptw_rate_limit($1, $2, $3) as ok', [bucket, limit, w]))[0].ok;
    },
    async apply(b) {
      return (await service('select public.ptw_apply_changes($1::jsonb, $2::jsonb, $3::jsonb, $4::jsonb, $5::jsonb) as v',
        [JSON.stringify(b.permits), JSON.stringify(b.codes), JSON.stringify(b.links), JSON.stringify(b.used), JSON.stringify(b.audit)]))[0].v;
    },
    async codes(code) {
      return q(`select p.number, p.type, p.project, c.act, c.signer_name, c.signer_role, c.signed_at
                from public.signature_codes c join public.permits p on p.id = c.permit_id
                where c.code = $1 limit 20`, [code]);
    },
    async imageHashes(project, hashes) {
      const rows = await service('select hash from public.permit_images where project = $1 and hash = any($2::text[])', [project, hashes]);
      return new Set(rows.map((r) => r.hash));
    },
    async images(project, hashes) {
      const rows = await service('select hash, data from public.permit_images where project = $1 and hash = any($2::text[])', [project, hashes]);
      return Object.fromEntries(rows.map((r) => [r.hash, r.data]));
    },
    async putImages(rows) {
      for (const r of rows) {
        await service(`insert into public.permit_images (project, hash, data, created_by) values ($1, $2, $3, $4)
                       on conflict (project, hash) do nothing`, [r.project, r.hash, r.data, r.created_by]);
      }
    },
  };
}
