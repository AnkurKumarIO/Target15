-- Run with psql -v ON_ERROR_STOP=1 on an empty disposable database only.
begin;
create role authenticated;
create role anon;
create role service_role;
create schema auth;
create schema storage;
create table storage.buckets(id text primary key,name text,public boolean,file_size_limit int,allowed_mime_types text[]);
create table storage.objects(bucket_id text,name text);
create function storage.foldername(text) returns text[] language sql as $$select string_to_array($1,'/')$$;
create function auth.uid() returns uuid language sql as $$select current_setting('test.uid')::uuid$$;
create table auth.users(id uuid primary key);
create type app_role as enum ('club_member');
create table profiles(id uuid primary key,is_onboarded boolean default true, class_id uuid, department_id uuid, year int);
create table clubs(id uuid primary key);
create table club_members(user_id uuid,club_id uuid);
create table club_follows(user_id uuid,club_id uuid);
create table user_roles(user_id uuid,role app_role,scope_id uuid);
create table group_posts(id uuid primary key default gen_random_uuid(),author_id uuid,group_type text,title text,
  is_approved boolean,club_id uuid,class_id uuid,department_id uuid);
create function has_role(uuid,app_role) returns boolean language sql as $$select false$$;
create function is_admin(uuid) returns boolean language sql as $$select $1='00000000-0000-0000-0000-000000000001'::uuid$$;
create function is_council_member(uuid) returns boolean language sql as $$select $1='00000000-0000-0000-0000-000000000002'::uuid$$;
create function is_class_cr(uuid,uuid) returns boolean language sql as $$
  select $1='00000000-0000-0000-0000-000000000003'::uuid and $2=$1
$$;
alter table group_posts enable row level security;
create policy fixture_read on group_posts for select using(true);
\ir ../migrations/20261015000001_lost_found.sql
\ir ../migrations/20261017000001_campus_posts_and_approvals.sql
\ir ../migrations/20261018000001_campus_notifications.sql
\ir ../migrations/20261214000001_notification_inbox.sql
\ir ../migrations/20261214000002_review_push.sql
\ir ../migrations/20261214000003_admin_announcements.sql
\ir ../migrations/20261214000004_inbox_push.sql
\ir ../migrations/20261214000005_allow_cr_delete_class_posts.sql
\ir ../migrations/20261214000006_post_deletion.sql

grant usage on schema auth to authenticated;
grant select,delete on posts,group_posts,lost_found_posts to authenticated;
insert into auth.users select ('00000000-0000-0000-0000-00000000000'||i)::uuid from generate_series(1,4) i;
insert into profiles(id) select id from auth.users;
insert into posts(author_id,kind,title,body,status)
  select id,'notice',status::text,'Text',status from profiles cross join unnest(enum_range(null::post_status)) status;
insert into lost_found_posts(user_id,user_name,type,title,description,category,location)
  select id,'Author','lost','Lost keys','Description','Keys','Campus' from profiles;
insert into group_posts(author_id,group_type,title,is_approved,class_id)
  select '00000000-0000-0000-0000-000000000004','class','Lecture',false,id from profiles;
insert into notifications(user_id,title,body,type,event_key)
  select author_id,'Class','Lecture','general','group:'||id from group_posts;
insert into notifications(user_id,title,body,type,target_route)
  select author_id,'Update','Event','event_updated','/post/'||id from posts;
insert into notifications(user_id,title,body,type,post_id)
  select user_id,'Match','Found','match',id from lost_found_posts;
set local role authenticated;
do $$
declare
  admin_id uuid := '00000000-0000-0000-0000-000000000001';
  council uuid := '00000000-0000-0000-0000-000000000002';
  rep uuid := '00000000-0000-0000-0000-000000000003';
  author uuid := '00000000-0000-0000-0000-000000000004';
  n integer;
  key text;
begin
  perform set_config('test.uid',rep::text,true);
  delete from group_posts;
  get diagnostics n=row_count;
  assert n=1;
  assert not exists(select from group_posts where class_id=rep);
  perform set_config('test.uid',author::text,true);
  perform bind_inbox_push('fixture-inbox-device');
  delete from posts;
  get diagnostics n=row_count;
  assert n=3;
  delete from lost_found_posts;
  get diagnostics n=row_count;
  assert n=1;
  delete from group_posts where class_id=author;
  assert found;
  perform set_config('test.uid',council::text,true);
  delete from posts where author_id=rep;
  get diagnostics n=row_count;
  assert n=3;
  delete from lost_found_posts where user_id=rep;
  assert not found;
  delete from group_posts;
  assert not found;
  begin
    perform recall_admin_announcement('admin:fixture');
    raise exception 'Non-admin recall accepted';
  exception when insufficient_privilege then null;
  end;
  perform set_config('test.uid',admin_id::text,true);
  delete from posts;
  get diagnostics n=row_count;
  assert n=6;
  delete from group_posts;
  get diagnostics n=row_count;
  assert n=2;
  delete from lost_found_posts;
  get diagnostics n=row_count;
  assert n=3;
  perform send_admin_announcement('Library','Open late');
  select id into strict key from admin_announcement_history();
  n := recall_admin_announcement(key);
  assert n=3;
end $$;
reset role;
do $$begin
  assert not exists(select from notifications);
  assert not exists(select from notification_private.jobs);
end $$;
rollback;
