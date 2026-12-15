-- Public by design: About is accessible from the sign-in screen.
-- Credits are independent of accounts and never grant application roles.
create table public.app_team_credits (
  id uuid primary key default gen_random_uuid(),
  section text not null check (section in ('development', 'contributors')),
  display_name text not null check (length(btrim(display_name)) between 1 and 80),
  contribution text not null default '' check (length(contribution) <= 160),
  github text not null default '' check (github ~ '^([a-zA-Z0-9-]{1,39})?$'),
  linkedin text not null default '' check (linkedin ~ '^([a-zA-Z0-9_-]{1,100})?$'),
  sort_order integer not null default 0 check (sort_order between 0 and 9999)
);

alter table public.app_team_credits enable row level security;
revoke all on public.app_team_credits from public, anon, authenticated;
grant select on public.app_team_credits to anon, authenticated;
grant insert, update, delete on public.app_team_credits to authenticated;

create policy "Public team credits" on public.app_team_credits
  for select to anon, authenticated using (true);
create policy "Admins manage team credits" on public.app_team_credits
  for all to authenticated
  using (public.is_admin((select auth.uid())))
  with check (public.is_admin((select auth.uid())));

insert into public.app_team_credits(section, display_name, sort_order) values
  ('contributors', 'AnkurKumarIO', 10),
  ('contributors', 'Clive', 20),
  ('contributors', 'OmSwapnilGade', 30),
  ('contributors', 'catriatbus', 40);
