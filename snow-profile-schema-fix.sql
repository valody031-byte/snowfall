-- SNOW WORLD profile schema repair. Safe to run more than once.
alter table public.community_profiles
  add column if not exists bio text not null default '',
  add column if not exists profile_status text not null default '',
  add column if not exists avatar_frame text not null default 'ice',
  add column if not exists cover_url text,
  add column if not exists cover_theme text not null default 'ice',
  add column if not exists name_color text not null default '#9bdcff';

alter table public.community_profiles
  drop constraint if exists community_profiles_avatar_frame_check;
alter table public.community_profiles
  add constraint community_profiles_avatar_frame_check
  check (avatar_frame in ('ice','blue','violet','gold','none'));

alter table public.community_profiles
  drop constraint if exists community_profiles_cover_theme_check;
alter table public.community_profiles
  add constraint community_profiles_cover_theme_check
  check (cover_theme in ('ice','aurora','sunset','forest'));

grant select, update on public.community_profiles to authenticated;
