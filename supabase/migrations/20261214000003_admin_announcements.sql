-- One transaction per announcement. Reuse the existing personal inbox and unread badge.
create function public.send_admin_announcement(p_title text, p_body text)
returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  sender uuid := auth.uid();
  recipients integer;
  announcement_key text := 'admin:' || gen_random_uuid();
begin
  if sender is null or public.is_admin(sender) is not true then
    raise exception 'Only admins can send announcements' using errcode = '42501';
  end if;
  if coalesce(p_title, '') !~ '[^[:space:]]' or char_length(p_title) > 80
     or coalesce(p_body, '') !~ '[^[:space:]]' or char_length(p_body) > 500 then
    raise exception 'Enter a title (1–80 characters) and message (1–500 characters)'
      using errcode = '22023';
  end if;
  insert into public.notifications(user_id, title, body, type, event_key)
  select p.id, 'Admin · ' || trim(p_title), trim(p_body), 'admin_announcement', announcement_key
  from public.profiles p where p.is_onboarded and p.id <> sender;
  get diagnostics recipients = row_count;
  return recipients;
end;
$$;

revoke all on function public.send_admin_announcement(text,text) from public, anon;
grant execute on function public.send_admin_announcement(text,text) to authenticated;
