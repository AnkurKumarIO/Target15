-- Student app reviews (1-5 stars + optional message) and problem reports
-- (compulsory message, admin resolution tracking, 15-day auto-cleanup after resolution).

create table if not exists public.app_reviews (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  message text not null default '' check (length(message) <= 2000),
  app_version text not null default '' check (length(app_version) <= 40),
  platform text not null default '' check (length(platform) <= 20),
  created_at timestamptz not null default now()
);

create index if not exists idx_app_reviews_created_at
  on public.app_reviews (created_at desc);

alter table public.app_reviews enable row level security;
revoke all on public.app_reviews from public, anon, authenticated;
grant select, insert, delete on public.app_reviews to authenticated;

create policy "Authenticated users submit own reviews"
  on public.app_reviews
  for insert to authenticated
  with check (
    (select auth.uid()) is not null
    and user_id = (select auth.uid())
  );

create policy "Users view own reviews and admins view all"
  on public.app_reviews
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or public.is_admin((select auth.uid()))
  );

create policy "Admins delete reviews"
  on public.app_reviews
  for delete to authenticated
  using (public.is_admin((select auth.uid())));

create table if not exists public.app_problem_reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  message text not null check (length(btrim(message)) between 1 and 2000),
  app_version text not null default '' check (length(app_version) <= 40),
  platform text not null default '' check (length(platform) <= 20),
  status text not null default 'unresolved' check (status in ('unresolved', 'resolved')),
  resolved_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_app_problem_reports_status_created_at
  on public.app_problem_reports (status, created_at desc);

create index if not exists idx_app_problem_reports_resolved_at
  on public.app_problem_reports (resolved_at)
  where status = 'resolved' and resolved_at is not null;

create or replace function public.set_problem_report_resolved_at()
returns trigger
language plpgsql
as $$
begin
  if new.status = 'resolved' and (old.status is distinct from 'resolved') then
    new.resolved_at := coalesce(new.resolved_at, now());
  elsif new.status = 'unresolved' then
    new.resolved_at := null;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_set_problem_report_resolved_at on public.app_problem_reports;
create trigger trg_set_problem_report_resolved_at
  before update on public.app_problem_reports
  for each row
  execute function public.set_problem_report_resolved_at();

create or replace function public.purge_expired_resolved_problem_reports()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  deleted_count integer;
begin
  delete from public.app_problem_reports
  where status = 'resolved'
    and resolved_at is not null
    and resolved_at < now() - interval '15 days';
  get diagnostics deleted_count = row_count;
  return deleted_count;
end;
$$;

create or replace function public.trg_fn_purge_expired_problem_reports()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.purge_expired_resolved_problem_reports();
  return null;
end;
$$;

drop trigger if exists trg_purge_expired_problem_reports on public.app_problem_reports;
create trigger trg_purge_expired_problem_reports
  after insert or update on public.app_problem_reports
  for each statement
  execute function public.trg_fn_purge_expired_problem_reports();

-- Schedule a daily cleanup job when pg_cron is available on this Supabase project.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule(
      'purge-resolved-problem-reports',
      '0 3 * * *',
      'select public.purge_expired_resolved_problem_reports();'
    );
  end if;
exception
  when others then
    null;
end;
$$;

alter table public.app_problem_reports enable row level security;
revoke all on public.app_problem_reports from public, anon, authenticated;
grant select, insert, update, delete on public.app_problem_reports to authenticated;

create policy "Authenticated users submit problem reports"
  on public.app_problem_reports
  for insert to authenticated
  with check (
    (select auth.uid()) is not null
    and user_id = (select auth.uid())
    and status = 'unresolved'
    and resolved_at is null
  );

create policy "Users view own problem reports and admins view all"
  on public.app_problem_reports
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or public.is_admin((select auth.uid()))
  );

create policy "Admins update problem reports"
  on public.app_problem_reports
  for update to authenticated
  using (public.is_admin((select auth.uid())))
  with check (public.is_admin((select auth.uid())));

create policy "Admins delete problem reports"
  on public.app_problem_reports
  for delete to authenticated
  using (public.is_admin((select auth.uid())));
