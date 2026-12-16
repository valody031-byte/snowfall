-- SNOWATMOSFER: pinned messages for the public community chat.
-- Safe to run repeatedly in Supabase SQL Editor.
alter table public.community_messages
  add column if not exists is_pinned boolean not null default false;

grant select on public.community_messages to authenticated;
grant update (is_pinned) on public.community_messages to authenticated;

drop policy if exists "SNOW moderators pin community messages" on public.community_messages;
create policy "SNOW moderators pin community messages"
on public.community_messages
for update to authenticated
using (
  coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') in ('owner', 'editor')
)
with check (
  coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') in ('owner', 'editor')
);

-- Ensure the pinned flag is included in realtime change payloads.
alter table public.community_messages replica identity full;
