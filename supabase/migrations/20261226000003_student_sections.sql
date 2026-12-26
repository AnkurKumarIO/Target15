begin;

-- Keep the existing profile lock. Only the two narrow RPCs below can set a
-- student's missing section or apply an approved correction after onboarding.
create table public.section_requests (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles on delete cascade,
  original_class uuid not null references public.classes on delete cascade,
  requested_class uuid not null references public.classes on delete cascade,
  status text not null default 'pending' check(status in ('pending','approved','rejected','cancelled')),
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  decided_by uuid references public.profiles on delete set null,
  check (original_class <> requested_class)
);
create unique index one_pending_section_request on public.section_requests(student_id) where status='pending';
create index section_request_history on public.section_requests(student_id,created_at desc);
create index section_request_queue on public.section_requests(requested_class) where status='pending';
alter table public.section_requests enable row level security;
revoke all on public.section_requests from public,anon,authenticated;
grant select on public.section_requests to authenticated;
create policy own_section_requests on public.section_requests for select to authenticated
  using (student_id=auth.uid());

-- is_class_cr also grants posting rights to ACRs and admins. Section decisions
-- require an actual CR appointment, including legacy first-year assignments.
create function public.section_representatives()
returns table(rep uuid, section_id uuid)
language sql stable security definer set search_path=public,pg_temp as $$
  select m.user_id,c.id from department_council_members m
  join classes c on c.id=m.class_id and c.department_id=m.department_id
  where m.post='cr'
  union
  select r.user_id,c.id from user_roles r join classes c on c.id=r.scope_id
  where r.role='class_rep' and c.year=1
$$;
revoke all on function public.section_representatives() from public,anon,authenticated;

create function public.validate_student_section() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if not new.is_onboarded then return new; end if;
  if tg_op='INSERT' or not old.is_onboarded then
    if new.department_id is null or new.year is null then
      raise exception 'Department and year are required';
    end if;
    if new.class_id is null and exists(select from classes
        where department_id=new.department_id and year=new.year) then
      raise exception 'Select a section to complete onboarding';
    end if;
  elsif new.class_id is not distinct from old.class_id and
      (new.department_id,new.year) is distinct from (old.department_id,old.year) then
    -- Promotion/transfer without a new section: require selection again.
    new.class_id := null;
  end if;
  if new.class_id is not null and not exists(select from classes
      where id=new.class_id and department_id=new.department_id and year=new.year) then
    raise exception 'Section does not match department and year';
  end if;
  return new;
end $$;
create trigger validate_student_section before insert or update of
  class_id,department_id,year,is_onboarded on public.profiles
  for each row execute function public.validate_student_section();

create function public.cancel_stale_section_requests() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
  update section_requests set status='cancelled',decided_at=now()
    where student_id=new.id and status='pending';
  return new;
end $$;
create trigger cancel_stale_section_requests after update on public.profiles
  for each row when ((old.class_id,old.department_id,old.year,old.is_onboarded)
    is distinct from (new.class_id,new.department_id,new.year,new.is_onboarded))
  execute function public.cancel_stale_section_requests();

create function public.choose_student_section(p_class uuid,p_initial boolean)
returns text language plpgsql security definer set search_path=public,pg_temp as $$
declare
  student profiles%rowtype;
  target classes%rowtype;
  request_id uuid;
begin
  select * into strict student from profiles where id=auth.uid() and is_onboarded for update;
  select * into strict target from classes where id=p_class and
    department_id=student.department_id and year=student.year for share;
  if student.class_id=p_class then return 'unchanged'; end if;
  if not exists(select from classes where id=student.class_id
      and department_id=student.department_id and year=student.year) then
    if p_initial is not true then raise exception 'Refresh your profile'; end if;
    update profiles set class_id=p_class,updated_at=now() where id=student.id;
    return 'assigned';
  end if;

  if p_initial is not false then raise exception 'Section already selected'; end if;
  insert into section_requests(student_id,original_class,requested_class)
    values(student.id,student.class_id,p_class) returning id into request_id;
  insert into notifications(user_id,title,body,type,target_route,event_key)
    select rep,'Section change requested','Open Sections in the CR Dashboard to review a request for section '||target.section||'.',
      'general','/cr/sections','section_requested:'||request_id
    from section_representatives() where section_id=p_class and rep<>student.id;
  return 'pending';
end $$;

create function public.cr_section_inbox() returns jsonb
language sql stable security definer set search_path=public,pg_temp as $$
  with mine as (
    select c.* from section_representatives() r join classes c on c.id=r.section_id
    where r.rep=auth.uid()
  )
  select jsonb_build_object(
    'missing',coalesce((
      select jsonb_agg(jsonb_build_object('name',p.full_name,'roll',p.roll_no,
        'department',d.code,'year',p.year) order by d.code,p.year,p.roll_no)
      from profiles p join departments d on d.id=p.department_id
      where p.is_onboarded and exists(select from mine m
        where m.department_id=p.department_id and m.year=p.year)
      and not exists(select from classes c where c.id=p.class_id
        and c.department_id=p.department_id and c.year=p.year)
    ),'[]'::jsonb),
    'requests',coalesce((
      select jsonb_agg(jsonb_build_object('id',r.id,'name',p.full_name,'roll',p.roll_no,
        'department',d.code,'year',p.year,'from',src.section,'to',dest.section) order by r.created_at)
      from section_requests r join mine dest on dest.id=r.requested_class
      join profiles p on p.id=r.student_id and p.class_id=r.original_class
      join departments d on d.id=p.department_id
      join classes src on src.id=r.original_class
      where r.status='pending' and p.id<>auth.uid() and p.is_onboarded
        and p.department_id=dest.department_id and p.year=dest.year
    ),'[]'::jsonb)
  )
$$;

create function public.decide_section_request(p_request uuid,p_decision text)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare
  student profiles%rowtype;
  req section_requests%rowtype;
  destination text;
begin
  if p_decision='cancelled' then
    update section_requests set status='cancelled',decided_at=now(),decided_by=auth.uid()
      where id=p_request and student_id=auth.uid() and status='pending';
    if not found then raise insufficient_privilege; end if;
    return;
  end if;
  if p_decision is null or p_decision not in ('approved','rejected') then raise insufficient_privilege; end if;
  -- Lock profile first, as in choose_student_section and profile changes.
  select p.* into student from profiles p join section_requests r on r.student_id=p.id
    join section_representatives() cr on cr.section_id=r.requested_class and cr.rep=auth.uid()
    where r.id=p_request and p.id<>auth.uid() and p.is_onboarded for update of p;
  if not found then raise insufficient_privilege; end if;
  select * into strict req from section_requests where id=p_request and status='pending'
    and original_class=student.class_id and student_id=student.id for update;
  select section into strict destination from classes where id=req.requested_class
    and department_id=student.department_id and year=student.year for share;
  update section_requests set status=p_decision,decided_at=now(),decided_by=auth.uid() where id=req.id;
  if p_decision='approved' then
    update profiles set class_id=req.requested_class,updated_at=now() where id=student.id;
  end if;
  insert into notifications(user_id,title,body,type,target_route,event_key)
  values(student.id,'Section change '||p_decision,
    'Your request to join section '||destination||' was '||p_decision||'.',
    'general','/profile','section_decided:'||req.id);
end $$;

revoke all on function public.choose_student_section(uuid,boolean), public.cr_section_inbox(),
  public.decide_section_request(uuid,text) from public,anon;
grant execute on function public.choose_student_section(uuid,boolean), public.cr_section_inbox(),
  public.decide_section_request(uuid,text) to authenticated;
commit;
