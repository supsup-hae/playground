-- Rehearsal projects only. All synthetic records roll back, including limit overrides.
begin;
do $$
declare owner_a uuid:=gen_random_uuid(); owner_b uuid:=gen_random_uuid(); a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid();
 host jsonb; guest jsonb; screen jsonb; letter jsonb; r jsonb; result jsonb; first_id bigint; n integer;
begin
 host:=jsonb_build_object('owner',owner_a,'tree',a,'role','owner','guest','host');
 r:=public.winter_request(host||'{"op":"create","invite_nonce":"n","invite_digest":"good","screen_nonce":"v","screen_digest":"beam"}');
 assert r->>'id'=a::text;
 r:=public.winter_request(host||jsonb_build_object('tree',b,'op','create','invite_nonce','n','invite_digest','good','screen_nonce','v','screen_digest','beam'));
 assert r->>'id'=b::text;
 r:=public.winter_request(host||jsonb_build_object('tree',gen_random_uuid(),'op','create'));assert r->>'error'='daily_limit';
 update winter.trees set created=created-interval '1 day' where id=b;
 r:=public.winter_request(host||jsonb_build_object('tree',gen_random_uuid(),'op','create','invite_nonce','n','invite_digest','good','screen_nonce','v','screen_digest','beam'));
 update winter.trees set created=created-interval '2 days' where owner_id=owner_a;
 r:=public.winter_request(host||jsonb_build_object('tree',gen_random_uuid(),'op','create'));assert r->>'error'='active_limit';
 r:=public.winter_request(host||jsonb_build_object('owner',owner_b,'op','export'));assert r->>'status'='403';
 guest:=jsonb_build_object('role','guest','tree',a,'guest','guest1','ip',a);
 screen:=jsonb_build_object('role','screen','tree',a,'version','v');
 letter:=jsonb_build_object('op','letter','fingerprint','f','data',jsonb_build_object('text',repeat('눈',80),'name','테스트','requestKey','k','model',1,'color','#e48390','trim','gold','twig',123));
 for i in 1..30 loop
  r:=public.winter_request(guest||'{"guest":"reader","op":"state"}');assert r ? 'items';
 end loop;
 r:=public.winter_request(guest||'{"guest":"reader","op":"state"}');assert r->>'status'='429';
 r:=public.winter_request(guest||letter);first_id:=(r->>'id')::bigint;
 assert first_id>0;
 assert public.winter_request(guest||letter)->>'id'=first_id::text;
 assert public.winter_request(guest||letter||'{"fingerprint":"different"}')->>'status'='409';
 for i in 2..3 loop
  r:=public.winter_request(guest||jsonb_set(letter,'{data,requestKey}',to_jsonb(i::text)));assert r->>'ok'='true';
 end loop;
 r:=public.winter_request(guest||jsonb_set(letter,'{data,requestKey}','"k4"'));assert r->>'status'='429' and (r->>'retry')::int between 1 and 60;
 delete from winter.hits where bucket='write:'||a||':guest1';
 for i in 4..5 loop r:=public.winter_request(guest||jsonb_set(letter,'{data,requestKey}',to_jsonb(i::text)));assert r->>'ok'='true';end loop;
 r:=public.winter_request(host||jsonb_build_object('op','moderate','data',jsonb_build_object('id',first_id,'hidden',true)));
 assert public.winter_request(guest||jsonb_set(letter,'{data,requestKey}','"k6"'))->>'error'='guest_limit';
 r:=public.winter_request(host||jsonb_build_object('op','moderate','data',jsonb_build_object('id',first_id,'hidden',false)));
 r:=public.winter_request(guest||'{"op":"state"}');assert jsonb_array_length(r->'items')=5;
 assert not exists(select from jsonb_array_elements(r->'items') i where i ?| array['text','name','body','author']);
 assert public.winter_request(guest||'{"op":"export"}')->>'status'='403';
 r:=public.winter_request(screen||'{"op":"state"}');assert not exists(select from jsonb_array_elements(r->'items') i where i ? 'text');
 assert public.winter_request(screen||'{"op":"state","version":"invalid"}')->>'status'='403';
 r:=public.winter_request(host||jsonb_build_object('op','publish','data',jsonb_build_object('first',first_id)));
 r:=public.winter_request(screen||'{"op":"state"}');
 assert (r#>>'{stage,current}')::bigint=first_id;
 select count(*) into n from jsonb_array_elements(r->'items') i where i ? 'text';assert n=1;
 assert r#>>'{items,0,text}'=repeat('눈',80);
 r:=public.winter_request(host||'{"op":"control","data":{"command":"pause","seq":1}}');
 assert public.winter_request(screen||'{"op":"state"}')#>>'{stage,status}'='paused';
 r:=public.winter_request(host||'{"op":"control","data":{"command":"next","seq":1}}');
 assert public.winter_request(screen||'{"op":"state"}')#>>'{stage,seq}'='2';
 assert not exists(select from jsonb_array_elements(public.winter_request(guest||'{"op":"state"}')->'items') i where i ?| array['text','name']);
 -- With a real retained letter, query under the same identity and RLS role used by the API.
 perform set_config('winter.actor','guest',true);
 execute 'set local role winter_api';
 assert not exists(select from winter.letters where tree=a);
 execute 'reset role';
 -- Independent guests on one network fill the tree, preserving the default 3/min write rate.
 delete from winter.hits where bucket in ('net:'||a,'tree-net:'||a||':'||a);
 for i in 6..200 loop
  r:=public.winter_request(guest||jsonb_build_object('guest','g'||i)||letter);assert r->>'ok'='true';
 end loop;
 r:=public.winter_request(guest||'{"guest":"last"}'||letter);assert r->>'error'='tree_limit';
 assert (select count(*) from winter.letters where tree=a)=200;
 r:=public.winter_request(host||'{"op":"close"}');assert r->>'ok'='true';
 assert public.winter_request(guest||letter)->>'status'='410';
 r:=public.winter_request(guest||'{"role":"exchange","op":"exchange","digest":"good","data":{"kind":"invite"}}');
 assert r->>'status'='410';assert jsonb_array_length(public.winter_request(host||'{"op":"export"}')->'letters')=200;
 update winter.trees set purge_at=now()-interval '1 second' where id=a;
 assert public.winter_request(host||'{"op":"export"}')->>'status'='404';
 delete from winter.trees where id=a and purge_at<=now();
 assert not exists(select from winter.receipts where tree=a);
 assert not exists(select from winter.ornaments where tree=a);
 assert not exists(select from winter.letters where tree=a);
 assert not has_function_privilege('anon','public.winter_request(jsonb)','execute');
 assert not has_function_privilege('authenticated','public.winter_request(jsonb)','execute');
 assert not has_schema_privilege('anon','winter','usage');
 assert not has_schema_privilege('authenticated','winter','usage');
end$$;
-- RLS itself, not just the HTTP response or schema grants.
set local role winter_api;
select set_config('winter.actor','guest',true);
do $$begin assert not exists(select 1 from winter.letters);end$$;
rollback;
