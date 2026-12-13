-- SNOWATMOSFER: запрет одинаковых ников (без учёта регистра и пробелов).
-- Выполни весь файл в Supabase → SQL Editor → New query → Run.

create or replace function public.prevent_duplicate_snowatmosfer_nickname()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_nick text;
begin
  new_nick := lower(btrim(coalesce(new.raw_user_meta_data ->> 'display_name', '')));

  if new_nick = '' then
    raise exception 'SNOWATMOSFER_NICK_REQUIRED';
  end if;

  -- Сериализуем проверки одинакового ника, чтобы две регистрации
  -- одновременно не смогли занять одно имя.
  perform pg_advisory_xact_lock(hashtextextended(new_nick, 0));

  if exists (
    select 1
    from auth.users u
    where u.id <> new.id
      and lower(btrim(coalesce(u.raw_user_meta_data ->> 'display_name', ''))) = new_nick
  ) then
    raise exception 'SNOWATMOSFER_NICK_TAKEN';
  end if;

  return new;
end;
$$;

drop trigger if exists snowatmosfer_unique_nickname on auth.users;

create trigger snowatmosfer_unique_nickname
before insert or update of raw_user_meta_data on auth.users
for each row
execute function public.prevent_duplicate_snowatmosfer_nickname();

-- Проверка уже существующих повторов:
select lower(btrim(raw_user_meta_data ->> 'display_name')) as nickname,
       count(*) as accounts
from auth.users
where nullif(btrim(raw_user_meta_data ->> 'display_name'), '') is not null
group by 1
having count(*) > 1;
