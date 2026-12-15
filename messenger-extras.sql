-- SNOWATMOSFER Messenger Extras
-- Run once in Supabase SQL Editor. Keeps existing messages and tables.
alter table public.community_messages add column if not exists expires_at timestamptz;

create table if not exists public.community_message_reactions (
  message_id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  emoji text not null check (char_length(emoji) between 1 and 500),
  created_at timestamptz not null default now(),
  primary key (message_id, user_id, emoji)
);
alter table public.community_message_reactions enable row level security;
drop policy if exists "Reactions readable by authenticated users" on public.community_message_reactions;
create policy "Reactions readable by authenticated users" on public.community_message_reactions
for select to authenticated using (true);
drop policy if exists "Users manage own reactions" on public.community_message_reactions;
create policy "Users manage own reactions" on public.community_message_reactions
for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

create table if not exists public.community_user_statuses (
  user_id uuid primary key references auth.users(id) on delete cascade,
  status_text text not null check (char_length(status_text) between 1 and 60),
  updated_at timestamptz not null default now()
);
alter table public.community_user_statuses enable row level security;
drop policy if exists "Statuses readable by authenticated users" on public.community_user_statuses;
create policy "Statuses readable by authenticated users" on public.community_user_statuses
for select to authenticated using (true);
drop policy if exists "Users manage own status" on public.community_user_statuses;
create policy "Users manage own status" on public.community_user_statuses
for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Allow authors to remove their own expired messages.
drop policy if exists "Users delete own community messages" on public.community_messages;
create policy "Users delete own community messages" on public.community_messages
for delete to authenticated using (user_id = auth.uid());

-- Enable realtime for the two new tables (safe to run more than once).
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'community_message_reactions'
  ) then alter publication supabase_realtime add table public.community_message_reactions; end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'community_user_statuses'
  ) then alter publication supabase_realtime add table public.community_user_statuses; end if;
end $$;

-- Spotify track status metadata; OAuth tokens are never stored in Supabase.
alter table public.community_user_statuses add column if not exists track_name text;
alter table public.community_user_statuses add column if not exists track_artist text;
alter table public.community_user_statuses add column if not exists track_image text;
alter table public.community_user_statuses add column if not exists track_url text;
alter table public.community_user_statuses add column if not exists is_playing boolean not null default false;

alter table public.community_user_statuses add column if not exists track_provider text;


-- Delete permissions for community content:
-- Every author can delete their own rows; owner/editor can moderate all rows.
drop policy if exists "Users delete own community messages" on public.community_messages;
drop policy if exists "Authors and moderators delete community messages" on public.community_messages;
create policy "Authors and moderators delete community messages"
on public.community_messages
for delete to authenticated
using (
  user_id = auth.uid()
  or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') in ('owner', 'editor')
);

drop policy if exists "Authors and moderators delete community posts" on public.community_posts;
create policy "Authors and moderators delete community posts"
on public.community_posts
for delete to authenticated
using (
  user_id = auth.uid()
  or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') in ('owner', 'editor')
);


-- ---------------------------------------------------------------------------
-- Community visibility, self-service deletion, statuses and live chat fixes.
-- Safe to run repeatedly in Supabase SQL Editor.
-- ---------------------------------------------------------------------------

-- Authenticated members can read the shared feed and general chat.
grant select, insert, delete on public.community_messages to authenticated;
grant select, insert, delete on public.community_posts to authenticated;
grant select, insert, update on public.community_user_statuses to authenticated;

drop policy if exists "SNOW members read community messages" on public.community_messages;
create policy "SNOW members read community messages"
on public.community_messages for select to authenticated using (true);

drop policy if exists "SNOW members send own community messages" on public.community_messages;
create policy "SNOW members send own community messages"
on public.community_messages for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "SNOW authors and moderators delete messages" on public.community_messages;
create policy "SNOW authors and moderators delete messages"
on public.community_messages for delete to authenticated
using (
  user_id = auth.uid()
  or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') in ('owner','editor')
);

drop policy if exists "SNOW members read community posts" on public.community_posts;
create policy "SNOW members read community posts"
on public.community_posts for select to authenticated using (true);

drop policy if exists "SNOW members create own posts" on public.community_posts;
create policy "SNOW members create own posts"
on public.community_posts for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "SNOW authors and moderators delete posts" on public.community_posts;
create policy "SNOW authors and moderators delete posts"
on public.community_posts for delete to authenticated
using (
  user_id = auth.uid()
  or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') in ('owner','editor')
);

