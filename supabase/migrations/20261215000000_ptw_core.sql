-- PTW Online · core schema (Supabase / Postgres)
--
-- Security model
--  * Users sign in with Supabase Auth. An admin assigns each user a company,
--    and roles per project (memberships). Roles are never chosen client-side.
--  * Project members can READ the project's permits (clash checks need all of
--    them). Nobody writes tables directly: every write goes through the Edge
--    Functions (service role), which enforce workflow + role rules, assign
--    numbers, stamp #CODEs with a server secret, and write the audit log.
--  * External ENR link tokens live in schema `private`, not exposed by the API.

create schema if not exists private;

-- ---------------------------------------------------------------- reference
create table public.companies (
  code text primary key check (code in ('ALSTOM', 'RME', 'CP')),
  name text not null
);
insert into public.companies (code, name) values
  ('ALSTOM', 'ALSTOM'),
  ('RME', 'RME (partner)'),
  ('CP', 'CP (partner)');

create table public.projects (
  code text primary key check (code in ('CL1', 'CL2', 'CL3', 'B10')),
  name text not null,
  partner text not null
);
insert into public.projects (code, name, partner) values
  ('CL1', 'CATLDP-LOT 1', 'RME'),
  ('CL2', 'CATLDP-LOT 2', 'CP'),
  ('CL3', 'CATLDP-LOT 3', 'RME'),
  ('B10', 'B10', 'RME & CP');

-- ---------------------------------------------------------------- people
create table public.profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null check (char_length(btrim(full_name)) between 2 and 80),
  company_code text not null references public.companies (code),
  is_admin boolean not null default false,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.memberships (
  user_id uuid not null references public.profiles (user_id) on delete cascade,
  project text not null references public.projects (code),
  role text not null check (role in ('REQ', 'PIC', 'EHS', 'HOST', 'PMA', 'PMP')),
  primary key (user_id, project, role)
);

-- ---------------------------------------------------------------- permits
create table public.permits (
  id text primary key check (id ~ '^[a-z0-9]{6,40}$'),
  project text not null references public.projects (code),
  type text not null check (type in ('TAP', 'GWP', 'SWAP', 'ENR')),
  number text unique,
  status text not null check (char_length(status) between 2 and 20),
  tap_id text references public.permits (id),
  data jsonb not null check (jsonb_typeof(data) = 'object'),
  version integer not null default 1,
  created_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (pg_column_size(data) < 6000000)
);
create index permits_project_status_idx on public.permits (project, status);
create index permits_tap_idx on public.permits (tap_id) where tap_id is not null;

-- Unique, increasing per project/type numbering (CL1-TAP-0001), safe under concurrency.
create table public.permit_counters (
  project text not null references public.projects (code),
  type text not null,
  last_value integer not null default 0,
  primary key (project, type)
);

create function public.next_permit_number(p_project text, p_type text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  n integer;
begin
  insert into public.permit_counters as c (project, type, last_value)
  values (p_project, p_type, 1)
  on conflict (project, type)
  do update set last_value = c.last_value + 1
  returning c.last_value into n;
  return p_project || '-' || p_type || '-' || lpad(n::text, 4, '0');
end;
$$;

-- Every printed #CODE, for public "Verify #CODE" lookups.
create table public.signature_codes (
  id bigserial primary key,
  code text not null check (code ~ '^[0-9A-F]{8}$'),
  permit_id text not null references public.permits (id) on delete cascade,
  act text not null,
  signer_name text not null,
  signer_role text not null,
  signed_at timestamptz not null,
  user_id uuid references auth.users (id)
);
create index signature_codes_code_idx on public.signature_codes (code);

-- Append-only audit trail: who did what, when.
create table public.audit_log (
  id bigserial primary key,
  at timestamptz not null default now(),
  user_id uuid references auth.users (id),
  actor_name text not null,
  actor_role text not null,
  action text not null,
  permit_id text references public.permits (id) on delete set null,
  old_status text,
  new_status text,
  detail jsonb
);
create index audit_log_permit_idx on public.audit_log (permit_id, at desc);

-- ---------------------------------------------------------------- private
create table private.enr_links (
  token_hash text primary key,          -- sha256 hex of the token
  token text not null,                  -- returned only to the permit's PM
  permit_id text not null references public.permits (id) on delete cascade,
  stage smallint not null check (stage in (1, 2)),
  expires_at timestamptz not null,
  used_at timestamptz,
  revoked_at timestamptz,
  created_by uuid references auth.users (id),
  created_at timestamptz not null default now()
);
create index enr_links_permit_idx on private.enr_links (permit_id, stage);

-- HMAC key for #CODEs: 64 random hex chars (two v4 UUIDs, 244 random bits),
-- generated in the database so it never passes through a client.
create table private.settings (
  key text primary key,
  value text not null
);
insert into private.settings (key, value)
values ('code_secret', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''));

