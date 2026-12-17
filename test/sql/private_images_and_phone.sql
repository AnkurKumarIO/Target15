-- Disposable database only, after launch_health.sql.
\set ON_ERROR_STOP on
reset role;
begin;
alter table public.posts add poster_url text;
alter table public.group_posts add image_urls text[];
alter table public.profiles add primary key(id);
alter table public.notifications add user_id uuid,add target_route text,add type text;
create table notification_private.devices(id uuid,user_id uuid,inbox_alerts boolean,refreshed_at timestamptz);
alter table notification_private.jobs add device_id uuid;
commit;
\ir ../../supabase/migrations/20261217000005_private_post_images.sql
\ir ../../supabase/migrations/20261217000006_phone_categories.sql
create trigger queue_inbox_push after insert on public.notifications for each row
when (not new.is_read) execute function notification_private.queue_review();
set test.uid='00000000-0000-0000-0000-000000000001';
insert into public.profiles values(auth.uid());
insert into notification_private.devices values(gen_random_uuid(),auth.uid(),true,now());
insert into storage.objects(bucket_id,name) select 'attachments',prefix||'/'||auth.uid()||'/123_image.jpg' from unnest(array['campus_posts','group_class']) prefix;
insert into public.posts(author_id,viewer,poster_url) select auth.uid(),auth.uid(),'https://demo/storage/v1/object/public/attachments/'||name from storage.objects where name like 'campus%';
insert into public.group_posts(author_id,viewer,image_urls) select auth.uid(),auth.uid(),array['https://demo/storage/v1/object/public/attachments/'||name] from storage.objects where name like 'group%jpg';
set role authenticated;
do $$begin assert (select count(*) from storage.objects where name like '%jpg')=2; end$$;
insert into public.phone_preferences(muted) values(array['academic']);
set test.uid='00000000-0000-0000-0000-000000000002';
do $$begin
 assert (select count(*) from storage.objects where name like '%jpg')=0;
 assert (select count(*) from public.phone_preferences)=0;
end$$;
reset role;
set test.uid='00000000-0000-0000-0000-000000000001';
insert into public.notifications(id,user_id,is_read,target_route,type) values
(gen_random_uuid(),auth.uid(),false,'/academics','general'),
(gen_random_uuid(),auth.uid(),false,'/sports','general'),
(gen_random_uuid(),auth.uid(),false,null,'admin_announcement');
do $$begin
 assert (select count(*) from notification_private.jobs)=2;
 assert not exists(select from notification_private.jobs j join public.notifications n on n.id=j.notification_id where n.target_route='/academics');
end$$;
