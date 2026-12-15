-- Minimal stand-in for what a Supabase project provides, so migrations can be
-- tested in PGlite without Docker: roles, auth.users, auth.uid(), default grants.
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create schema auth;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant usage on schema auth to anon, authenticated, service_role;
grant usage on schema public to anon, authenticated, service_role;
-- No default table grants: matches a project created with "Grant API access
-- to new tables automatically" unchecked. The migration grants explicitly.
