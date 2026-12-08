-- Isolated Postgres or explicitly approved rehearsal DB only.
begin;
do $$
declare uid uuid:=gen_random_uuid(); tid uuid:=gen_random_uuid();
 today_kst date:=(now() at time zone 'Asia/Seoul')::date;
 chosen date:=today_kst+365; p jsonb; bad text; result jsonb; cutoff timestamptz;
begin
 p:=jsonb_build_object('op','create_for_day','owner',uid,'tree',tid,
  'invite_nonce','n','invite_digest','d','screen_nonce','s','screen_digest','v');
 foreach bad in array array['2000-01-01','2026-02-30',(today_kst+366)::text, 'tomorrow', null] loop
  result:=public.winter_request(p||jsonb_build_object('data',jsonb_build_object('specialDate',bad)));
  assert result->>'error'='invalid_special_date', coalesce(bad,'null');
 end loop;
 assert not exists(select from winter.trees where id=tid);
 result:=public.winter_request(p||jsonb_build_object('data',jsonb_build_object('specialDate',chosen::text)));
 assert result->>'id'=tid::text;
 -- The day's party may run past midnight: letters stay open until 6 a.m. the next morning (KST).
 cutoff:=((chosen+1)::timestamp+interval '6 hours') at time zone 'Asia/Seoul';
 assert (result->>'closes')::timestamptz=cutoff;
 assert exists(select from winter.trees where id=tid and closes=cutoff and purge_at=cutoff+interval '30 days');
 assert public.winter_request((p-'owner')||jsonb_build_object('data',jsonb_build_object('specialDate',chosen::text)))->>'status'='401';
 assert not has_function_privilege('anon','public.winter_request(jsonb)','EXECUTE');
 assert not has_function_privilege('authenticated','public.winter_request(jsonb)','EXECUTE');
 assert has_function_privilege('service_role','public.winter_request(jsonb)','EXECUTE');
 assert exists(select from pg_proc p join pg_roles r on r.oid=p.proowner where p.oid='public.winter_request(jsonb)'::regprocedure and r.rolname='winter_api' and not r.rolbypassrls and p.prosecdef);
end$$;
rollback;
