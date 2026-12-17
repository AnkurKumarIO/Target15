-- Standalone fixture for an EMPTY local PostgreSQL database only.
\set ON_ERROR_STOP on
create schema storage;
create schema auth;
create role authenticated;
create function auth.uid() returns uuid language sql as $$select current_setting('test.uid')::uuid$$;
create table storage.buckets(id text, public boolean);
insert into storage.buckets values ('attachments',true);
create table storage.objects(bucket_id text,name text,metadata jsonb);
create table public.posts(author_id uuid,attachments jsonb,viewer uuid);
create table public.group_posts(like public.posts);
alter table storage.objects enable row level security;
alter table public.posts enable row level security;
alter table public.group_posts enable row level security;
create policy visible on public.posts for select using (viewer=auth.uid());
create policy visible on public.group_posts for select using (viewer=auth.uid());
grant usage on schema storage,auth to authenticated;
grant select on public.posts, public.group_posts, storage.objects to authenticated;
grant insert on storage.objects to authenticated;
\ir ../../supabase/migrations/20261217000003_private_post_attachments.sql
set test.uid='00000000-0000-0000-0000-000000000001';
set role authenticated;
insert into storage.objects values ('attachments','group_class/'||auth.uid()||'/123_notes.pdf','{"size":5242880}');
do $$begin
  begin
    insert into storage.objects values ('attachments','campus_posts/'||auth.uid()||'/123_notes.pdf','{"size":5242881}');
    raise exception 'oversize accepted';
  exception when insufficient_privilege then null; end;
end$$;
reset role;
insert into public.group_posts select auth.uid(), jsonb_build_array(jsonb_build_object('url','https://demo/storage/v1/object/public/attachments/'||name)),auth.uid() from storage.objects;
set role authenticated;
do $$begin assert (select count(*) from storage.objects)=1;end$$;
set test.uid='00000000-0000-0000-0000-000000000002';
do $$begin assert (select count(*) from storage.objects)=0;end$$;
reset role;
insert into public.group_posts select auth.uid(),attachments,auth.uid() from public.group_posts;
set role authenticated;
do $$begin assert (select count(*) from storage.objects)=0;end$$;
