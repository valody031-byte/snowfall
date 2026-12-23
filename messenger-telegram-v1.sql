-- SNOWATMOSFER Telegram UX v1: optional read receipts + 50 MB chat media.
-- Run in Supabase SQL Editor. Existing message history is preserved.
alter table public.community_private_messages
  add column if not exists read_at timestamptz;
alter table public.community_private_messages
  add column if not exists delivered_at timestamptz;
update storage.buckets
set file_size_limit=52428800,
    allowed_mime_types=array[
      'image/jpeg','image/png','image/webp',
      'video/mp4','video/webm','video/quicktime',
      'audio/webm','audio/mp4','audio/ogg','audio/mpeg','audio/aac'
    ]
where id='community-chat-media';

create or replace function public.snow_mark_private_messages_read(p_sender_id uuid)
returns integer language plpgsql security definer
set search_path=public,pg_temp as $$
declare changed integer;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 update public.community_private_messages
 set read_at=coalesce(read_at,now())
 where sender_id=p_sender_id and receiver_id=auth.uid() and read_at is null;
 get diagnostics changed=row_count;
 return changed;
end $$;
revoke all on function public.snow_mark_private_messages_read(uuid) from public;
grant execute on function public.snow_mark_private_messages_read(uuid) to authenticated;

create or replace function public.snow_edit_private_message(p_message_id bigint,p_body text)
returns boolean language plpgsql security definer
set search_path=public,pg_temp as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if p_body is null or length(trim(p_body)) not between 1 and 1500 then raise exception 'Message text must contain 1 to 1500 characters'; end if;
 update public.community_private_messages set body=p_body
 where id=p_message_id and sender_id=auth.uid();
 return found;
end $$;
revoke all on function public.snow_edit_private_message(bigint,text) from public;
grant execute on function public.snow_edit_private_message(bigint,text) to authenticated;
