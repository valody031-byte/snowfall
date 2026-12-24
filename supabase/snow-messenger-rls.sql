-- SNOW MESSENGER: authenticated-only access for chat messages.
-- Review existing policies first: PostgreSQL permissive policies are combined with OR.
-- Remove any older broad/anon policies on these two tables before relying on this migration.

alter table public.community_messages enable row level security;
alter table public.community_private_messages enable row level security;

grant select, insert, delete on public.community_messages to authenticated;
grant select, insert, delete on public.community_private_messages to authenticated;

drop policy if exists snow_messenger_general_read on public.community_messages;
create policy snow_messenger_general_read
on public.community_messages
for select to authenticated
using (auth.uid() is not null);

drop policy if exists snow_messenger_general_insert on public.community_messages;
create policy snow_messenger_general_insert
on public.community_messages
for insert to authenticated
with check (auth.uid() = user_id);

drop policy if exists snow_messenger_general_delete_own on public.community_messages;
create policy snow_messenger_general_delete_own
on public.community_messages
for delete to authenticated
using (auth.uid() = user_id);

drop policy if exists snow_messenger_private_read_participant on public.community_private_messages;
create policy snow_messenger_private_read_participant
on public.community_private_messages
for select to authenticated
using (auth.uid() = sender_id or auth.uid() = receiver_id);

drop policy if exists snow_messenger_private_insert_sender on public.community_private_messages;
create policy snow_messenger_private_insert_sender
on public.community_private_messages
for insert to authenticated
with check (auth.uid() = sender_id and sender_id <> receiver_id);

drop policy if exists snow_messenger_private_delete_sender on public.community_private_messages;
create policy snow_messenger_private_delete_sender
on public.community_private_messages
for delete to authenticated
using (auth.uid() = sender_id);

-- Private read receipts are updated through the existing
-- snow_mark_private_messages_read RPC, not by broad client-side UPDATE access.
notify pgrst, 'reload schema';
