-- SNOWATMOSFER notification center.
-- Creates the table if it does not exist. Safe to run repeatedly.
create table if not exists public.snow_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  actor_id uuid references auth.users(id) on delete set null,
  kind text not null default 'system',
  title text not null default 'Новое уведомление',
  body text not null default '',
  created_at timestamptz not null default now(),
  read_at timestamptz
);

-- Keep older installations compatible if the table was created earlier.
alter table public.snow_notifications
  add column if not exists actor_id uuid references auth.users(id) on delete set null,
  add column if not exists kind text not null default 'system',
  add column if not exists title text not null default 'Новое уведомление',
  add column if not exists body text not null default '',
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists read_at timestamptz,
  add column if not exists post_id text;

create index if not exists snow_notifications_user_created_idx
  on public.snow_notifications (user_id, created_at desc);

alter table public.snow_notifications enable row level security;

drop policy if exists "SNOW users read own notifications" on public.snow_notifications;
create policy "SNOW users read own notifications"
on public.snow_notifications
for select to authenticated
using (user_id = auth.uid());

drop policy if exists "SNOW users mark own notifications read" on public.snow_notifications;
create policy "SNOW users mark own notifications read"
on public.snow_notifications
for update to authenticated
using (user_id = auth.uid())
with check (user_id = auth.uid());

-- The current feed engagement is handled by the signed-in client.
-- Allow it to create a notification only as the authenticated actor,
-- only for another user, and only for supported engagement event types.
drop policy if exists "SNOW users create engagement notifications" on public.snow_notifications;
create policy "SNOW users create engagement notifications"
on public.snow_notifications
for insert to authenticated
with check (
  actor_id = auth.uid()
  and user_id <> auth.uid()
  and kind in ('like', 'comment', 'comment_like')
);

grant select on public.snow_notifications to authenticated;
grant insert on public.snow_notifications to authenticated;
grant update (read_at) on public.snow_notifications to authenticated;