drop policy if exists "SNOW members read all statuses" on public.community_user_statuses;
create policy "SNOW members read all statuses"
on public.community_user_statuses for select to authenticated using (true);

drop policy if exists "SNOW members insert own status" on public.community_user_statuses;
create policy "SNOW members insert own status"
on public.community_user_statuses for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "SNOW members update own status" on public.community_user_statuses;
create policy "SNOW members update own status"
on public.community_user_statuses for update to authenticated
using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Let a member remove their own uploaded post image; moderators may remove any.
drop policy if exists "SNOW authors delete community images" on storage.objects;
create policy "SNOW authors delete community images"
on storage.objects for delete to authenticated
using (
  bucket_id = 'community-images'
  and (
    (storage.foldername(name))[1] = auth.uid()::text
    or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') in ('owner','editor')
  )
);

-- The general chat and feed must both be in the Realtime publication.
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='community_messages') then
    alter publication supabase_realtime add table public.community_messages;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='community_posts') then
    alter publication supabase_realtime add table public.community_posts;
  end if;
end $$;

alter table public.community_messages replica identity full;
alter table public.community_posts replica identity full;


-- ---------------------------------------------------------------------------
-- Strict self-delete for feed posts: no other member or moderator can delete
-- someone else's publication. RLS policies are permissive by default, so
-- remove older moderator-delete policies before creating the owner-only rule.
-- ---------------------------------------------------------------------------
drop policy if exists "Authors and moderators delete community posts" on public.community_posts;
drop policy if exists "SNOW authors and moderators delete posts" on public.community_posts;
drop policy if exists "Users delete own community posts" on public.community_posts;
drop policy if exists "Users delete own posts" on public.community_posts;
drop policy if exists "SNOW authors delete own posts" on public.community_posts;
drop policy if exists "Authors delete own community posts" on public.community_posts;
create policy "Only authors delete their own community posts"
on public.community_posts for delete to authenticated
using (user_id = auth.uid());

-- Chat attachments: photos and videos are stored in a separate public bucket.
alter table public.community_messages add column if not exists attachment_url text;
alter table public.community_messages add column if not exists attachment_type text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'community-chat-media',
  'community-chat-media',
  true,
  41943040,
  array['image/png','image/jpeg','image/webp','video/mp4','video/webm','video/quicktime']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "SNOW chat media upload own files" on storage.objects;
create policy "SNOW chat media upload own files"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'community-chat-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "SNOW chat media delete own files" on storage.objects;
create policy "SNOW chat media delete own files"
on storage.objects for delete to authenticated
using (
  bucket_id = 'community-chat-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "SNOW chat media public read" on storage.objects;
create policy "SNOW chat media public read"
on storage.objects for select to public
using (bucket_id = 'community-chat-media');

-- Keep the post-image delete rule strictly tied to its uploader as well.
drop policy if exists "SNOW authors delete community images" on storage.objects;
create policy "SNOW authors delete community images"
on storage.objects for delete to authenticated
using (
  bucket_id = 'community-images'
  and (storage.foldername(name))[1] = auth.uid()::text
);

-- The extra message fields must be included in realtime payloads.
alter table public.community_messages replica identity full;

-- Ensure no legacy permissive DELETE policy can let anyone delete another
-- author's feed entry. Replace every DELETE policy on community_posts.
do $$
declare p record;
begin
  for p in
    select pol.polname
    from pg_policy pol
    where pol.polrelid = 'public.community_posts'::regclass
      and pol.polcmd in ('d','*')
  loop
    execute format('drop policy if exists %I on public.community_posts', p.polname);
  end loop;
end $$;

create policy "Only authors delete their own community posts"
on public.community_posts for delete to authenticated
using (user_id = auth.uid());


-- Voice notes use the existing community-chat-media bucket and owner-folder policies.
-- Run this section in Supabase SQL Editor to permit browser-recorded audio uploads.
update storage.buckets
set allowed_mime_types = array[
  'image/png','image/jpeg','image/webp',
  'video/mp4','video/webm','video/quicktime',
  'audio/webm','audio/mp4','audio/ogg','audio/mpeg','audio/aac',
  'audio/x-m4a','audio/m4a','audio/3gpp','audio/3gpp2',
  'audio/wav','audio/x-wav','audio/x-aac','audio/flac','audio/x-caf'
],
file_size_limit = 41943040
where id = 'community-chat-media';
