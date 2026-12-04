begin;
create extension if not exists pg_cron;
select cron.schedule('winter-retention','*/15 * * * *',
 $$delete from winter.trees where purge_at<=now(); delete from winter.hits where updated<now()-interval '2 hours';$$);
commit;
