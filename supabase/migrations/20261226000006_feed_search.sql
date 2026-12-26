begin;

-- Literal substring matching keeps punctuation in course codes, filenames,
-- and URLs. Search attachment names and structured links, never file contents.
create function public.feed_contains(p_query text, fields text, files jsonb, links jsonb)
returns boolean language sql stable security invoker set search_path = pg_catalog as $$
  select not exists (
    select from regexp_split_to_table(lower(p_query), '[[:space:]]+') as term
    where term <> '' and strpos(lower(fields), term) = 0
      and not exists (select from jsonb_array_elements(files) f
        where strpos(lower(f->>'name'),term)>0)
      and not exists (select from jsonb_array_elements(links) l
        where strpos(lower(concat_ws(' ',l->>'label',l->>'url')),term)>0)
  )
$$;

-- Keep original row types so PostgREST can apply the same audience, RSVP,
-- club, date and cursor filters as the normal feed. All reads retain RLS.
create function public.search_campus_posts(p_query text)
returns setof public.posts language sql stable security invoker
 as $$
  select p.* from public.posts p
  left join public.clubs c on c.id=p.club_id
  where p.status='approved' and public.feed_contains(p_query,
    concat_ws(' ',p.title,p.body,p.author_name,p.author_role,p.author_context,
      p.venue,c.name,p.kind::text),p.attachments,p.links)
$$;

create function public.search_group_posts(p_query text,p_channel text,p_scope uuid,p_year integer)
returns setof public.group_posts language sql stable security invoker
 as $$
  select p.* from public.group_posts p
  where p.group_type::text=p_channel and p.is_approved
    and case p_channel
      when 'class' then p.class_id=p_scope
      when 'club' then p.club_id=p_scope
      when 'department' then p.department_id=p_scope
      when 'tnp' then p.department_id=p_scope
      when 'sports' then p.department_id=p_scope
      when 'intramural' then true
      when 'mentor' then p.author_id=p_scope
      when 'mentor_year' then p.mentor_year=p_year
      else false end
    and public.feed_contains(p_query,
      concat_ws(' ',p.title,p.body,p.author_name,p.author_role,p.author_context),
      p.attachments,p.links)
$$;

revoke all on function public.feed_contains(text,text,jsonb,jsonb),
  public.search_campus_posts(text),public.search_group_posts(text,text,uuid,integer)
  from public,anon;
grant execute on function public.feed_contains(text,text,jsonb,jsonb),
  public.search_campus_posts(text),public.search_group_posts(text,text,uuid,integer)
  to authenticated;
commit;
