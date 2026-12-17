-- SNOW WORLD: доступ к визуальному редактору для OWNER и IC
create table if not exists public.snow_site_settings (
  id integer primary key default 1 check (id = 1),
  settings jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);
alter table public.snow_site_settings enable row level security;

drop policy if exists "snow_site_settings_public_read" on public.snow_site_settings;
create policy "snow_site_settings_public_read" on public.snow_site_settings
for select to anon, authenticated using (true);

drop policy if exists "snow_site_settings_owner_insert" on public.snow_site_settings;
drop policy if exists "snow_site_settings_owner_update" on public.snow_site_settings;
drop policy if exists "snow_site_settings_editor_insert" on public.snow_site_settings;
drop policy if exists "snow_site_settings_editor_update" on public.snow_site_settings;

create policy "snow_site_settings_editor_insert" on public.snow_site_settings
for insert to authenticated
with check (
  (auth.jwt() -> 'app_metadata' ->> 'role') in ('owner', 'ic')
  and updated_by = auth.uid()
);
create policy "snow_site_settings_editor_update" on public.snow_site_settings
for update to authenticated
using ((auth.jwt() -> 'app_metadata' ->> 'role') in ('owner', 'ic'))
with check (
  (auth.jwt() -> 'app_metadata' ->> 'role') in ('owner', 'ic')
  and updated_by = auth.uid()
);

grant select on public.snow_site_settings to anon, authenticated;
grant insert, update on public.snow_site_settings to authenticated;
