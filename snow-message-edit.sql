-- Securely edit only the body of the signed-in user's own community message.
-- Run in Supabase SQL Editor.
create or replace function public.snow_edit_community_message(
  p_message_id text,
  p_body text
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  if p_body is null or length(trim(p_body)) = 0 or length(p_body) > 1500 then
    raise exception 'Message text must contain 1 to 1500 characters';
  end if;

  update public.community_messages
  set body = p_body
  where id::text = p_message_id
    and user_id = auth.uid();

  return found;
end;
$$;

revoke all on function public.snow_edit_community_message(text, text) from public;
grant execute on function public.snow_edit_community_message(text, text) to authenticated;
