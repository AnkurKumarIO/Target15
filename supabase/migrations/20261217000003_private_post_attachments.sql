-- Ship the signed-link client before switching off public downloads.
begin;
update storage.buckets set public = false where id = 'attachments';
drop policy if exists "Anyone can read attachments" on storage.objects;
drop policy if exists "Authenticated users can upload attachments" on storage.objects;

-- Use the caller's RLS on posts. Only references under the original
-- author's folder count, so copying a URL into another user's post
-- cannot grant access. Existing URLs are kept as stable identifiers.
create or replace function public.can_read_post_attachment(object_name text)
returns boolean language sql stable security invoker set search_path = ''
as $$
  select exists (
    select from public.posts p
    where split_part(object_name, '/', 1) = 'campus_posts'
      and p.author_id::text = split_part(object_name, '/', 2)
      and exists (select from jsonb_array_elements(case when jsonb_typeof(p.attachments)='array' then p.attachments else '[]'::jsonb end) a
        where split_part(a->>'url','/storage/v1/object/public/attachments/',2) = object_name)
    union all
    select from public.group_posts p
    where left(object_name, 6) = 'group_'
      and p.author_id::text = split_part(object_name, '/', 2)
      and exists (select from jsonb_array_elements(case when jsonb_typeof(p.attachments)='array' then p.attachments else '[]'::jsonb end) a
        where split_part(a->>'url','/storage/v1/object/public/attachments/',2) = object_name)
  );
$$;
revoke all on function public.can_read_post_attachment(text) from public;
grant execute on function public.can_read_post_attachment(text) to authenticated;

create policy "Read visible post attachments" on storage.objects for select to authenticated
using (bucket_id = 'attachments' and public.can_read_post_attachment(name));
create policy "Upload own post attachments" on storage.objects for insert to authenticated
with check (bucket_id = 'attachments'
  and split_part(name,'/',2) = (select auth.uid())::text
  and name ~ '^(campus_posts|group_[a-z_]+)/[0-9a-f-]+/[0-9]+_[a-zA-Z0-9_.-]+$'
  and (metadata is null or (
    lower(name) !~ '[.]pdf$' and lower(coalesce(metadata->>'mimetype','')) not like 'application/pdf%'
    or (metadata->>'size')::bigint <= 5242880
  )));
commit;
