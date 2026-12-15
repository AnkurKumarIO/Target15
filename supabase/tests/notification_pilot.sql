-- Disposable empty PostgreSQL database only. Run from psql with ON_ERROR_STOP.
begin;
create role anon;
create role authenticated;
create role service_role;
create schema auth;
create function auth.uid() returns uuid language sql as $$
  select current_setting('test.uid')::uuid
$$;
create publication supabase_realtime;
create table profiles(id uuid primary key, is_onboarded boolean default true, class_id uuid,department_id uuid,year int);
create table posts(id uuid primary key,author_id uuid, title text,status text,rejection_reason text,
  kind text,venue text,starts_at timestamptz,ends_at timestamptz,version int);
create table rsvps(post_id uuid,user_id uuid);
create table lost_found_posts(id uuid primary key,matched_post_id uuid);
create table lost_found_notifications(id uuid default gen_random_uuid(),user_id uuid,post_id uuid,read_at timestamptz,created_at timestamptz default now());
create table group_posts(id uuid primary key default gen_random_uuid(),author_id uuid,group_type text,title text,
  is_approved boolean,club_id uuid,class_id uuid,department_id uuid);
create table club_follows(club_id uuid,user_id uuid);
\ir ../migrations/20261018000001_campus_notifications.sql
insert into profiles(id) values('00000000-0000-0000-0000-000000000001');
insert into lost_found_notifications(user_id,read_at) select id,now() from profiles;
\ir ../migrations/20261214000001_notification_inbox.sql
\ir ../migrations/20261214000002_review_push.sql
do $$
declare
  a uuid := '00000000-0000-0000-0000-000000000001';
  b uuid := gen_random_uuid();
  c uuid := gen_random_uuid();
  item uuid := gen_random_uuid();
  cohort uuid := gen_random_uuid();
  job record;
begin
  perform set_config('test.uid',a::text,true);
  assert exists(select from pg_publication_tables where tablename='notifications');
  assert (select count(*) from notifications where is_read and type='match')=1;
  assert not exists(select from notification_private.jobs);
  insert into profiles(id,class_id,department_id,year) values(b,cohort,cohort,1),(c,null,null,2);
  insert into lost_found_posts values(item,gen_random_uuid());
  insert into lost_found_notifications(user_id,post_id) values(a,item),(a,item);
  assert (select count(*) from notifications where not is_read and type='match')=1;
  perform bind_review_push('testing-device-1');
  perform bind_review_push('testing-device-1');
  perform bind_review_push('testing-device-2');
  insert into posts(id,author_id,title,kind,status,version) values(item,a,'Test','event','pending',1);
  update posts set status='approved';
  assert (select count(*) from notifications where type='post_approved')=1;
  assert (select count(*) from notification_private.jobs)=2;
  perform unbind_review_push('testing-device-2');
  select * into strict job from claim_review_jobs();
  assert not exists(select from claim_review_jobs());
  perform finish_review_job(job.job_id,job.attempt,'retry');
  update notification_private.jobs set due=now();
  select * into strict job from claim_review_jobs();
  assert job.attempt=2;
  perform finish_review_job(job.job_id,job.attempt,'accepted');
  assert not exists(select from claim_review_jobs());
  insert into rsvps values(item,b),(item,a);
  update posts set venue='Hall',starts_at=now(),version=2;
  assert (select count(*) from notifications where type='event_updated')=1;
  assert exists(select from notifications where type='event_updated' and user_id=b);
  insert into club_follows values(cohort,b);
  insert into group_posts(author_id,group_type,is_approved,class_id,department_id,club_id)
    select a,t,false,cohort,cohort,cohort from unnest(array['club','class','tnp','sports','intramural','department']) t;
  assert not exists(select from notifications where type='general');
  update group_posts set is_approved=true;
  update group_posts set is_approved=true;
  assert (select count(*) from notifications where user_id=b and type='general')=6;
  assert not exists(select from notifications where user_id=c);
  assert (select count(*) from notification_private.jobs)=1;
  insert into posts(id,author_id,title,kind,status,version) values(gen_random_uuid(),a,'Test2','event','pending',1);
  update posts set status='rejected' where status='pending';
  assert (select count(*) from notifications where type='post_rejected')=1;
  perform set_config('test.uid',c::text,true);
  perform bind_review_push('testing-device-1');
  assert not exists(select from claim_review_jobs());
end $$;
create function public.is_admin(uid uuid) returns boolean language sql as $$
  select uid='00000000-0000-0000-0000-000000000001'::uuid
$$;
\ir ../migrations/20261214000003_admin_announcements.sql
\ir ../migrations/20261214000004_inbox_push.sql
do $$
declare
  admin_id uuid := '00000000-0000-0000-0000-000000000001';
  recipient uuid := auth.uid();
  job record;
  kind text;
  sent int;
