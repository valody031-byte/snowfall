-- SNOWATMOSFER: rename the matching community profile and clear the general chat.
-- Run once in Supabase SQL Editor. This changes database records, not just the UI.

begin;

with target as (
  select user_id
  from public.community_profiles
  where lower(btrim(display_name)) = lower('негр')
)
update public.community_profiles p
set display_name = 'Тимур'
where p.user_id in (select user_id from target);

update auth.users u
set raw_user_meta_data = jsonb_set(
  coalesce(u.raw_user_meta_data, '{}'::jsonb),
  '{display_name}',
  to_jsonb('Тимур'::text),
  true
)
where u.id in (
  select user_id
  from public.community_profiles
  where display_name = 'Тимур'
);

delete from public.community_messages;

commit;
