-- SNOWFALL MAGIC: shared community-room state for riddles, picture puzzles and secret unlocks.
-- Safe to run once; does not alter or delete existing messenger data.
create table if not exists public.snow_magic_rooms (
  room_id text primary key,
  state jsonb not null default '{"secret_unlocked":false}'::jsonb,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);
alter table public.snow_magic_rooms enable row level security;
grant select, insert, update on public.snow_magic_rooms to authenticated;
drop policy if exists "Snow magic rooms readable by members" on public.snow_magic_rooms;
create policy "Snow magic rooms readable by members"
on public.snow_magic_rooms for select to authenticated using (true);
drop policy if exists "Snow magic rooms insert by members" on public.snow_magic_rooms;
create policy "Snow magic rooms insert by members"
on public.snow_magic_rooms for insert to authenticated
with check (updated_by = auth.uid());
drop policy if exists "Snow magic rooms update by members" on public.snow_magic_rooms;
create policy "Snow magic rooms update by members"
on public.snow_magic_rooms for update to authenticated
using (true) with check (updated_by = auth.uid());

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime' and schemaname='public' and tablename='snow_magic_rooms'
  ) then
    alter publication supabase_realtime add table public.snow_magic_rooms;
  end if;
end $$;
alter table public.snow_magic_rooms replica identity full;
