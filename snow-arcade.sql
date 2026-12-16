-- SNOWATMOSFER: общий игровой профиль, достижения и лидерборд
-- Выполни весь файл в Supabase → SQL Editor → New query → Run.

create table if not exists public.community_game_stats (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Игрок',
  snowflakes integer not null default 0 check (snowflakes >= 0),
  wins integer not null default 0 check (wins >= 0),
  games_played integer not null default 0 check (games_played >= 0),
  messages_sent integer not null default 0 check (messages_sent >= 0),
  streak integer not null default 0 check (streak >= 0),
  last_active date,
  achievements text[] not null default '{}',
  updated_at timestamptz not null default now()
);

alter table public.community_game_stats enable row level security;

drop policy if exists "Authenticated users can view game leaderboard" on public.community_game_stats;
create policy "Authenticated users can view game leaderboard"
on public.community_game_stats for select to authenticated using (true);

drop policy if exists "Users can create their own game stats" on public.community_game_stats;
create policy "Users can create their own game stats"
on public.community_game_stats for insert to authenticated
with check (auth.uid() = user_id);

drop policy if exists "Users can update their own game stats" on public.community_game_stats;
create policy "Users can update their own game stats"
on public.community_game_stats for update to authenticated
using (auth.uid() = user_id) with check (auth.uid() = user_id);

create or replace function public.snowatmosfer_count_chat_activity()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.community_game_stats
    (user_id, display_name, messages_sent, snowflakes, achievements, updated_at)
  values
    (new.user_id, coalesce(nullif(new.author_name, ''), 'Игрок'), 1, 1, array['Первый в чате'], now())
  on conflict (user_id) do update
    set messages_sent = public.community_game_stats.messages_sent + 1,
        snowflakes = public.community_game_stats.snowflakes + 1,
        achievements = case when public.community_game_stats.messages_sent = 0
          then array(select distinct unnest(public.community_game_stats.achievements || array['Первый в чате']))
          else public.community_game_stats.achievements end,
        display_name = coalesce(nullif(new.author_name, ''), public.community_game_stats.display_name),
        updated_at = now();
  return new;
end;
$$;

drop trigger if exists snowatmosfer_chat_activity_reward on public.community_messages;
create trigger snowatmosfer_chat_activity_reward
after insert on public.community_messages
for each row
when (new.user_id is not null)
execute function public.snowatmosfer_count_chat_activity();

grant select, insert, update on public.community_game_stats to authenticated;
