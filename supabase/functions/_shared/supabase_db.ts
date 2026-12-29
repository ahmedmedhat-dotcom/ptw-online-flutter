// Db implementation for Supabase Edge Functions (service role; never sent to clients).
import { createClient } from 'npm:@supabase/supabase-js@2';
import type { Batch, Db, ImageRow, LinkRow, PermitRow } from './handlers.ts';

export function supabaseDb(): Db {
  const sb = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );
  // deno-lint-ignore no-explicit-any
  const must = <T>(r: { data: T; error: any }): T => {
    if (r.error) throw new Error(r.error.message ?? String(r.error));
    return r.data;
  };
  const cols = 'id, project, type, status, number, version, data';

  return {
    async userIdForToken(jwt) {
      const { data, error } = await sb.auth.getUser(jwt);
      return error || !data.user ? null : data.user.id;
    },
    async profile(userId) {
      return must(await sb.from('profiles').select('full_name, active').eq('user_id', userId).maybeSingle());
    },
    async hasMembership(userId, project, role) {
      const rows = must(await sb.from('memberships').select('role')
        .eq('user_id', userId).eq('project', project).eq('role', role).limit(1));
      return (rows ?? []).length > 0;
    },
    async permits(ids) {
      if (ids.length === 0) return [];
      return must(await sb.from('permits').select(cols).in('id', ids)) as PermitRow[];
    },
    async approvedEnrsFor(tapId) {
      const rows = must(await sb.from('permits').select('data')
        .eq('tap_id', tapId).eq('type', 'ENR').eq('status', 'approved')) as Array<{ data: PermitRow['data'] }>;
      return (rows ?? []).map((r) => r.data);
    },
    async nextNumber(project, type) {
      return must(await sb.rpc('next_permit_number', { p_project: project, p_type: type })) as string;
    },
    async codeSecret() {
      return must(await sb.rpc('ptw_code_secret')) as string;
    },
    async linkLookup(tokenHash) {
      const rows = must(await sb.rpc('ptw_enr_link_lookup', { p_token_hash: tokenHash })) as LinkRow[];
      return rows?.[0] ?? null;
    },
    async linkCurrent(permitId, stage) {
      const rows = must(await sb.rpc('ptw_enr_link_current', { p_permit_id: permitId, p_stage: stage }));
      return (rows as Array<{ token: string; expires_at: string }>)?.[0] ?? null;
    },
    async rateLimit(bucket, limit, windowSeconds) {
      return must(await sb.rpc('ptw_rate_limit', {
        p_bucket: bucket, p_limit: limit, p_window_seconds: windowSeconds,
      })) as boolean;
    },
    async apply(b: Batch) {
      return must(await sb.rpc('ptw_apply_changes', {
        p_permits: b.permits, p_codes: b.codes, p_links: b.links, p_used: b.used, p_audit: b.audit,
      })) as Record<string, number>;
    },
    async codes(code) {
      const rows = must(await sb.from('signature_codes')
        .select('act, signer_name, signer_role, signed_at, permits(number, type, project)')
        .eq('code', code).limit(20));
      // deno-lint-ignore no-explicit-any
      return (rows ?? []).map((r: any) => ({
        number: r.permits?.number ?? null, type: r.permits?.type ?? null, project: r.permits?.project ?? null,
        act: r.act, signer_name: r.signer_name, signer_role: r.signer_role, signed_at: r.signed_at,
      }));
    },
    async imageHashes(project, hashes) {
      const rows = must(await sb.from('permit_images').select('hash')
        .eq('project', project).in('hash', hashes)) as Array<{ hash: string }>;
      return new Set((rows ?? []).map((r) => r.hash));
    },
    async images(project, hashes) {
      const rows = must(await sb.from('permit_images').select('hash, data')
        .eq('project', project).in('hash', hashes)) as Array<{ hash: string; data: string }>;
      return Object.fromEntries((rows ?? []).map((r) => [r.hash, r.data]));
    },
    async putImages(rows: ImageRow[]) {
      must(await sb.from('permit_images').upsert(rows, { onConflict: 'project,hash', ignoreDuplicates: true }));
    },
  };
}
