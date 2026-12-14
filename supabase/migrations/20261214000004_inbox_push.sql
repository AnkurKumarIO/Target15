-- Existing devices opted in to generic submission alerts only.
alter table notification_private.devices add column inbox_alerts boolean not null default false;

create function public.bind_inbox_push(p_token text, p_previous text default null)
returns void language plpgsql security definer set search_path='' as $$
begin
  perform public.bind_review_push(p_token,p_previous);
  update notification_private.devices set inbox_alerts=true
    where user_id=auth.uid() and token=p_token;
end $$;
revoke all on function public.bind_inbox_push(text,text) from public,anon;
grant execute on function public.bind_inbox_push(text,text) to authenticated;

create or replace function notification_private.queue_review() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  insert into notification_private.jobs(device_id, notification_id)
    select id,new.id from notification_private.devices
    where user_id=new.user_id and refreshed_at>now()-interval '30 days'
      and (inbox_alerts or new.type in ('post_approved','post_rejected'));
  return new;
end $$;
drop trigger queue_review on public.notifications;
create trigger queue_inbox_push after insert on public.notifications for each row
when (not new.is_read) execute function notification_private.queue_review();

-- Retire the old sender endpoint so it cannot mislabel new inbox jobs.
drop function public.claim_review_jobs();
create function public.claim_inbox_jobs()
returns table(job_id uuid,notification_id uuid,token text,attempt int,title text,body text)
language sql security definer set search_path='' as $$
  with batch as (
    select j.id,d.token,
      case when d.inbox_alerts then n.title else 'College Buddy' end as title,
      case when d.inbox_alerts then n.body else 'Your submission has an update.' end as body
    from notification_private.jobs j
    join notification_private.devices d on d.id=j.device_id
    join public.notifications n on n.id=j.notification_id and n.user_id=d.user_id
    where j.result is null and j.due<=now() and j.expires>now()
      and j.attempts<6 and not n.is_read
    order by j.due,j.id limit 50 for update of j skip locked
  )
  update notification_private.jobs j set attempts=j.attempts+1,due=now()+interval '5 minutes'
  from batch where batch.id=j.id
  returning j.id,j.notification_id,batch.token,j.attempts,batch.title,batch.body;
$$;
revoke all on function public.claim_inbox_jobs() from public,anon,authenticated;
grant execute on function public.claim_inbox_jobs() to service_role;
