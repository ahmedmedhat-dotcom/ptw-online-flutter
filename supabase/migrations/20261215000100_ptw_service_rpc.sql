-- Service-only RPCs used by the Edge Functions (service_role). Not callable by
-- anon/authenticated users.

create function public.ptw_code_secret()
returns text
language sql
stable
security definer
set search_path = private
as $$ select value from private.settings where key = 'code_secret' $$;

-- Applies a validated batch atomically: permits (optimistic version check),
-- #CODEs, ENR links and audit rows. Raises 'ptw_conflict' on a stale version.
create function public.ptw_apply_changes(
  p_permits jsonb,   -- [{id, project, type, status, number, tap_id, data, expected_version|null, user_id}]
  p_codes jsonb,     -- [{code, permit_id, act, signer_name, signer_role, signed_at_ms, user_id}]
  p_links jsonb,     -- [{token_hash, token, permit_id, stage, expires_at_ms, created_by, revoke_stage}]
  p_used jsonb,      -- [{token_hash}]
  p_audit jsonb      -- [{user_id, actor_name, actor_role, action, permit_id, old_status, new_status, detail}]
)
returns jsonb
language plpgsql
security definer
set search_path = public, private
as $$
declare
  r jsonb;
  n integer;
  out_versions jsonb := '{}'::jsonb;
  v integer;
begin
  for r in select * from jsonb_array_elements(coalesce(p_permits, '[]'::jsonb)) loop
    if r->>'expected_version' is null then
      insert into public.permits (id, project, type, status, number, tap_id, data, created_by)
      values (r->>'id', r->>'project', r->>'type', r->>'status', r->>'number',
              r->>'tap_id', r->'data', nullif(r->>'user_id', '')::uuid)
      returning version into v;
    else
      update public.permits
         set status = r->>'status',
             number = r->>'number',
             data = r->'data',
             version = version + 1,
             updated_at = now()
       where id = r->>'id' and version = (r->>'expected_version')::integer
      returning version into v;
      get diagnostics n = row_count;
      if n = 0 then
        raise exception 'ptw_conflict:%', r->>'id' using errcode = 'P0001';
      end if;
    end if;
    out_versions := out_versions || jsonb_build_object(r->>'id', v);
  end loop;

  for r in select * from jsonb_array_elements(coalesce(p_used, '[]'::jsonb)) loop
    update private.enr_links set used_at = now()
     where token_hash = r->>'token_hash' and used_at is null and revoked_at is null;
    get diagnostics n = row_count;
    if n = 0 then
      raise exception 'ptw_link_used' using errcode = 'P0001';
    end if;
  end loop;

  for r in select * from jsonb_array_elements(coalesce(p_links, '[]'::jsonb)) loop
    if (r->>'revoke_stage') is not null then
      update private.enr_links set revoked_at = now()
       where permit_id = r->>'permit_id' and stage = (r->>'revoke_stage')::smallint
         and used_at is null and revoked_at is null;
    end if;
    insert into private.enr_links (token_hash, token, permit_id, stage, expires_at, created_by)
    values (r->>'token_hash', r->>'token', r->>'permit_id', (r->>'stage')::smallint,
            to_timestamp((r->>'expires_at_ms')::double precision / 1000),
            nullif(r->>'created_by', '')::uuid);
  end loop;

  insert into public.signature_codes (code, permit_id, act, signer_name, signer_role, signed_at, user_id)
  select x->>'code', x->>'permit_id', x->>'act', x->>'signer_name', x->>'signer_role',
         to_timestamp((x->>'signed_at_ms')::double precision / 1000), nullif(x->>'user_id', '')::uuid
    from jsonb_array_elements(coalesce(p_codes, '[]'::jsonb)) x;

  insert into public.audit_log (user_id, actor_name, actor_role, action, permit_id, old_status, new_status, detail)
  select nullif(x->>'user_id', '')::uuid, x->>'actor_name', x->>'actor_role', x->>'action',
         x->>'permit_id', x->>'old_status', x->>'new_status', x->'detail'
    from jsonb_array_elements(coalesce(p_audit, '[]'::jsonb)) x;

  return out_versions;
end;
$$;

-- Looks up a link by token hash (for the public ENR portal).
create function public.ptw_enr_link_lookup(p_token_hash text)
returns table (permit_id text, stage smallint, expires_at timestamptz, used_at timestamptz, revoked_at timestamptz)
language sql
stable
security definer
set search_path = private
as $$
  select permit_id, stage, expires_at, used_at, revoked_at
    from private.enr_links where token_hash = p_token_hash
$$;

-- Current usable token for a permit/stage (returned only to its PM).
create function public.ptw_enr_link_current(p_permit_id text, p_stage smallint)
returns table (token text, expires_at timestamptz)
language sql
stable
security definer
set search_path = private
as $$
  select token, expires_at from private.enr_links
   where permit_id = p_permit_id and stage = p_stage
     and used_at is null and revoked_at is null and expires_at > now()
   order by created_at desc limit 1
$$;

create function public.ptw_rate_limit(p_bucket text, p_limit integer, p_window_seconds integer)
returns boolean
language sql
security definer
set search_path = private
as $$ select private.hit_rate_limit(p_bucket, p_limit, p_window_seconds) $$;

revoke execute on function public.ptw_code_secret() from public, anon, authenticated;
revoke execute on function public.ptw_apply_changes(jsonb, jsonb, jsonb, jsonb, jsonb) from public, anon, authenticated;
revoke execute on function public.ptw_enr_link_lookup(text) from public, anon, authenticated;
revoke execute on function public.ptw_enr_link_current(text, smallint) from public, anon, authenticated;
revoke execute on function public.ptw_rate_limit(text, integer, integer) from public, anon, authenticated;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function public.ptw_code_secret() to service_role;
    grant execute on function public.ptw_apply_changes(jsonb, jsonb, jsonb, jsonb, jsonb) to service_role;
    grant execute on function public.ptw_enr_link_lookup(text) to service_role;
    grant execute on function public.ptw_enr_link_current(text, smallint) to service_role;
    grant execute on function public.ptw_rate_limit(text, integer, integer) to service_role;
    grant execute on function public.next_permit_number(text, text) to service_role;
  end if;
end $$;
