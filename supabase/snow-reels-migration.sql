-- SNOW REELS: run once in Supabase SQL Editor.
-- community_posts.id is BIGINT; auth user IDs are UUIDs.
alter table public.community_posts
  add column if not exists storage_path text,
  add column if not exists media_type text not null default 'image',
  add column if not exists tag text,
  add column if not exists music_title text;

create table if not exists public.snow_reel_follows (
  follower_id uuid not null references auth.users(id) on delete cascade,
  following_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, following_id),
  constraint snow_reel_no_self_follow check (follower_id <> following_id)
);
create index if not exists snow_reel_follows_following_idx on public.snow_reel_follows(following_id);

create table if not exists public.snow_reel_likes (
  post_id bigint not null references public.community_posts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create index if not exists snow_reel_likes_user_idx on public.snow_reel_likes(user_id);

create table if not exists public.snow_reel_comments (
  id uuid primary key default gen_random_uuid(),
  post_id bigint not null references public.community_posts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 500),
  created_at timestamptz not null default now()
);
-- Repair an older installation where post_id was previously created as UUID.
-- UUID post references cannot be converted to BIGINT; recreate this column.
do $$
begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'snow_reel_comments'
      and column_name = 'post_id'
      and data_type = 'uuid'
  ) then
    alter table public.snow_reel_comments
      drop constraint if exists snow_reel_comments_post_id_fkey;
    alter table public.snow_reel_comments drop column post_id;
    alter table public.snow_reel_comments
      add column post_id bigint not null
      references public.community_posts(id) on delete cascade;
  end if;
end $$;

create index if not exists snow_reel_comments_post_created_idx on public.snow_reel_comments(post_id, created_at);

alter table public.community_posts enable row level security;
alter table public.snow_reel_follows enable row level security;
alter table public.snow_reel_likes enable row level security;
alter table public.snow_reel_comments enable row level security;

drop policy if exists "snow_reel_posts_read" on public.community_posts;
drop policy if exists "snow_reel_posts_insert_own" on public.community_posts;
drop policy if exists "snow_reel_posts_delete_own" on public.community_posts;
create policy "snow_reel_posts_read" on public.community_posts for select to anon, authenticated using (true);
create policy "snow_reel_posts_insert_own" on public.community_posts for insert to authenticated with check (auth.uid() = user_id);
create policy "snow_reel_posts_delete_own" on public.community_posts for delete to authenticated using (auth.uid() = user_id);

drop policy if exists "snow_reel_follows_read" on public.snow_reel_follows;
drop policy if exists "snow_reel_follows_insert_own" on public.snow_reel_follows;
drop policy if exists "snow_reel_follows_delete_own" on public.snow_reel_follows;
create policy "snow_reel_follows_read" on public.snow_reel_follows for select to anon, authenticated using (true);
create policy "snow_reel_follows_insert_own" on public.snow_reel_follows for insert to authenticated with check (auth.uid() = follower_id and follower_id <> following_id);
create policy "snow_reel_follows_delete_own" on public.snow_reel_follows for delete to authenticated using (auth.uid() = follower_id);

drop policy if exists "snow_reel_likes_read" on public.snow_reel_likes;
drop policy if exists "snow_reel_likes_insert_own" on public.snow_reel_likes;
drop policy if exists "snow_reel_likes_delete_own" on public.snow_reel_likes;
create policy "snow_reel_likes_read" on public.snow_reel_likes for select to anon, authenticated using (true);
create policy "snow_reel_likes_insert_own" on public.snow_reel_likes for insert to authenticated with check (auth.uid() = user_id);
create policy "snow_reel_likes_delete_own" on public.snow_reel_likes for delete to authenticated using (auth.uid() = user_id);

