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
rollback;