-- Simple fixed-window rate limit for the public ENR endpoint.
create table private.rate_limits (
  bucket text not null,
  window_start timestamptz not null,
  hits integer not null default 0,
  primary key (bucket, window_start)
);

create function private.hit_rate_limit(p_bucket text, p_limit integer, p_window_seconds integer)
returns boolean
language plpgsql
security definer
set search_path = private
as $$
declare
  w timestamptz := to_timestamp(floor(extract(epoch from now()) / p_window_seconds) * p_window_seconds);
  n integer;
begin
  insert into private.rate_limits as r (bucket, window_start, hits)
  values (p_bucket, w, 1)
  on conflict (bucket, window_start) do update set hits = r.hits + 1
  returning r.hits into n;
  delete from private.rate_limits where window_start < now() - interval '1 day';
  return n <= p_limit;
end;
$$;

-- ---------------------------------------------------------------- helpers
create function public.is_member(p_project text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.memberships m
    join public.profiles p on p.user_id = m.user_id
    where m.user_id = auth.uid() and m.project = p_project and p.active
  );
$$;

-- True when the caller and [p_user] are members of a common project.
create function public.shares_project(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.memberships mine
    join public.memberships theirs on theirs.project = mine.project
    where mine.user_id = auth.uid() and theirs.user_id = p_user
  );
$$;

create function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((select is_admin and active from public.profiles where user_id = auth.uid()), false);
$$;

-- ---------------------------------------------------------------- RLS
alter table public.companies enable row level security;
alter table public.projects enable row level security;
alter table public.profiles enable row level security;
alter table public.memberships enable row level security;
alter table public.permits enable row level security;
alter table public.permit_counters enable row level security;
alter table public.signature_codes enable row level security;
alter table public.audit_log enable row level security;

create policy companies_read on public.companies for select to authenticated using (true);
create policy projects_read on public.projects for select to authenticated using (true);

-- Own profile, profiles of people sharing a project, or everything for admins.
create policy profiles_read on public.profiles for select to authenticated using (
  user_id = auth.uid()
  or public.is_admin()
  or public.shares_project(user_id)
);

create policy memberships_read on public.memberships for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

create policy permits_read on public.permits for select to authenticated
  using (public.is_member(project));

create policy signature_codes_read on public.signature_codes for select to authenticated
  using (exists (select 1 from public.permits p where p.id = permit_id and public.is_member(p.project)));

create policy audit_read on public.audit_log for select to authenticated using (
  public.is_admin()
  or exists (select 1 from public.permits p where p.id = permit_id and public.is_member(p.project))
);

-- No insert/update/delete policies: writes only via service role (Edge Functions).
-- Admins manage profiles and memberships.
create policy profiles_admin_write on public.profiles for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
create policy memberships_admin_write on public.memberships for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- Explicit Data API grants (the project does not grant new tables
-- automatically). Reads are still filtered by the RLS policies above.
grant usage on schema public to anon, authenticated, service_role;
grant select on public.companies, public.projects, public.profiles, public.memberships,
  public.permits, public.signature_codes, public.audit_log to authenticated;
grant insert, update, delete on public.profiles, public.memberships to authenticated; -- admins only, via RLS
grant all on all tables in schema public to service_role;
grant all on all sequences in schema public to service_role;
grant usage on schema private to service_role;
grant all on all tables in schema private to service_role;

-- Lock down private schema and privileged functions.
revoke all on schema private from public, anon, authenticated;
revoke all on all tables in schema private from public, anon, authenticated;
revoke execute on function public.next_permit_number(text, text) from public, anon, authenticated;
revoke execute on function private.hit_rate_limit(text, integer, integer) from public, anon, authenticated;
revoke all on public.permit_counters from anon, authenticated;
revoke insert, update, delete on public.permits, public.signature_codes, public.audit_log from anon, authenticated;
