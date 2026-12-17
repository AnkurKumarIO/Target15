-- Disposable database only after private_images_and_phone.sql.
\set ON_ERROR_STOP on
reset role;
alter table public.posts add author_role text,add club_id uuid,add approved_by uuid;
create table public.department_council_members(user_id uuid,post text,can_post boolean);
insert into public.department_council_members values ('00000000-0000-0000-0000-000000000001','dr',true), ('00000000-0000-0000-0000-000000000001','adr',false);
grant select on public.department_council_members to authenticated;
grant insert on public.posts to authenticated;
create policy baseline on public.posts for insert to authenticated with check(author_id=auth.uid());
-- Simulate the array returned by the existing verified designation helper.
create function public.posting_roles(text,uuid) returns text[] language sql as
$$select array['Student','CR','ACR','DR','ADR','Admin','Council Member','Student Mentor','T&P Representative','Sports Secretary','Club Head','Core Member']$$;
\ir ../../supabase/migrations/20261217000007_campus_submission_scope.sql
set role authenticated;
set test.uid='00000000-0000-0000-0000-000000000001';
do $$
declare label text;
begin
 foreach label in array array['Student','CR','ACR','ADR','Club Head','Core Member','Unknown'] loop
   begin
     insert into public.posts(author_id,author_role,status) values(auth.uid(),label,'pending');
     raise exception 'Accepted invalid role %',label;
   exception when insufficient_privilege then null;end;
 end loop;
 foreach label in array array['DR','Admin','Student Mentor','T&P Representative','Sports Secretary'] loop
   insert into public.posts(author_id,author_role,status) values(auth.uid(),label,'pending');
   begin
     insert into public.posts(author_id,author_role,status,approved_by) values(auth.uid(),label,'approved',auth.uid());
     raise exception 'Allowed auto approval %',label;
   exception when insufficient_privilege then null;end;
 end loop;
 insert into public.posts(author_id,author_role,status,approved_by) values(auth.uid(),'Council Member','approved',auth.uid());
 insert into public.posts(author_id,author_role,status,club_id) values(auth.uid(),'Club Head','pending',gen_random_uuid());
end$$;
