-- Fixes PDF/document upload failures introduced by private attachment policies:
-- 1. Allows the uploader to read their own uploaded object during INSERT RETURNING
--    before the post row referencing it has been inserted.
-- 2. Avoids rejecting PDFs when storage-api inserts initial metadata without a
--    populated 'size' key, while still rejecting any PDF > 5 MB (5242880 bytes).
-- 3. Adds an UPDATE policy for uploader-owned paths so metadata updates succeed.
-- 4. Ensures 'attachments' bucket accepts 'application/pdf' and 'application/x-pdf'.

begin;

update storage.buckets
set
  file_size_limit = 15728640,
  allowed_mime_types = array[
    'image/jpeg',
    'image/png',
    'image/webp',
    'image/gif',
    'image/heic',
    'application/pdf',
    'application/x-pdf',
    'text/plain',
    'text/csv',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.ms-powerpoint',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'application/zip',
    'video/mp4',
    'video/quicktime',
    'video/webm',
    'video/3gpp',
    'video/x-m4v',
    'video/x-msvideo'
  ]
where id = 'attachments';

drop policy if exists "Read visible post attachments" on storage.objects;
create policy "Read visible post attachments"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'attachments'
    and (
      public.can_read_post_attachment(name)
      or (
        split_part(name, '/', 2) = (select auth.uid())::text
        and name ~ '^(campus_posts|group_[a-z_]+)/[0-9a-f-]+/[0-9]+_[a-zA-Z0-9_.-]+$'
      )
    )
  );

drop policy if exists "Upload own post attachments" on storage.objects;
create policy "Upload own post attachments"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'attachments'
    and split_part(name, '/', 2) = (select auth.uid())::text
    and name ~ '^(campus_posts|group_[a-z_]+)/[0-9a-f-]+/[0-9]+_[a-zA-Z0-9_.-]+$'
    and (
      metadata is null
      or nullif(metadata->>'size', '') is null
      or (
        lower(name) !~ '[.]pdf$'
        and lower(coalesce(metadata->>'mimetype', '')) not like 'application/pdf%'
        and lower(coalesce(metadata->>'mimetype', '')) not like 'application/x-pdf%'
      )
      or (metadata->>'size')::bigint <= 5242880
    )
  );

drop policy if exists "Update own post attachments" on storage.objects;
create policy "Update own post attachments"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'attachments'
    and split_part(name, '/', 2) = (select auth.uid())::text
    and name ~ '^(campus_posts|group_[a-z_]+)/[0-9a-f-]+/[0-9]+_[a-zA-Z0-9_.-]+$'
  )
  with check (
    bucket_id = 'attachments'
    and split_part(name, '/', 2) = (select auth.uid())::text
    and name ~ '^(campus_posts|group_[a-z_]+)/[0-9a-f-]+/[0-9]+_[a-zA-Z0-9_.-]+$'
    and (
      metadata is null
      or nullif(metadata->>'size', '') is null
      or (
        lower(name) !~ '[.]pdf$'
        and lower(coalesce(metadata->>'mimetype', '')) not like 'application/pdf%'
        and lower(coalesce(metadata->>'mimetype', '')) not like 'application/x-pdf%'
      )
      or (metadata->>'size')::bigint <= 5242880
    )
  );

commit;
