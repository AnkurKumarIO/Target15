-- Run on a disposable empty database.
\set ON_ERROR_STOP on
do $$begin
  if not exists(select from pg_roles where rolname='authenticated') then create role authenticated; end if;
  if not exists(select from pg_roles where rolname='anon') then create role anon; end if;
end$$;
create function uid_for(n int) returns uuid language sql immutable as $$select md5(n::text)::uuid$$;
create table clubs(id uuid primary key,name text);
create table posts(id uuid primary key, title text, body text, author_name text,author_role text,
  author_context text,venue text,club_id uuid,kind text,status text,attachments jsonb default '[]',
  links jsonb default '[]',viewer int default 1);
create table group_posts(id uuid primary key,title text,body text,author_id uuid,author_name text,
  author_role text,author_context text,group_type text,department_id uuid,club_id uuid,class_id uuid,
  mentor_year int,is_approved boolean default true,attachments jsonb default '[]',links jsonb default '[]',viewer int default 1);
alter table posts enable row level security;
alter table group_posts enable row level security;
create policy campus_visibility on posts for select using (viewer=current_setting('test.uid')::int);
create policy group_visibility on group_posts for select using (viewer=current_setting('test.uid')::int);
grant select on clubs,posts,group_posts to authenticated;
\ir ../../supabase/migrations/20261226000006_feed_search.sql

insert into clubs values(uid_for(2),'Robotics Society');
insert into posts(id,title,body,venue,club_id,kind,status,viewer) values
  (uid_for(1),'Workshop','Circuit boards','Lab 301',uid_for(2),'event','approved',1),
  (uid_for(2),'Workshop','Circuit boards','Lab 301',uid_for(2),'event','pending',1),
  (uid_for(3),'Workshop','Circuit boards','Lab 301',uid_for(2),'event','approved',2);
insert into group_posts(id,title,group_type,department_id,attachments,links,viewer) values
  (uid_for(1),'Campus drive','tnp',uid_for(1),'[{"name":"50%_Offers.pdf"}]','[{"label":"Apply now"}]',1),
  (uid_for(2),'Campus drive','tnp',uid_for(2),'[]','[]',1),
  (uid_for(3),'Campus drive','sports',uid_for(1),'[]','[]',1),
  (uid_for(4),'Campus drive','tnp',uid_for(1),'[]','[]',2);
insert into group_posts(id,title,group_type,author_id,mentor_year) values
  (uid_for(5),'Welcome','mentor',uid_for(7),null),
  (uid_for(6),'Welcome','mentor',uid_for(8),null),
  (uid_for(7),'Welcome','mentor_year',uid_for(7),1),
  (uid_for(8),'Welcome','mentor_year',uid_for(8),2);
insert into group_posts(id,title,group_type,club_id,class_id,is_approved) values
  (uid_for(9),'Update','club',uid_for(9),null,true),
  (uid_for(10),'Update','club',uid_for(9),null,false),
  (uid_for(11),'Update','class',null,uid_for(11),true),
  (uid_for(12),'Update','intramural',null,null,true);
set role authenticated;
set test.uid='1';
do $$begin
  assert (select id=uid_for(1) from search_campus_posts('301   ROBOTICS circuit')) is true;
  assert not exists(select from search_campus_posts('%'));
  assert (select id=uid_for(1) from search_group_posts('drive','tnp',uid_for(1),null)) is true;
  assert (select id=uid_for(1) from search_group_posts('APPLY 50%_offers.pdf','tnp',uid_for(1),null)) is true;
  assert not exists(select from search_group_posts('50%X','tnp',uid_for(1),null));
  assert (select id=uid_for(3) from search_group_posts('DRIVE','sports',uid_for(1),null)) is true;
  assert (select id=uid_for(5) from search_group_posts('welcome','mentor',uid_for(7),null)) is true;
  assert (select id=uid_for(8) from search_group_posts('welcome','mentor_year',null,2)) is true;
  assert not exists(select from search_group_posts('welcome','mentor',null,null));
  assert (select id=uid_for(9) from search_group_posts('update','club',uid_for(9),null)) is true;
  assert (select id=uid_for(11) from search_group_posts('update','class',uid_for(11),null)) is true;
  assert (select id=uid_for(12) from search_group_posts('update','intramural',null,null)) is true;
end$$;
set test.uid='2';
do $$begin
  assert (select id=uid_for(3) from search_campus_posts('workshop')) is true;
  assert (select id=uid_for(4) from search_group_posts('drive','tnp',uid_for(1),null)) is true;
  assert not exists(select from search_group_posts('Welcome','mentor_year',null,1));
end$$;
