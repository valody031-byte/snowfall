-- SNOW WORLD profile 2.0: shared cover and nickname color
alter table public.community_profiles
  add column if not exists cover_url text,
  add column if not exists name_color text not null default '#9bdcff';

-- Keep the new public appearance fields readable by signed-in members.
grant select on public.community_profiles to authenticated;
