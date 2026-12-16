alter table public.community_profiles add column if not exists cover_theme text not null default 'ice';
alter table public.community_profiles drop constraint if exists community_profiles_cover_theme_check;
alter table public.community_profiles add constraint community_profiles_cover_theme_check check (cover_theme in ('ice','aurora','sunset','forest'));
