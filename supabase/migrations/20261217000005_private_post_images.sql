begin;
create or replace function public.can_read_post_attachment(object_name text)
returns boolean language sql stable security invoker set search_path = ''
as $$
  select exists (
    select from public.posts p
    where split_part(object_name, '/', 1) = 'campus_posts'
      and p.author_id::text = split_part(object_name, '/', 2)
      and (exists (select from jsonb_array_elements(case when jsonb_typeof(p.attachments)='array' then p.attachments else '[]'::jsonb end) a
        where split_part(a->>'url','/storage/v1/object/public/attachments/',2) = object_name)
        or split_part(p.poster_url,'/storage/v1/object/public/attachments/',2)=object_name)
    union all
    select from public.group_posts p
    where left(object_name, 6) = 'group_'
      and p.author_id::text = split_part(object_name, '/', 2)
      and (exists (select from jsonb_array_elements(case when jsonb_typeof(p.attachments)='array' then p.attachments else '[]'::jsonb end) a
        where split_part(a->>'url','/storage/v1/object/public/attachments/',2) = object_name)
        or exists(select from unnest(p.image_urls) u where split_part(u,'/storage/v1/object/public/attachments/',2)=object_name))
  );
$$;
revoke all on function public.can_read_post_attachment(text) from public;
grant execute on function public.can_read_post_attachment(text) to authenticated;

commit;
