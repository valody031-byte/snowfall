-- SNOWATMOSFER: repair voice-message uploads in Supabase Storage
-- Run once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- This creates/updates the chat media bucket and explicitly permits browser audio MIME types.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'community-chat-media',
  'community-chat-media',
  true,
  41943040,
  array[
    'image/png','image/jpeg','image/webp',
    'video/mp4','video/webm','video/quicktime',
    'audio/webm','audio/ogg','audio/mp4','audio/mpeg','audio/aac',
    'audio/x-m4a','audio/m4a','audio/3gpp','audio/3gpp2',
    'audio/wav','audio/x-wav','audio/x-aac','audio/flac','audio/x-caf'
  ]
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Keep uploads limited to each signed-in user's own folder.
drop policy if exists "SNOW chat media upload own files" on storage.objects;
create policy "SNOW chat media upload own files"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'community-chat-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

-- Allow public playback for voice notes and other chat attachments.
drop policy if exists "SNOW chat media public read" on storage.objects;
create policy "SNOW chat media public read"
on storage.objects for select to public
using (bucket_id = 'community-chat-media');
