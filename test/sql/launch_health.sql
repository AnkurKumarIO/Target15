-- Only in the disposable private_attachments.sql fixture.
\set ON_ERROR_STOP on
alter table public.posts add status text, add kind text, add id uuid, add starts_at timestamptz, add created_at timestamptz;
create role anon;
create role service_role;
create schema notification_private;
create table notification_private.jobs(result text, expires timestamptz, notification_id uuid);
create table public.notifications(id uuid, is_read boolean);
create table public.profiles(id uuid);
alter table storage.objects add created_at timestamptz default now();
create function public.is_admin(uid uuid) returns boolean language sql as $$ select uid='00000000-0000-0000-0000-000000000001'::uuid $$;
\ir ../../supabase/migrations/20261217000004_launch_health.sql
set test.uid='00000000-0000-0000-0000-000000000002';
set role authenticated;
select public.report_app_error('framework');
do $$begin
  begin perform public.launch_health();raise exception 'non-admin access';
  exception when insufficient_privilege then null;end;
end$$;
reset role;
do $$begin assert (select count(*) from public.expired_campus_pdfs())=0;end$$;
update storage.objects set created_at=now()-interval '61 days';
set test.uid='00000000-0000-0000-0000-000000000001';
set role authenticated;
do $$begin
assert (public.launch_health()->>'expired_batch')::integer=1;
assert (public.launch_health()->>'errors')::integer=1;
end$$;
