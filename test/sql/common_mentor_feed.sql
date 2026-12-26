-- Run with psql on an empty disposable database.
\set ON_ERROR_STOP on
do $$begin
  if not exists(select from pg_roles where rolname='authenticated') then create role authenticated; end if;
  if not exists(select from pg_roles where rolname='anon') then create role anon; end if;
end$$;
create schema auth;
create table auth.users(id uuid primary key);
create function uid_for(n int) returns uuid language sql immutable as $$select md5(n::text)::uuid$$;
create function auth.uid() returns uuid language sql stable as $$select uid_for(current_setting('test.uid')::int)$$;
grant usage on schema auth to authenticated;
\ir ../../supabase/migrations/20261011000001_core_schema.sql
alter type app_role add value 'student_mentor';
create type group_type as enum('club','class','department','tnp','sports','intramural','mentor');
alter table club_members add can_post boolean default false;
create table department_council_members(user_id uuid,department_id uuid,class_id uuid,
  post text,can_post boolean,can_post_dept_notices boolean);
create function is_class_cr(uuid,uuid) returns boolean language sql as $$select false$$;
create function can_post_to_dept(uuid,uuid) returns boolean language sql as $$select false$$;
create function is_admin(uuid) returns boolean language sql as $$select $1=uid_for(9)$$;
create function is_student_mentor(uuid) returns boolean language sql security definer as
$$select exists(select from user_roles where user_id=$1 and role='student_mentor')$$;
create table posts(id uuid,author_id uuid,club_id uuid);
create table lost_found_posts(id uuid);
create table group_posts(id uuid primary key default gen_random_uuid(),author_id uuid,
  group_type group_type not null,class_id uuid,club_id uuid,department_id uuid,
  title text,body text,is_approved boolean not null default true,created_at timestamptz default now());
alter table group_posts enable row level security;
-- Even a broad permissive policy must not bypass the common feed restrictions.
create policy baseline on group_posts for all to authenticated using(true);
grant select,update,delete,insert on group_posts to authenticated;
create schema notification_private;
create table notifications(id uuid primary key default gen_random_uuid(),post_id uuid,user_id uuid,title text,body text,type text,target_route text,
  event_key text,unique(user_id,event_key));
\ir ../../supabase/migrations/20261214000009_post_authors.sql
create table notification_private.devices(id uuid,user_id uuid,refreshed_at timestamptz,inbox_alerts boolean);
create table notification_private.jobs(device_id uuid,notification_id uuid references notifications(id) on delete cascade);
\ir ../../supabase/migrations/20261217000006_phone_categories.sql
create trigger queue_review after insert on notifications
  for each row execute function notification_private.queue_review();
\ir ../../supabase/migrations/20261214000006_post_deletion.sql
\ir ../../supabase/migrations/20261226000004_common_mentor_feed.sql
insert into departments(id,name,code) values(uid_for(100),'CS','CS'),(uid_for(101),'EE','EE');
insert into auth.users select uid_for(i) from generate_series(1,9)i;
insert into profiles(id,email,full_name,year,department_id,is_onboarded)
 select uid_for(i),i::text,'Student '||i,case when i<=4 then i when i in (5,8) then 1 else 3 end,
 uid_for(case when i in (5,6) then 101 else 100 end),i<>8 from generate_series(1,9)i;
insert into notification_private.devices select id,id,now(),true from profiles;
insert into phone_preferences(user_id,muted) values(uid_for(5),array['mentor']);
insert into user_roles(user_id,role) values(uid_for(3),'student_mentor'),
 (uid_for(4),'student_mentor'),(uid_for(6),'student_mentor');
set role authenticated;
set test.uid='3';
insert into group_posts(author_id,group_type,mentor_year,title) values(auth.uid(),'mentor_year',1,'Welcome');
do $$begin
 assert (select author_role='Student Mentor' and author_context='Common Feed · Year 1' from group_posts);
 begin
   insert into group_posts(author_id,group_type,mentor_year) values(auth.uid(),'mentor_year',2);
   raise exception 'wrong year';
 exception when insufficient_privilege then null;end;
end$$;
reset role;
do $$begin
 assert (select count(*)=2 and bool_and(device_id in (uid_for(1),uid_for(6))) from notification_private.jobs);
 assert (select count(*)=3 and bool_and(user_id in (uid_for(1),uid_for(5),uid_for(6))
   and target_route='/mentorship/common') from notifications);
end$$;
set role authenticated;
set test.uid='4';
do $$begin assert not exists(select from group_posts);end$$;
insert into group_posts(author_id,group_type,mentor_year) values(auth.uid(),'mentor_year',2);
set test.uid='2';
do $$begin assert (select mentor_year=2 from group_posts);end$$;
set test.uid='5';
do $$begin
 assert (select mentor_year=1 from group_posts);
 begin
   insert into group_posts(author_id,group_type,mentor_year) values(auth.uid(),'mentor_year',1);
   raise exception 'student published';
 exception when raise_exception then assert sqlerrm='The selected designation is unavailable for this post';end;
end$$;
set test.uid='6';
do $$begin
 delete from group_posts;
 assert (select mentor_year=1 from group_posts);
end$$;
do $$declare i int;begin
 for i in 7..9 loop
   perform set_config('test.uid',i::text,true);
   assert not exists(select from group_posts);
   assert not can_post_to_group('mentor_year');
 end loop;
end$$;
set test.uid='3';
do $$begin
 update group_posts set title='changed';
 assert not found;
 delete from group_posts;
 assert found;
end$$;
reset role;
do $$begin assert (select mentor_year=2 from group_posts);end$$;

do $$begin
 assert (select user_id=uid_for(2) from notifications);
 assert (select device_id=uid_for(2) from notification_private.jobs);
end$$;
