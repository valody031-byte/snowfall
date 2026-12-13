-- Assign the IC (Idea Creator) role to the specified account.
-- Run in Supabase SQL Editor as project owner/admin.
alter table public.community_messages drop constraint if exists community_messages_author_role_check;
alter table public.community_messages add constraint community_messages_author_role_check
  check (author_role in ('owner','editor','member','ic'));

alter table public.community_posts drop constraint if exists community_posts_author_role_check;
alter table public.community_posts add constraint community_posts_author_role_check
  check (author_role in ('owner','editor','member','ic'));

create or replace function public.set_community_author()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  jwt_data jsonb := auth.jwt();
  role_value text;
begin
  if new.user_id <> auth.uid() then
    raise exception 'COMMUNITY_USER_MISMATCH';
  end if;
  new.author_name := coalesce(nullif(btrim(jwt_data -> 'user_metadata' ->> 'display_name'), ''), split_part(coalesce(jwt_data ->> 'email','user'), '@', 1));
  role_value := coalesce(jwt_data -> 'app_metadata' ->> 'role', 'member');
  if role_value not in ('owner','editor','member','ic') then role_value := 'member'; end if;
  new.author_role := role_value;
  return new;
end;
$$;

update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"role":"ic"}'::jsonb
where lower(email) = lower('timurtimofeev1991@gmail.com');

-- Verify that exactly the intended account has the IC role.
select email, raw_app_meta_data ->> 'role' as role
from auth.users
where lower(email) = lower('timurtimofeev1991@gmail.com');
