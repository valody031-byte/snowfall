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
