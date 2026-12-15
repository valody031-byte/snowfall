-- SNOWATMOSFER: repair shared general-chat sending and visibility.
-- Run once in Supabase Dashboard -> SQL Editor -> New query.
-- Only authenticated accounts can read or send messages.

grant usage on schema public to authenticated;
grant select, insert on table public.community_messages to authenticated;
grant usage, select on all sequences in schema public to authenticated;
alter table public.community_messages enable row level security;

drop policy if exists "snow_chat_authenticated_read" on public.community_messages;
create policy "snow_chat_authenticated_read"
on public.community_messages for select to authenticated using (true);

-- A restrictive rule enforces that the sender is always the signed-in user,
-- even if an older permissive INSERT policy exists.
drop policy if exists "snow_chat_own_sender_restriction" on public.community_messages;
create policy "snow_chat_own_sender_restriction"
on public.community_messages as restrictive
for insert to authenticated with check (user_id = auth.uid());

-- At least one permissive INSERT policy is required; the restrictive rule above
-- still prevents users from sending as another account.
drop policy if exists "snow_chat_authenticated_insert" on public.community_messages;
create policy "snow_chat_authenticated_insert"
on public.community_messages for insert to authenticated with check (true);

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'community_messages'
  ) then
    alter publication supabase_realtime add table public.community_messages;
  end if;
end $$;

alter table public.community_messages replica identity full;
