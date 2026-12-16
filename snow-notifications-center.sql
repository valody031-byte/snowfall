-- SNOWATMOSFER notification center.
-- Run once in Supabase SQL Editor. Safe to re-run.
alter table public.snow_notifications
  add column if not exists read_at timestamptz;

create index if not exists snow_notifications_user_created_idx
  on public.snow_notifications (user_id, created_at desc);

alter table public.snow_notifications enable row level security;

drop policy if exists "SNOW users create notifications as actor" on public.snow_notifications;
create policy "SNOW users create notifications as actor"
on public.snow_notifications
for insert to authenticated
with check (actor_id = auth.uid());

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

grant select on public.snow_notifications to authenticated;
grant update (read_at) on public.snow_notifications to authenticated;
