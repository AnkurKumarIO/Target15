-- Run with psql -v ON_ERROR_STOP=1 on an empty disposable database.
begin;
create role authenticated;
create schema auth;
create function auth.uid() returns uuid language sql as $$select current_setting('test.uid')::uuid$$;
create table profiles(id uuid primary key,full_name text);
create table clubs(id uuid primary key,name text);
create table departments(id uuid primary key,name text,code text);
create table classes(id uuid primary key,department_id uuid,year int,section text);
create table user_roles(user_id uuid,role text,scope_id uuid);
create table club_members(user_id uuid,club_id uuid,role text,can_post boolean);
create table department_council_members(user_id uuid,department_id uuid,class_id uuid,post text,can_post boolean,can_post_dept_notices boolean);
create function is_admin(uuid) returns boolean language sql as $$select exists(select from user_roles where user_id=$1 and role='admin')$$;
create table posts(author_id uuid,club_id uuid);
create table group_posts(author_id uuid,group_type text,class_id uuid,club_id uuid,department_id uuid);
create table lost_found_posts(user_id uuid,user_name text);
select set_config('test.uid',gen_random_uuid()::text,true);
insert into profiles values(auth.uid(),'Test Author');
insert into group_posts values(auth.uid(),'class',null);
\ir ../migrations/20261214000009_post_authors.sql
do $$
declare
  u uuid := auth.uid();
  c uuid := gen_random_uuid();
  d uuid := gen_random_uuid();
  b uuid := gen_random_uuid();
begin
  assert (select author_name='Test Author' and author_role is null from group_posts);
  insert into clubs values(b,'Music Club');
  insert into departments values(d,'Computing','CSE');
  insert into classes values(c,d,3,'A');
  insert into club_members values(u,b,'head',true);
  insert into department_council_members values
    (u,d,c,' CR ',true,false),(u,d,null,'adr',true,false),
    (u,d,null,'sports_secretary',true,false),(u,d,null,'technical_secretary',false,true);
  assert posting_roles('department',d)=array['ADR','Department · Technical Secretary'];
  assert posting_roles('sports',d)=array['Sports Secretary'];
  assert cardinality(posting_roles('sports',gen_random_uuid()))=0;
  assert cardinality(posting_roles('tnp',d))=0;
  assert posting_roles('campus',null)=array['ADR','Sports Secretary','Student'];
  assert posting_roles('campus',b)=array['Club Head','Student'];
  insert into posts(author_id,club_id,author_role) values(u,b,'Student');
  assert (select author_role='Student' and author_context='Music Club' from posts);
  insert into group_posts(author_id,group_type,class_id,author_name) values(u,'class',c,'Fake');
  insert into group_posts(author_id,group_type,club_id) values(u,'club',b);
  assert (select author_role='Club Head' from group_posts where club_id=b);
  begin
    insert into group_posts(author_id,group_type,class_id,author_role) values(u,'class',c,'Admin');
    raise exception 'unexpected designation accepted';
  exception when raise_exception then
    assert sqlerrm='The selected designation is unavailable for this post';
  end;
  delete from department_council_members;
  update profiles set full_name='New Name';
  update group_posts set author_role='Admin',author_name='Fake';
  assert (select author_role='CR' and author_name='Test Author' and author_context='CSE · Year 3 · Section A'
    from group_posts where class_id=c);
  insert into user_roles values(u,'class_rep',c),(u,'council_member',null),(u,'admin',null);
  assert posting_roles('class',c)=array['CR','Admin'];
  assert posting_roles('campus',null)=array['Council Member','Admin','Student'];
  insert into lost_found_posts values(u,'Fake');
  assert (select user_name='New Name' from lost_found_posts);
end $$;
rollback;
