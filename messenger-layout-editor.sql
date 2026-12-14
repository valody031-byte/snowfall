-- Таблица для общего дизайна мессенджера SNOWATMOSFER.
-- Выполни весь файл в Supabase: SQL Editor -> New query -> Run.

create table if not exists public.messenger_layout_config (
  id text primary key check (id = 'main'),
  config jsonb not null default '{"elements":{}}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.messenger_layout_config enable row level security;

drop policy if exists "Authenticated users can read messenger layout" on public.messenger_layout_config;
create policy "Authenticated users can read messenger layout"
on public.messenger_layout_config
for select to authenticated
using (true);

drop policy if exists "Owner and IC can insert messenger layout" on public.messenger_layout_config;
create policy "Owner and IC can insert messenger layout"
on public.messenger_layout_config
for insert to authenticated
with check (
  (auth.jwt() -> 'app_metadata' ->> 'role') in ('owner', 'ic')
);

drop policy if exists "Owner and IC can update messenger layout" on public.messenger_layout_config;
create policy "Owner and IC can update messenger layout"
on public.messenger_layout_config
for update to authenticated
using (
  (auth.jwt() -> 'app_metadata' ->> 'role') in ('owner', 'ic')
)
with check (
  (auth.jwt() -> 'app_metadata' ->> 'role') in ('owner', 'ic')
);

insert into public.messenger_layout_config (id, config)
values ('main', '{"elements":{}}'::jsonb)
on conflict (id) do nothing;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'messenger_layout_config'
  ) then
    alter publication supabase_realtime add table public.messenger_layout_config;
  end if;
end $$;
