-- Photos and signature drawings live outside the permit JSON, one row per
-- image keyed by the SHA-256 of its data URL. Permits hold `ptwimg:<hash>`.
-- A device downloads each image once and keeps it, so a refresh of the
-- permit list moves only small JSON.
create table public.permit_images (
  project text not null references public.projects (code),
  hash text not null check (hash ~ '^[0-9a-f]{64}$'),
  data text not null check (data like 'data:image/%' and char_length(data) <= 8000000),
  created_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  -- Per project: the same signature drawing is often used on several projects.
  primary key (project, hash)
);

alter table public.permit_images enable row level security;
create policy permit_images_read on public.permit_images for select to authenticated
  using (public.is_member(project));

-- Reads only; writes go through the ptw-commit function (service role).
grant select on public.permit_images to authenticated;
revoke insert, update, delete on public.permit_images from anon, authenticated;
grant all on public.permit_images to service_role;

-- Apps refresh by asking for permits changed since their last look.
create index if not exists permits_updated_at_idx on public.permits (updated_at);
