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
create function is_admin(uuid) returns boolean language sql as $$select $1=uid_for(4)$$;
create function is_council_member(uuid) returns boolean language sql as $$select $1=uid_for(3)$$;
create table posts(id uuid primary key,status text,attachments jsonb,links jsonb);
create table group_posts(id uuid primary key,is_approved boolean,attachments jsonb,links jsonb,viewer uuid);
create table lost_found_posts(id uuid primary key);
alter table group_posts enable row level security;
create policy allowed_viewer on group_posts for select using(viewer=auth.uid());
grant select on posts,group_posts,lost_found_posts to authenticated;
grant select,update on clubs to authenticated;
insert into auth.users select uid_for(n) from generate_series(1,4)n;
insert into profiles(id,email,full_name) select uid_for(n),n::text,'Student '||n from generate_series(1,4)n;
insert into clubs(id,name) values(uid_for(11),'Literature');
insert into posts values(uid_for(21),'approved','[{"url":"file","name":"first.pdf"}]','[{"url":"https://example.org"}]'),
  (uid_for(22),'pending','[]','[]');
insert into group_posts values(uid_for(31),true,'[{"url":"private"}]','[]',uid_for(1));
insert into lost_found_posts values(uid_for(41));
\ir ../../supabase/migrations/20261226000005_club_categories_saved_items.sql
set role authenticated;
set test.uid='1';
do $$begin
  assert (select category='Others' from clubs);
  update clubs set description='Book club';
  begin
    update clubs set category='Technical';
    raise exception 'branding rights also changed category';
  exception when insufficient_privilege then null;end;
  begin
    insert into saved_items(campus_id,kind) values(uid_for(22),'post');
    raise exception 'pending post saved';
  exception when insufficient_privilege then null;end;
  begin
    insert into saved_items(campus_id,kind,resource_url) values(uid_for(21),'link','file');
    raise exception 'unrelated link saved';
  exception when insufficient_privilege then null;end;
end$$;
insert into saved_items(campus_id,kind,resource_url) values
  (uid_for(21),'document','file'),(uid_for(21),'link','https://example.org'),(uid_for(21),'post','');
insert into saved_items(group_id,kind,resource_url) values(uid_for(31),'document','private');
insert into saved_items(lost_id,kind) values(uid_for(41),'post');
do $$begin
  assert (select count(*)=5 from saved_items);
  begin
    insert into saved_items(campus_id,kind) values(uid_for(21),'post');
    raise exception 'duplicate saved';
  exception when unique_violation then null;end;
end$$;
set test.uid='2';
do $$begin
  assert not exists(select from saved_items);
  delete from saved_items;
  assert not found;
  begin
    insert into saved_items(group_id,kind) values(uid_for(31),'post');
    raise exception 'saved a private post';
  exception when insufficient_privilege then null;end;
  begin
    insert into saved_items(user_id,campus_id,kind) values(uid_for(1),uid_for(21),'post');
    raise exception 'spoofed owner';
  exception when insufficient_privilege then null;end;
end$$;
insert into saved_items(campus_id,kind) values(uid_for(21),'post');
delete from saved_items where campus_id=uid_for(21);
set test.uid='3';
update clubs set category='Literary';
set test.uid='4';
do $$begin
  assert (select category='Literary' from clubs);
  update clubs set category='Cultural';
  assert not exists(select from saved_items);
  begin
    update clubs set category='Bad category';
    raise exception 'unknown category';
  exception when check_violation then null;end;
end$$;
reset role;
update group_posts set viewer=uid_for(2);
update posts set attachments='[]';
set role authenticated;
set test.uid='1';
do $$begin assert (select count(*)=3 from saved_items);end$$;
reset role;
delete from posts;
delete from group_posts;
delete from lost_found_posts;
do $$begin assert not exists(select from saved_items);end$$;
