-- Isolated Postgres or explicitly approved rehearsal DB only.
begin;
do $$
declare uid uuid:=gen_random_uuid(); other uuid:=gen_random_uuid(); tid uuid:=gen_random_uuid(); bare uuid:=gen_random_uuid();
 day text:=((now() at time zone 'Asia/Seoul')::date+7)::text; p jsonb; owner jsonb; result jsonb;
begin
 update winter.limits set ip_min=1000, tree_ip_min=1000, read_min=1000, show_min=1000;
 p:=jsonb_build_object('op','create_for_day','owner',uid,'invite_nonce','n','invite_digest','d','screen_nonce','s','screen_digest','v');
 -- A tree made with a name keeps it, trimmed.
 result:=public.winter_request(p||jsonb_build_object('tree',tid,'data',jsonb_build_object('specialDate',day,'name','  우리 팀 송년회  ')));
 assert result->>'id'=tid::text;
 assert (select name from winter.trees where id=tid)='우리 팀 송년회';
 -- A tree made without a name (or with only spaces) has none.
 result:=public.winter_request(p||jsonb_build_object('tree',bare,'data',jsonb_build_object('specialDate',day,'name','   ')));
 assert (select name from winter.trees where id=bare) is null;
 -- The owner's list shows the name.
 result:=public.winter_request(jsonb_build_object('op','list','owner',uid));
 assert (select count(*) from jsonb_array_elements(result->'trees') x where x->>'name'='우리 팀 송년회')=1;
 -- Every page that reads the tree sees the name.
 owner:=jsonb_build_object('role','owner','owner',uid,'tree',tid,'guest','host');
 assert public.winter_request(owner||'{"op":"state"}')->>'name'='우리 팀 송년회';
 assert public.winter_request(jsonb_build_object('op','state','role','guest','tree',tid,'guest','g1','version','n','ip','1'))->>'name'='우리 팀 송년회';
 assert public.winter_request(jsonb_build_object('op','state','role','screen','tree',tid,'version','s'))->>'name'='우리 팀 송년회';
 -- Only the owner renames; an empty name clears it.
 assert public.winter_request(owner||'{"op":"rename","data":{"name":"눈 오는 밤"}}')->>'ok'='true';
 assert (select name from winter.trees where id=tid)='눈 오는 밤';
 assert public.winter_request(owner||jsonb_build_object('owner',other)||'{"op":"rename","data":{"name":"남의 트리"}}')->>'status'='403';
 assert public.winter_request(jsonb_build_object('op','rename','role','guest','tree',tid,'guest','g1','version','n','ip','1','data',jsonb_build_object('name','손님')))->>'status'='403';
 assert public.winter_request(jsonb_build_object('op','rename','role','screen','tree',tid,'version','s','data',jsonb_build_object('name','상영')))->>'status'='403';
 assert (select name from winter.trees where id=tid)='눈 오는 밤';
 assert public.winter_request(owner||'{"op":"rename","data":{"name":" "}}')->>'ok'='true';
 assert (select name from winter.trees where id=tid) is null;
 assert public.winter_request(owner||'{"op":"state"}')->'name'='null'::jsonb;
end$$;
rollback;
