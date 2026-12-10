-- DocuNest — Supabase Storage setup (lab 6, task 8b).
-- Run once in Supabase Dashboard → SQL Editor.
--
-- Users sign in with Firebase Authentication, which Supabase does not know,
-- so requests come with the public anon key. Following the lab guide, the
-- buckets are public and the policies allow anon access only to these two
-- buckets. Privacy comes from the keys: `{firebaseUid}/{documentId}/{fileId}`
-- with generated ids, and the links themselves are stored only in Firestore,
-- which is readable by the owner alone (firestore.rules).

-- Buckets with server-side limits on size and file type (FR 4.1.16, 4.1.6).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('documents', 'documents', true, 10485760,
   array['application/pdf', 'image/jpeg', 'image/png']),
  ('avatars', 'avatars', true, 5242880,
   array['image/jpeg', 'image/png'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Read (download) — used by "Download" and image previews.
create policy "docunest read"
  on storage.objects for select to anon, authenticated
  using (bucket_id in ('documents', 'avatars'));

-- Upload — keys must start with a user folder: `{uid}/...`.
create policy "docunest upload"
  on storage.objects for insert to anon, authenticated
  with check (
    bucket_id in ('documents', 'avatars')
    and array_length(storage.foldername(name), 1) >= 1
  );

-- Replace the profile photo (`avatars/{uid}/avatar`, upsert).
create policy "docunest replace avatar"
  on storage.objects for update to anon, authenticated
  using (bucket_id = 'avatars')
  with check (bucket_id = 'avatars');

-- Delete — removing a file in the form or deleting a document (FR 4.1.15).
create policy "docunest delete"
  on storage.objects for delete to anon, authenticated
  using (bucket_id = 'documents');
