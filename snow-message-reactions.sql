-- SNOW WORLD: reactions for general community chat messages.
-- Run in Supabase Dashboard -> SQL Editor -> New query.
-- One reaction per user per message; users may change or remove their own reaction.
create table if not exists public.community_message_reactions (
  id uuid primary key default gen_random_uuid(),
  message_id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  emoji text not null check (emoji in ('🔥', '😂', '❤️', '❄️')),
  created_at timestamptz not null default now(),
  constraint community_message_reactions_one_per_user unique (message_id, user_id)
);

create index if not exists community_message_reactions_message_idx
  on public.community_message_reactions (message_id);

alter table public.community_message_reactions enable row level security;

drop policy if exists community_message_reactions_read on public.community_message_reactions;
create policy community_message_reactions_read
  on public.community_message_reactions
  for select to authenticated
  using (true);

drop policy if exists community_message_reactions_insert_own on public.community_message_reactions;
create policy community_message_reactions_insert_own
  on public.community_message_reactions
  for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists community_message_reactions_update_own on public.community_message_reactions;
create policy community_message_reactions_update_own
  on public.community_message_reactions
  for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists community_message_reactions_delete_own on public.community_message_reactions;
create policy community_message_reactions_delete_own
  on public.community_message_reactions
  for delete to authenticated
  using (auth.uid() = user_id);

grant select, insert, update, delete on public.community_message_reactions to authenticated;
