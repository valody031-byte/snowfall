-- SNOW STORIES: short-lived media stories for the community feed
create table if not exists public.snow_stories (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  author_name text not null default 'Участник',
  media_url text not null,
  storage_path text,
  caption text not null default '',
  media_type text not null default 'image'
    check (media_type in ('image', 'video')),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '24 hours')
);

create index if not exists snow_stories_expires_idx
  on public.snow_stories (expires_at);

create index if not exists snow_stories_user_created_idx
  on public.snow_stories (user_id, created_at desc);

alter table public.snow_stories enable row level security;

drop policy if exists snow_stories_read_active on public.snow_stories;
create policy snow_stories_read_active
  on public.snow_stories
  for select
  to authenticated
  using (expires_at > now());

drop policy if exists snow_stories_insert_own on public.snow_stories;
create policy snow_stories_insert_own
  on public.snow_stories
  for insert
  to authenticated
  with check (auth.uid() = user_id and expires_at > now());

drop policy if exists snow_stories_delete_own on public.snow_stories;
create policy snow_stories_delete_own
  on public.snow_stories
  for delete
  to authenticated
  using (auth.uid() = user_id);

grant select on public.snow_stories to authenticated;
grant insert on public.snow_stories to authenticated;
grant delete on public.snow_stories to authenticated;
