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
create table department_council_members(id uuid primary key, user_id uuid, department_id uuid,post text);
create table mentor_mentees(id uuid primary key default gen_random_uuid(), mentor_id uuid, mentee_id uuid,created_at timestamptz default now());
create table group_posts(author_id uuid, group_type text);
alter table group_posts enable row level security;
create policy baseline on group_posts for all using (true);
insert into group_posts values(uid_for(3),'mentor');
alter table department_council_members enable row level security;
create policy baseline on department_council_members for all using (true);
create table notifications(user_id uuid,title text,body text,type text,target_route text,event_key text,unique(user_id,event_key));
create function is_admin(uuid) returns boolean language sql as $$select $1=uid_for(11)$$;
create function is_council_member(uuid) returns boolean language sql as $$select $1=uid_for(12)$$;
create function is_student_mentor(user_uuid uuid) returns boolean language sql security definer as
$$select exists(select from user_roles where user_id=user_uuid and role='student_mentor')$$;
alter table user_roles enable row level security;
alter table mentor_mentees enable row level security;
create policy "Authenticated users can read Student Mentors" on user_roles for select
  to authenticated using (role='student_mentor');
create policy admin on user_roles for all using (is_admin(auth.uid()));
grant all on all tables in schema public to authenticated;
insert into departments(id,name,code) values(uid_for(100),'CS','CS'),(uid_for(101),'EE','EE');
insert into auth.users select uid_for(i) from generate_series(1,13)i;
insert into profiles(id,email,full_name,year,department_id,is_onboarded)
 select uid_for(i),i::text,'Student '||i,case when i in (3,4,10) then 3 when i=9 then 4 when i=8 then 2 else 1 end,
 uid_for(case when i=10 then 101 else 100 end),i between 3 and 10 from generate_series(1,13)i;
insert into department_council_members values(uid_for(21),uid_for(1),uid_for(100),'dr'),(uid_for(22),uid_for(2),uid_for(100),'adr');
insert into user_roles(user_id,role) values(uid_for(3),'student_mentor'),(uid_for(4),'student_mentor');
insert into mentor_mentees(mentor_id,mentee_id,created_at) values
 (uid_for(3),uid_for(5),'2026-01-01'),(uid_for(4),uid_for(5),'2026-02-01'),(uid_for(3),uid_for(8),now());
\ir ../../supabase/migrations/20261226000002_department_mentorship.sql
create trigger student_mentor_appointed after insert on user_roles for each row execute function notify_student_mentor_assignment();
create trigger mentee_added after insert on mentor_mentees for each row execute function notify_mentee_added();
do $$begin
 assert (select count(*)=2 from mentor_history);
 assert (select mentor_id=uid_for(3) from mentor_mentees);
end$$;
set role authenticated;
set test.uid='1';
do $$begin
 assert department_mentorship(uid_for(101)) is null;
 begin
   perform department_mentorship(uid_for(100),'appoint',1,uid_for(10));
   raise exception 'cross dept';
 exception when raise_exception then assert sqlerrm='Ineligible mentor';end;
 begin
   perform department_mentorship(uid_for(100),'assign',1,uid_for(3),uid_for(8));
   raise exception 'wrong year';
 exception when raise_exception then assert sqlerrm='Ineligible student';end;
 perform department_mentorship(uid_for(100),'appoint',2,uid_for(9));
 perform department_mentorship(uid_for(100),'distribute',1);
 perform department_mentorship(uid_for(100),'distribute',2);
end$$;
reset role;
do $$begin
 assert (select count(*)=4 from mentor_mentees);
 assert (select count(*) in (1,2) from mentor_mentees where mentor_id=uid_for(3));
 assert (select mentor_id=uid_for(9) from mentor_mentees where mentee_id=uid_for(8));
end$$;
set role authenticated;
set test.uid='5';
do $$begin
 assert (select count(*)=1 from mentor_mentees);
 assert (select user_id=uid_for(3) from user_roles) is true;
 assert (select count(*)=1 from group_posts);
end$$;
set test.uid='2';
do $$begin
 assert department_mentorship(uid_for(100)) is null;
 begin update department_council_members set post='dr' where id=uid_for(22); raise exception 'self promotion';
 exception when insufficient_privilege then null;end;
 begin perform department_mentorship(uid_for(100),'delegate',null,uid_for(22)); raise exception 'self delegation';
 exception when insufficient_privilege then null;end;
end$$;
set test.uid='1';
select department_mentorship(uid_for(100),'delegate',null,uid_for(22));
set test.uid='2';
select department_mentorship(uid_for(100),'assign',1,uid_for(4),uid_for(5));
select department_mentorship(uid_for(100),'distribute',1);
set test.uid='1';
select department_mentorship(uid_for(100),'revoke',null,uid_for(22));
do $$declare n int;begin
 foreach n in array array[2,3,11,12] loop
  perform set_config('test.uid',n::text,true);
  assert department_mentorship(uid_for(100)) is null;
  if n in (11,12) then
    assert (select count(*)=3 from mentor_directory());
    assert not exists(select from mentor_mentees);
    assert not exists(select from group_posts);
    assert not exists(select from user_roles where role='student_mentor');
  end if;
  begin perform department_mentorship(uid_for(100),'distribute',1); raise exception 'unauthorized';
  exception when insufficient_privilege then null;end;
  begin insert into user_roles(user_id,role) values(uid_for(10),'student_mentor');raise exception 'direct grant';
  exception when insufficient_privilege then null;end;
  begin delete from mentor_mentees;raise exception 'direct delete';
  exception when insufficient_privilege then null;end;
 end loop;
end$$;
reset role;
update profiles set year=2 where id=uid_for(5);
select department_mentorship(uid_for(100),'distribute',2);
update profiles set year=4 where id=uid_for(4);
do $$begin
 assert (select mentor_id=uid_for(4) from mentor_mentees where mentee_id=uid_for(5)) is true;
end$$;
update profiles set year=4 where id=uid_for(3);
update profiles set year=2 where id in (uid_for(6),uid_for(7));
do $$begin
 assert (select count(*)=4 from mentor_mentees);
end$$;
update profiles set year=3 where id=uid_for(5);
do $$begin assert not exists(select from mentor_mentees where mentee_id=uid_for(5));end$$;
select department_mentorship(uid_for(100),'remove',2,uid_for(4));
do $$begin
 assert not is_student_mentor(uid_for(4));
 assert (select count(*)=3 from mentor_mentees);
 assert not exists(select from mentor_mentees where mentor_id=uid_for(4));
end$$;
