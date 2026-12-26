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
create function is_admin(uuid) returns boolean language sql as $$select $1=uid_for(7)$$;
create table department_council_members(user_id uuid,department_id uuid,class_id uuid,post text);
create table notifications(user_id uuid,title text,body text,type text,target_route text,event_key text,unique(user_id,event_key));
alter table profiles enable row level security;
grant select,update on profiles to authenticated;
create policy read_profiles on profiles for select using(true);
\ir ../../supabase/migrations/20261213000001_lock_profile_after_onboarding.sql
insert into auth.users select uid_for(n) from generate_series(1,11)n;
insert into departments(id,name,code) values(uid_for(100),'Computing','CS'),(uid_for(101),'Electrical','EE');
insert into classes(id,department_id,year,section) values
  (uid_for(21),uid_for(100),1,'A'),(uid_for(22),uid_for(100),1,'B'),
  (uid_for(23),uid_for(100),2,'A'),(uid_for(24),uid_for(101),1,'B');
insert into profiles(id,email,department_id,year,is_onboarded,class_id)
  select uid_for(n),n::text,uid_for(100),case when n=10 then 3 else 1 end,n not in (9,10),
    case when n in (1,9,10) then null when n=3 then uid_for(22) else uid_for(21) end
    from generate_series(1,11)n;
insert into department_council_members values
  (uid_for(2),uid_for(100),uid_for(21),'cr'),
  (uid_for(3),uid_for(100),uid_for(22),'cr'),
  (uid_for(4),uid_for(100),uid_for(22),'acr'),
  (uid_for(5),uid_for(100),null,'dr'),
  (uid_for(8),uid_for(100),uid_for(23),'cr');
insert into user_roles(user_id,role,scope_id) values
  (uid_for(6),'council_member',null),(uid_for(7),'admin',null),(uid_for(11),'class_rep',uid_for(21));
\ir ../../supabase/migrations/20261226000003_student_sections.sql
set role authenticated;
set test.uid='9';
do $$begin
  begin update profiles set is_onboarded=true where id=auth.uid(); raise exception 'missing accepted';
  exception when raise_exception then assert sqlerrm='Select a section to complete onboarding';end;
  begin update profiles set is_onboarded=true,class_id=uid_for(24) where id=auth.uid();raise exception 'wrong department';
  exception when raise_exception then assert sqlerrm='Section does not match department and year';end;
  update profiles set is_onboarded=true,class_id=uid_for(21) where id=auth.uid();
  assert found;
end$$;
set test.uid='10';
update profiles set is_onboarded=true where id=auth.uid();
do $$begin assert (select is_onboarded from profiles where id=auth.uid());end$$;
do $$declare n int;begin
  foreach n in array array[4,5,6,7,8] loop
    perform set_config('test.uid',n::text,true);
    assert jsonb_array_length(cr_section_inbox()->'missing')=0;
  end loop;
end$$;
set test.uid='11';
do $$begin assert jsonb_array_length(cr_section_inbox()->'missing')=1;end$$;
set test.uid='1';
do $$begin
  begin perform choose_student_section(uid_for(23),true);raise exception 'wrong year';exception when no_data_found then null;end;
  assert choose_student_section(uid_for(21),true)='assigned';
  update profiles set class_id=uid_for(22) where id=auth.uid();
  assert not found;
  begin perform choose_student_section(uid_for(22),true);raise exception 'bypass';
  exception when raise_exception then assert sqlerrm='Section already selected';end;
  assert choose_student_section(uid_for(22),false)='pending';
  begin perform choose_student_section(uid_for(22),false);raise exception 'duplicate';exception when unique_violation then null;end;
  perform decide_section_request((select id from section_requests),'cancelled');
  assert choose_student_section(uid_for(22),false)='pending';
end$$;
select set_config('test.req',id::text,false) from section_requests where status='pending';
do $$declare n int;begin
  foreach n in array array[1,2,4,5,6,7,8,11] loop
    perform set_config('test.uid',n::text,true);
    assert jsonb_array_length(cr_section_inbox()->'requests')=0;
    if n<>1 then assert not exists(select from section_requests);end if;
    begin perform decide_section_request(current_setting('test.req')::uuid,'approved');raise exception 'unauthorized';
    exception when insufficient_privilege then null;end;
  end loop;
end$$;
reset role;
insert into department_council_members values(uid_for(1),uid_for(100),uid_for(22),'cr');
set role authenticated;
set test.uid='1';
do $$begin
  assert jsonb_array_length(cr_section_inbox()->'requests')=0;
  begin perform decide_section_request(current_setting('test.req')::uuid,'approved');raise exception 'self approval';
  exception when insufficient_privilege then null;end;
end$$;
set test.uid='3';
do $$begin
  assert jsonb_array_length(cr_section_inbox()->'requests')=1;
  assert jsonb_array_length(cr_section_inbox()->'missing')=0;
  perform decide_section_request(current_setting('test.req')::uuid,'rejected');
  assert (select class_id=uid_for(21) from profiles where id=uid_for(1));
end$$;
set test.uid='1';
select choose_student_section(uid_for(22),false);
set test.uid='3';
do $$declare req uuid:=(cr_section_inbox()->'requests'->0->>'id')::uuid;begin
  perform decide_section_request(req,'approved');
  assert (select class_id=uid_for(22) from profiles where id=uid_for(1));
  begin perform decide_section_request(req,'rejected');raise exception 'decided twice';
  exception when no_data_found then null;end;
end$$;
set test.uid='1';
select choose_student_section(uid_for(21),false);
reset role;
update profiles set year=2 where id=uid_for(1);
do $$begin
  assert not exists(select from section_requests where status='pending');
  assert (select class_id is null from profiles where id=uid_for(1));
  assert (select count(*)=2 from notifications where user_id=uid_for(1));
end$$;
