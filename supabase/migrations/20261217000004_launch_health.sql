begin;
create index if not exists posts_upcoming_approved on public.posts(starts_at,id)
  where status='approved' and kind='event';
create index if not exists posts_approved_cursor on public.posts(created_at desc,id desc)
  where status='approved';

-- Only service jobs can enumerate expired keys. Use Storage API for deletion.
create or replace function public.expired_campus_pdfs()
returns table(object_key text) language sql stable security definer set search_path='' as $$
  select name from storage.objects
  where bucket_id='attachments' and created_at < now()-interval '60 days'
    and (lower(name) like '%.pdf' or lower(metadata->>'mimetype') like 'application/pdf%')
    and name ~ '^(campus_posts|group_[a-z_]+)/[0-9a-f-]+/[0-9]+_[a-zA-Z0-9_.-]+$'
  order by created_at,name limit 250
$$;
revoke all on function public.expired_campus_pdfs() from public,anon,authenticated;
grant execute on function public.expired_campus_pdfs() to service_role;

-- No messages, user IDs, files or traces in the diagnostic counters.
create table public.app_error_counts (
  hour_utc timestamptz not null, category text not null, total bigint not null,
  primary key(hour_utc,category)
);
alter table public.app_error_counts enable row level security;
revoke all on public.app_error_counts from public,anon,authenticated;
create function public.report_app_error(category_name text) returns void
language plpgsql security definer set search_path='' as $$
begin
  if auth.uid() is null or category_name is null or category_name not in ('framework','runtime') then return; end if;
  insert into public.app_error_counts values(date_trunc('hour',now()),category_name,1)
  on conflict(hour_utc,category) do update set total=public.app_error_counts.total+1;
end $$;
revoke all on function public.report_app_error(text) from public,anon;
grant execute on function public.report_app_error(text) to authenticated;

create function public.launch_health() returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
  if auth.uid() is null or public.is_admin(auth.uid()) is not true then
    raise exception 'Admin required' using errcode='42501';
  end if;
  return jsonb_build_object(
   'profiles',(select count(*) from public.profiles),
   'db_bytes',pg_database_size(current_database()),
   'files_bytes',(select coalesce(sum((metadata->>'size')::bigint),0) from storage.objects),
   'expired_batch',(select count(*) from public.expired_campus_pdfs()),
   'errors',(select coalesce(sum(total),0) from public.app_error_counts where hour_utc>=date_trunc('hour',now())-interval '23 hours'),
   'queued',(select count(*) from notification_private.jobs j join public.notifications n on j.notification_id=n.id where j.result is null and j.expires>now() and not n.is_read),
   'failed',(select count(*) from notification_private.jobs where result in ('failed','exhausted'))
  );
end $$;
revoke all on function public.launch_health() from public,anon;
grant execute on function public.launch_health() to authenticated;
commit;
