-- Snowfall: разрешить реальное удаление публикаций.
-- Выполнить один раз в Supabase → SQL Editor → New query → Run.

alter table public.community_posts enable row level security;

drop policy if exists "snow_delete_own_or_moderate_posts" on public.community_posts;
create policy "snow_delete_own_or_moderate_posts"
on public.community_posts
for delete
to authenticated
using (
  auth.uid() = user_id
  or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') in ('owner', 'editor')
);

-- Удаление файла публикации из Storage (если он хранится в community-images).
drop policy if exists "snow_delete_own_or_moderate_post_images" on storage.objects;
create policy "snow_delete_own_or_moderate_post_images"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'community-images'
  and (
    (storage.foldername(name))[1] = auth.uid()::text
    or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') in ('owner', 'editor')
  )
);
