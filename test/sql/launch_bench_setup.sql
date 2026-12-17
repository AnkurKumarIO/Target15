-- Only on the disposable local PostgreSQL fixture after private_images_and_phone.sql.
\set ON_ERROR_STOP on
begin;
create schema launch_bench;
create table launch_bench.inbox as
select id, user_id, now()- (row_number() over())*interval '1 second' created_at, is_read
from (select gen_random_uuid() id, md5(n::text)::uuid user_id, i>5 is_read
from generate_series(1,5000) n cross join generate_series(1,50) i) t;
create index on launch_bench.inbox(user_id,created_at desc);
create index on launch_bench.inbox(user_id) where not is_read;
create table launch_bench.feed as
select gen_random_uuid() id,now()-i*interval '5 minutes' created_at, i%5 audience,
repeat('Campus notice ',30) body from generate_series(1,20000) i;
create index on launch_bench.feed(created_at desc,id desc);
analyze launch_bench.feed;
analyze launch_bench.inbox;
commit;
