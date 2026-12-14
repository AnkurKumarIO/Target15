-- Android pilot: one opt-in per installation. Replacing a binding drops its old jobs.
create schema if not exists notification_private;
create table notification_private.devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  token text unique not null check(length(token) between 10 and 4096),
  refreshed_at timestamptz not null default now()
);
create index devices_recipient on notification_private.devices(user_id);
create table notification_private.jobs (
  id uuid primary key default gen_random_uuid(),
  device_id uuid not null references notification_private.devices on delete cascade,
  notification_id uuid not null references public.notifications on delete cascade,
  due timestamptz not null default now(),
  expires timestamptz not null default now()+interval '24 hours',
  attempts int not null default 0,
  result text,
  unique(device_id, notification_id)
);
create index pending_push on notification_private.jobs(due) where result is null;

create function public.bind_review_push(p_token text, p_previous text default null)
returns void language plpgsql security definer set search_path='' as $$
begin
  delete from notification_private.devices
    where (user_id=auth.uid() and token=p_previous and token<>p_token)
       or (user_id<>auth.uid() and token=p_token);
  insert into notification_private.devices(user_id,token) values(auth.uid(),p_token)
  on conflict(token) do update set refreshed_at=now()
  where devices.user_id=auth.uid();
end $$;
create function public.unbind_review_push(p_token text)
returns void language sql security definer set search_path='' as $$
  delete from notification_private.devices where token=p_token and user_id=auth.uid();
$$;
revoke all on function public.bind_review_push(text,text), public.unbind_review_push(text) from public;
grant execute on function public.bind_review_push(text,text), public.unbind_review_push(text) to authenticated;

create function notification_private.queue_review() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  insert into notification_private.jobs(device_id,notification_id)
    select id,new.id from notification_private.devices
    where user_id=new.user_id and refreshed_at>now()-interval '30 days';
  return new;
end $$;
create trigger queue_review after insert on public.notifications for each row
when (new.type in ('post_approved','post_rejected') and not new.is_read)
execute function notification_private.queue_review();

create function public.claim_review_jobs()
returns table(job_id uuid,notification_id uuid,token text,attempt int)
language sql security definer set search_path='' as $$
  with batch as (
    select j.id,d.token from notification_private.jobs j
    join notification_private.devices d on d.id=j.device_id
    join public.notifications n on n.id=j.notification_id and n.user_id=d.user_id
    where j.result is null and j.due<=now() and j.expires>now()
      and j.attempts<6 and not n.is_read
    order by j.due limit 20 for update of j skip locked
  )
  update notification_private.jobs j set attempts=j.attempts+1,due=now()+interval '5 minutes'
  from batch where batch.id=j.id
  returning j.id,j.notification_id,batch.token,j.attempts;
$$;
create function public.finish_review_job(p_id uuid,p_attempt int,p_result text)
returns void language plpgsql security definer set search_path='' as $$
begin
  if p_result='unregistered' then
    delete from notification_private.devices where id in
      (select device_id from notification_private.jobs where id=p_id and attempts=p_attempt and result is null);
  elsif p_result in ('accepted','failed','retry') then
    update notification_private.jobs set
      result=case when p_result='retry' then case when attempts>=6 then 'exhausted' end else p_result end,
      due=now()+interval '1 minute'*power(2,attempts-1)+random()*interval '30 seconds'
    where id=p_id and attempts=p_attempt and result is null;
  end if;
end $$;
revoke all on function public.claim_review_jobs(),public.finish_review_job(uuid,int,text) from public,anon,authenticated;
grant execute on function public.claim_review_jobs(),public.finish_review_job(uuid,int,text) to service_role;
