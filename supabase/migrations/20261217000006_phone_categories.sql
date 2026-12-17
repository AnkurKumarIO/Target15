begin;
create table public.phone_preferences(
  user_id uuid primary key default auth.uid() references public.profiles(id) on delete cascade,
  muted text[] not null default '{}' check (cardinality(muted)<=7 and
    muted <@ array['academic','placement','sports','clubs','mentor','campus','lost']::text[])
);
alter table public.phone_preferences enable row level security;
revoke all on public.phone_preferences from public, anon, authenticated;
grant select,insert,update on public.phone_preferences to authenticated;
create policy "Own phone preferences" on public.phone_preferences for all to authenticated
using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));

create or replace function notification_private.queue_review() returns trigger
language plpgsql security definer set search_path='' as $$
declare category text;
begin
  category := case
    when new.type::text in ('admin_announcement','post_approved','post_rejected') then null
    when new.target_route in ('/academics','/dept-notices') then 'academic'
    when new.target_route='/tnp' then 'placement'
    when new.target_route in ('/sports','/sports-feed') then 'sports'
    when new.target_route='/clubs' or new.target_route like '/clubs/%' then 'clubs'
    when new.target_route in ('/mentorship','/mentor/dashboard') then 'mentor'
    when new.target_route='/lost-found' then 'lost'
    else 'campus' end;
  if category is not null and exists(select from public.phone_preferences p
    where p.user_id=new.user_id and category=any(p.muted)) then return new; end if;
  insert into notification_private.jobs(device_id, notification_id)
    select id,new.id from notification_private.devices
    where user_id=new.user_id and refreshed_at>now()-interval '30 days'
      and (inbox_alerts or new.type in ('post_approved','post_rejected'));
  return new;
end $$;
commit;