begin
  begin
    perform send_admin_announcement('Test','Denied');
    raise exception 'Non-admin was allowed to send';
  exception when insufficient_privilege then null;
  end;
  assert not has_function_privilege('authenticated','public.claim_inbox_jobs()','execute');
  perform bind_inbox_push('full-inbox-device');
  insert into profiles(id,is_onboarded) values(gen_random_uuid(),false);
  perform set_config('test.uid',admin_id::text,true);
  begin
    perform send_admin_announcement('Test',E' \t');
    raise exception 'Blank message accepted';
  exception when invalid_parameter_value then null;
  end;
  sent := send_admin_announcement('Campus update','Library open');
  assert sent=2;
  assert not exists(select from notifications where user_id=admin_id and type='admin_announcement');
  select * into strict job from claim_inbox_jobs();
  assert job.token='full-inbox-device' and job.title='Admin · Campus update' and job.body='Library open';
  perform finish_review_job(job.job_id,job.attempt,'accepted');
  foreach kind in array array['match','general','event_updated','post_rejected','post_approved'] loop
    insert into notifications(user_id,title,body,type) values(recipient,kind,'Details',kind);
    assert (select count(*) from claim_inbox_jobs() j where
      (j.token='full-inbox-device' and j.title=kind and j.body='Details')
      or (j.token='testing-device-1' and j.title='College Buddy')) =
      (case when kind in ('post_rejected','post_approved') then 2 else 1 end);
  end loop;
  insert into notifications(user_id,title,body,type) values(recipient,'Already seen','Details','general');
  update notifications set is_read=true where title='Already seen';
  assert not exists(select from claim_inbox_jobs());
  perform set_config('test.uid',recipient::text,true);
  perform unbind_review_push('full-inbox-device');
  insert into notifications(user_id,title,body,type) values(recipient,'Opted out','Details','general');
  assert not exists(select from claim_inbox_jobs());
end $$;

-- Exercise the actual upgrade with a legacy single-recipient post.
create type app_role as enum ('council_member');
create function public.is_council_member(uid uuid) returns boolean language sql as $$
  select uid='00000000-0000-0000-0000-000000000001'::uuid
$$;
create function public.has_role(uid uuid, role app_role) returns boolean language sql as $$
  select public.is_council_member(uid)
$$;
create table department_council_members(user_id uuid, post text);
alter table posts add column author_role text, add column created_at timestamptz;
\ir ../migrations/20261215000001_campus_post_audiences.sql
\ir ../migrations/20261215000004_council_post_audience_targets.sql
set local test.uid='00000000-0000-0000-0000-000000000001';
insert into profiles(id) values ('00000000-0000-0000-0000-000000000002');
insert into department_council_members values ('00000000-0000-0000-0000-000000000002','dr');
insert into posts(id,author_id,author_role,status,audience,audience_target_id)
values(gen_random_uuid(),auth.uid(),'Council Member','approved','specific_dr','00000000-0000-0000-0000-000000000002');
set local test.uid='00000000-0000-0000-0000-000000000002';
\ir ../migrations/20261215000005_multiple_council_dr_audiences.sql
\ir ../migrations/20261215000006_council_message_notifications.sql
do $$
declare
  sender uuid := '00000000-0000-0000-0000-000000000001';
  dr uuid := auth.uid();
  adr uuid := gen_random_uuid();
  other_dr uuid := gen_random_uuid();
  message uuid := gen_random_uuid();
  job record;
begin
  assert (select audience_target_ids=array[dr] from posts where audience='specific_dr');
  assert not exists(select from notifications where event_key like 'council_message:%');
  perform bind_inbox_push('test-council-device');
  insert into profiles(id) values (adr),(other_dr);
  insert into department_council_members values (adr,'adr'),(other_dr,'dr'),(dr,'adr'),(sender,'dr');
  perform set_config('test.uid',sender::text,true);
  insert into posts(id,author_id,author_role,status,audience,audience_target_ids,title)
    values(message,sender,'Council Member','pending','specific_dr',array[dr,adr],'Meeting');
  assert not exists(select from notifications where post_id=message);
  update posts set status='approved' where id=message;
  assert (select count(*) from notifications where post_id=message)=2;
  assert (select count(*) from notifications where post_id=message and user_id in (dr,adr)
          and target_route='/post/'||message and not is_read)=2;
  select * into strict job from claim_inbox_jobs();
  assert job.token='test-council-device' and job.title='Student Council';
  update posts set audience_target_ids=array[adr,dr] where id=message;
  assert not exists(select from claim_inbox_jobs());
  update posts set audience_target_ids=array[adr] where id=message;
  assert not exists(select from notification_private.jobs where id=job.job_id);
  assert (select count(*) from notifications where post_id=message)=1;
  update posts set audience='everyone', audience_target_ids='{}' where id=message;
  assert not exists(select from notifications where post_id=message);
  insert into posts(id,author_id,author_role,status,audience)
    values(gen_random_uuid(),sender,'Council Member','approved','department_council');
  assert (select count(*) from notifications where event_key like 'council_message:%')=3;
  assert not exists(select from notifications where user_id=sender and event_key like 'council_message:%');
end $$;
rollback;