drop policy if exists "snow_reel_comments_read" on public.snow_reel_comments;
drop policy if exists "snow_reel_comments_insert_own" on public.snow_reel_comments;
drop policy if exists "snow_reel_comments_delete_own" on public.snow_reel_comments;
create policy "snow_reel_comments_read" on public.snow_reel_comments for select to anon, authenticated using (true);
create policy "snow_reel_comments_insert_own" on public.snow_reel_comments for insert to authenticated with check (auth.uid() = user_id);
create policy "snow_reel_comments_delete_own" on public.snow_reel_comments for delete to authenticated using (auth.uid() = user_id);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('snow-reels', 'snow-reels', true, 52428800, array['image/jpeg','image/png','image/webp','video/mp4','video/webm','video/quicktime'])
on conflict (id) do update set public = true, file_size_limit = 52428800, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "snow_reels_public_read" on storage.objects;
drop policy if exists "snow_reels_user_upload" on storage.objects;
drop policy if exists "snow_reels_user_delete" on storage.objects;
create policy "snow_reels_public_read" on storage.objects for select to anon, authenticated using (bucket_id = 'snow-reels');
create policy "snow_reels_user_upload" on storage.objects for insert to authenticated with check (bucket_id = 'snow-reels' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "snow_reels_user_delete" on storage.objects for delete to authenticated using (bucket_id = 'snow-reels' and (storage.foldername(name))[1] = auth.uid()::text);

-- Allow realtime subscriptions on posts, follows, likes and comments.
do $$
begin
  alter publication supabase_realtime add table public.community_posts;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.snow_reel_follows;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.snow_reel_likes;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.snow_reel_comments;
exception when duplicate_object then null;
end $$;


-- Repair SNOW REELS likes table even if it was first created with CREATE TABLE AS.
alter table public.snow_reel_likes
  alter column post_id set not null,
  alter column user_id set not null;

create unique index if not exists snow_reel_likes_post_user_uidx
  on public.snow_reel_likes(post_id, user_id);

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'snow_reel_likes_post_id_fkey'
      and conrelid = 'public.snow_reel_likes'::regclass
  ) then
    alter table public.snow_reel_likes
      add constraint snow_reel_likes_post_id_fkey
      foreign key (post_id) references public.community_posts(id) on delete cascade;
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'snow_reel_likes_user_id_fkey'
      and conrelid = 'public.snow_reel_likes'::regclass
  ) then
    alter table public.snow_reel_likes
      add constraint snow_reel_likes_user_id_fkey
      foreign key (user_id) references auth.users(id) on delete cascade;
  end if;
end $$;

alter table public.snow_reel_likes enable row level security;
alter table public.snow_reel_comments enable row level security;
alter table public.snow_reel_follows enable row level security;

grant select, insert, delete on public.snow_reel_likes to authenticated;
grant select on public.snow_reel_likes to anon;
grant select, insert, delete on public.snow_reel_comments to authenticated;
grant select on public.snow_reel_comments to anon;
grant select, insert, delete on public.snow_reel_follows to authenticated;
grant select on public.snow_reel_follows to anon;

drop policy if exists snow_reel_likes_read on public.snow_reel_likes;
create policy snow_reel_likes_read on public.snow_reel_likes
  for select to anon, authenticated using (true);
drop policy if exists snow_reel_likes_insert on public.snow_reel_likes;
create policy snow_reel_likes_insert on public.snow_reel_likes
  for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists snow_reel_likes_delete on public.snow_reel_likes;
create policy snow_reel_likes_delete on public.snow_reel_likes
  for delete to authenticated using (auth.uid() = user_id);

drop policy if exists snow_reel_comments_read on public.snow_reel_comments;
create policy snow_reel_comments_read on public.snow_reel_comments
  for select to anon, authenticated using (true);
drop policy if exists snow_reel_comments_insert on public.snow_reel_comments;
create policy snow_reel_comments_insert on public.snow_reel_comments
  for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists snow_reel_follows_read on public.snow_reel_follows;
create policy snow_reel_follows_read on public.snow_reel_follows
  for select to anon, authenticated using (true);
drop policy if exists snow_reel_follows_insert on public.snow_reel_follows;
create policy snow_reel_follows_insert on public.snow_reel_follows
  for insert to authenticated with check (auth.uid() = follower_id and follower_id <> following_id);
drop policy if exists snow_reel_follows_delete on public.snow_reel_follows;
create policy snow_reel_follows_delete on public.snow_reel_follows
  for delete to authenticated using (auth.uid() = follower_id);

notify pgrst, 'reload schema';
