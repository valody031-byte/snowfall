-- Fast aggregate statistics for the first page of SNOW REELS.
-- SECURITY INVOKER keeps the caller's existing RLS rules in force.
create or replace function public.snow_reel_feed_stats(p_post_ids bigint[])
returns table (
  post_id bigint,
  likes_count bigint,
  comments_count bigint,
  liked_by_me boolean
)
language sql
stable
security invoker
set search_path = public
as $$
  select
    p.id as post_id,
    (select count(*)::bigint
       from public.snow_reel_likes l
      where l.post_id = p.id) as likes_count,
    (select count(*)::bigint
       from public.snow_reel_comments c
      where c.post_id = p.id) as comments_count,
    exists (
      select 1
        from public.snow_reel_likes mine
       where mine.post_id = p.id
         and mine.user_id = auth.uid()
    ) as liked_by_me
  from public.community_posts p
  where p.id = any(coalesce(p_post_ids, '{}'::bigint[]));
$$;

grant execute on function public.snow_reel_feed_stats(bigint[]) to authenticated;

-- Supporting indexes make the aggregate lookups inexpensive.
create index if not exists snow_reel_likes_post_id_idx
  on public.snow_reel_likes(post_id);
create index if not exists snow_reel_comments_post_id_idx
  on public.snow_reel_comments(post_id);
create index if not exists community_posts_created_at_idx
  on public.community_posts(created_at desc);

notify pgrst, 'reload schema';
