-- Supplemental guard: earlier permissive policies accepted any pending author.
-- stamp_author resolves and verifies author_role before RLS checks.
begin;
create policy "Require campus posting designation" on public.posts
as restrictive for insert to authenticated
with check (
  author_id = (select auth.uid())
  and author_role = any(public.posting_roles('campus',club_id))
  and (
    (status='approved' and author_role='Council Member' and approved_by=auth.uid())
    or (status='pending' and approved_by is null and (
       (club_id is not null and author_role in ('Club Head','Core Member','Club Member'))
       or (club_id is null and author_role in ('Council Member','Admin','T&P Representative','Sports Secretary','Student Mentor'))
       or (club_id is null and author_role in ('DR','ADR') and exists(
          select from public.department_council_members d where d.user_id=auth.uid()
            and upper(trim(d.post))=author_role and d.can_post
       ))
    ))
  )
);
commit;
