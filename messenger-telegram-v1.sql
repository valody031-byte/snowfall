-- SNOWATMOSFER Telegram UX v1: optional read receipts + 50 MB chat media.
-- Run in Supabase SQL Editor. Existing message history is preserved.
alter table public.community_private_messages
  add column if not exists read_at timestamptz;
alter table public.community_private_messages
  add column if not exists delivered_at timestamptz default now();
alter table public.community_private_messages
  add column if not exists attachment_url text;
alter table public.community_private_messages
  add column if not exists attachment_type text;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('community-chat-media','community-chat-media',true,52428800,array[
      'image/jpeg','image/png','image/webp',
      'video/mp4','video/webm','video/quicktime',
      'audio/webm','audio/mp4','audio/ogg','audio/mpeg','audio/aac'
    ])
on conflict(id) do update set public=true,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;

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

create or replace function public.snow_delete_private_message(p_message_id bigint)
returns boolean language plpgsql security definer
set search_path=public,pg_temp as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 delete from public.community_private_messages
 where id=p_message_id and sender_id=auth.uid();
 return found;
end $$;
revoke all on function public.snow_delete_private_message(bigint) from public;
grant execute on function public.snow_delete_private_message(bigint) to authenticated;

-- Server-enforced friend-request cooldown; browser-side throttling is only a UX aid.
create table if not exists public.community_friend_request_rate_limits(
 user_id uuid primary key references auth.users(id) on delete cascade,
 last_requested_at timestamptz not null
);
alter table public.community_friend_request_rate_limits enable row level security;

create or replace function public.snow_send_friend_request(p_public_id text)
returns text language plpgsql security definer
set search_path=public,pg_temp as $$
declare target_id uuid; prior record; last_request timestamptz;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 perform pg_advisory_xact_lock(hashtext(auth.uid()::text));
 if p_public_id is null or length(trim(p_public_id)) not between 3 and 32 then raise exception 'Invalid public ID'; end if;
 select user_id into target_id from public.community_profiles
 where lower(public_id)=lower(trim(p_public_id)) limit 1;
 if target_id is null then raise exception 'USER_NOT_FOUND'; end if;
 if target_id=auth.uid() then raise exception 'CANNOT_ADD_SELF'; end if;
 select last_requested_at into last_request from public.community_friend_request_rate_limits
 where user_id=auth.uid() for update;
 if last_request is not null and last_request>now()-interval '30 seconds' then raise exception 'FRIEND_REQUEST_COOLDOWN'; end if;
 insert into public.community_friend_request_rate_limits(user_id,last_requested_at)
 values(auth.uid(),now())
 on conflict(user_id) do update set last_requested_at=excluded.last_requested_at;
 select * into prior from public.community_friend_requests
 where (requester_id=auth.uid() and addressee_id=target_id)
    or (requester_id=target_id and addressee_id=auth.uid())
 limit 1;
 if prior.status='accepted' then raise exception 'ALREADY_FRIENDS'; end if;
 if prior.status='pending' then raise exception 'REQUEST_ALREADY_PENDING'; end if;
 if prior.id is not null then
   if prior.requester_id<>auth.uid() then raise exception 'REQUEST_WAS_REJECTED_BY_RECIPIENT'; end if;
   update public.community_friend_requests set status='pending',created_at=now() where id=prior.id;
 else
   insert into public.community_friend_requests(requester_id,addressee_id)
   values(auth.uid(),target_id);
 end if;
 return target_id::text;
end $$;
revoke all on function public.snow_send_friend_request(text) from public;
grant execute on function public.snow_send_friend_request(text) to authenticated;
