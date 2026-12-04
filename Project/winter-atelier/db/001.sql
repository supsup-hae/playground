-- Run once as the Supabase project migration owner. No client role owns data.
begin;
create schema winter;
revoke all on schema winter from public, anon, authenticated;
create role winter_api nologin nosuperuser nobypassrls;
grant winter_api to current_user;
grant usage on schema winter to winter_api;
create table winter.limits (
 singleton boolean primary key default true check(singleton), daily int default 2, active int default 3,
 per_guest int default 5, per_tree int default 200, write_min int default 3, read_min int default 30,
 show_min int default 60, invite_min int default 120, tree_ip_min int default 240, ip_min int default 360, retention int default 30,
 check (least(daily,active,per_guest,per_tree,write_min,read_min,show_min,invite_min,tree_ip_min,ip_min,retention)>0)
);
insert into winter.limits(singleton) values(true);
create table winter.trees(
 id uuid primary key, owner_id uuid not null, created timestamptz not null default now(),
 closes timestamptz not null, purge_at timestamptz not null, settings jsonb not null default '{}',
 published boolean not null default false, used int not null default 0,
 invite_nonce text not null, invite_digest text not null, invite_on boolean not null default true,
 screen_nonce text not null, screen_digest text not null,
 current_id bigint, since_at double precision, paused_at double precision, seq bigint not null default 0
);
create index tree_owner on winter.trees(owner_id, created);
create index purge_due on winter.trees(purge_at);
create table winter.ornaments(
 id bigint generated always as identity primary key, tree uuid not null references winter.trees on delete cascade,
 idx int not null, model int not null check(model between 0 and 6), color text not null, trim text not null, twig int,
 hidden boolean not null default false, chars int not null check(chars between 1 and 80), unique(tree,idx), unique(tree,id)
);
create table winter.letters(
 tree uuid not null, id bigint primary key, body text not null check(char_length(body) between 1 and 80),
 author text not null check(char_length(author)<=24),foreign key(tree,id) references winter.ornaments(tree,id) on delete cascade
);
-- Independent ledger. Hiding or deleting a letter never refunds a slot.
create table winter.receipts(
 tree uuid not null references winter.trees on delete cascade, guest text not null, key text not null,
 fingerprint text not null, ornament bigint not null, primary key(tree,guest,key)
);
create table winter.hits(bucket text primary key, stamps timestamptz[] not null, updated timestamptz not null);
create index hits_age on winter.hits(updated);
create function winter.target() returns uuid language sql stable as
$$select nullif(current_setting('winter.tree',true),'')::uuid$$;
create function winter.actor() returns text language sql stable as
$$select current_setting('winter.actor',true)$$;
alter table winter.trees enable row level security;
alter table winter.ornaments enable row level security;
alter table winter.letters enable row level security;
alter table winter.receipts enable row level security;
alter table winter.hits enable row level security;
alter table winter.limits enable row level security;
create policy limits_read on winter.limits for select to winter_api using(true);
create policy rate_internal on winter.hits to winter_api using(true) with check(true);
create policy tenant on winter.trees to winter_api using(id=winter.target() or owner_id=nullif(current_setting('winter.owner',true),'')::uuid)
 with check(id=winter.target() or owner_id=nullif(current_setting('winter.owner',true),'')::uuid);
create policy ornaments_read on winter.ornaments for select to winter_api using(tree=winter.target() and (winter.actor()='owner' or (winter.actor() in ('guest','screen') and not hidden)));
create policy ornaments_add on winter.ornaments for insert to winter_api with check(tree=winter.target() and winter.actor() in ('owner','guest'));
create policy ornaments_edit on winter.ornaments for update to winter_api using(tree=winter.target() and winter.actor()='owner');
create policy letters_read on winter.letters for select to winter_api using(tree=winter.target() and
 (winter.actor()='owner' or (winter.actor()='screen' and exists(select 1 from winter.trees t join winter.ornaments o on o.tree=t.id and o.id=t.current_id where t.id=letters.tree and t.published and t.closes>now() and not o.hidden and o.id=letters.id))));
create policy letters_add on winter.letters for insert to winter_api with check(tree=winter.target() and winter.actor() in ('guest','owner'));
create policy ledger on winter.receipts to winter_api using(tree=winter.target() and guest=current_setting('winter.guest',true))
 with check(tree=winter.target() and guest=current_setting('winter.guest',true));
grant select on winter.limits to winter_api;
grant select,insert,update on winter.trees,winter.hits,winter.ornaments to winter_api;
grant select,insert on winter.letters,winter.receipts to winter_api;
grant usage on all sequences in schema winter to winter_api;
-- Exact rolling minute. Conflicting requests serialize on their shared bucket.
create function winter.charge(k text, cap int) returns int language plpgsql as $$
declare a timestamptz[]; ts timestamptz;
begin
 insert into winter.hits values(k,'{}',clock_timestamp()) on conflict do nothing;
 select stamps into a from winter.hits where bucket=k for update;
 ts:=clock_timestamp();
 select coalesce(array_agg(x order by x),'{}') into a from unnest(a) x where x>ts-interval '60 seconds';
 if cardinality(a)>=cap then return greatest(1,ceil(extract(epoch from a[1]+interval '60 seconds'-ts))::int);end if;
 update winter.hits set stamps=array_append(a,ts), updated=ts where bucket=k;
 return 0;
end$$;
create function winter.cue(t winter.trees, cmd text, expected bigint, first_id bigint) returns jsonb language plpgsql as $$
declare ids bigint[]; lengths int[]; pos int; n int; stamp float8:=extract(epoch from clock_timestamp());
 start_at float8:=coalesce(t.since_at,stamp); pause_at float8:=t.paused_at; sequence_no bigint:=t.seq;
 d float8; elapsed float8; cycle float8; rounds bigint; lead float8;
begin
 select array_agg(id order by idx),array_agg(chars order by idx) into ids,lengths from winter.ornaments where tree=t.id and not hidden;
 n:=coalesce(cardinality(ids),0);
 if not t.published then return jsonb_build_object('status','waiting','seq',0,'current',ids[1],'next',ids[2]);end if;
 pos:=array_position(ids,t.current_id);
 if n>0 then
  if pos is null then
   pos:=coalesce(array_position(ids,first_id),1); sequence_no:=sequence_no+1;start_at:=stamp;
   if pause_at is not null then pause_at:=stamp;end if;
  end if;
  elapsed:=greatest(0,coalesce(pause_at,stamp)-start_at);
  select sum(.95+5.6+greatest(5.5,2.5+.15*c)+2) into cycle from unnest(lengths)c;
  loop
   if sequence_no>1 and elapsed>=cycle then
    rounds:=floor(elapsed/cycle);sequence_no:=sequence_no+n*rounds;start_at:=start_at+cycle*rounds;elapsed:=greatest(0,elapsed-cycle*rounds);
   end if;
   lead:=case when sequence_no=1 then 2.4 else .95 end;
   d:=lead+5.6+greatest(5.5,2.5+.15*lengths[pos])+2;
   exit when elapsed<d;
   elapsed:=elapsed-d;start_at:=start_at+d;pos:=pos%n+1;sequence_no:=sequence_no+1;
  end loop;
  if expected=sequence_no then
   if cmd='next' then pos:=pos%n+1;start_at:=stamp;sequence_no:=sequence_no+1;if pause_at is not null then pause_at:=stamp;end if;
   elsif cmd='pause' then pause_at:=coalesce(pause_at,stamp);
   elsif cmd='resume' and pause_at is not null then start_at:=start_at+stamp-pause_at;pause_at:=null;end if;
  end if;
 else start_at:=0;pause_at:=null;end if;
 if (t.current_id,t.since_at,t.paused_at,t.seq) is distinct from (ids[pos],start_at,pause_at,sequence_no) then
  update winter.trees set current_id=ids[pos],since_at=start_at,paused_at=pause_at,seq=sequence_no where id=t.id;
 end if;
 return jsonb_build_object('status',case when pause_at is null then 'live' else 'paused' end,'current',ids[pos],
 'next',case when n>0 then ids[pos%n+1] end,'elapsed',case when n>0 then greatest(0,coalesce(pause_at,stamp)-start_at) else 0 end,
 'seq',sequence_no,'lead',case when sequence_no=1 then 2.4 else .95 end);
end$$;
-- Only the server may supply identity. This definer is deliberately NOT a table owner
-- and has no BYPASSRLS, even when invoked through the service-role Data API.
create function public.winter_request(p jsonb) returns jsonb
language plpgsql security definer set search_path=pg_catalog,winter as $$
declare
 op text:=p->>'op'; role_name text:=p->>'role'; tree_id uuid:=(p->>'tree')::uuid;
 uid uuid:=(p->>'owner')::uuid; guest_id text:=p->>'guest'; data jsonb:=coalesce(p->'data','{}');
 lim winter.limits; t winter.trees; previous winter.receipts; wait_for int; amount int; receipt_id bigint;
 ending timestamptz; stage jsonb; result jsonb; settings_key text; chosen text;
begin
 select * into strict lim from winter.limits;
 perform set_config('winter.tree',coalesce(tree_id::text,''),true),set_config('winter.owner',coalesce(uid::text,''),true),
 set_config('winter.actor','unchecked',true),set_config('winter.guest',coalesce(guest_id,''),true);
 -- A made-up tree id cannot allocate arbitrary per-tree buckets.
 if op='guard' or role_name in ('guest','exchange') then
  wait_for:=winter.charge('net:'||(p->>'ip'),lim.ip_min);
  if wait_for>0 then return jsonb_build_object('status',429,'retry',wait_for);end if;
 end if;
 if op='guard' then return '{"ok":true}';end if;
 if op in ('create','list') then
  if uid is null then return '{"status":401}';end if;
  if op='list' then
   select coalesce(jsonb_agg(jsonb_build_object('id',id,'closes',closes,'purgeAt',purge_at) order by created desc),'[]')
    into result from winter.trees where owner_id=uid and purge_at>now();return jsonb_build_object('trees',result);
  end if;
  perform pg_advisory_xact_lock(hashtextextended(uid::text,18));
  select count(*) into amount from winter.trees where owner_id=uid and created>=date_trunc('day',now(),'Asia/Seoul');
  if amount>=lim.daily then return '{"status":409,"error":"daily_limit"}';end if;
  select count(*) into amount from winter.trees where owner_id=uid and closes>now();
  if amount>=lim.active then return '{"status":409,"error":"active_limit"}';end if;
  ending:=(date_trunc('year',now() at time zone 'Asia/Seoul')+interval '1 year') at time zone 'Asia/Seoul';
  insert into winter.trees(id,owner_id,closes,purge_at,invite_nonce,invite_digest,screen_nonce,screen_digest)
   values(tree_id,uid,ending,ending+make_interval(days=>lim.retention),p->>'invite_nonce',p->>'invite_digest',p->>'screen_nonce',p->>'screen_digest');
  return jsonb_build_object('id',tree_id);
 end if;
 if op='exchange' then
  wait_for:=winter.charge('invite:'||(p->>'ip'),lim.invite_min);
  if wait_for>0 then return jsonb_build_object('status',429,'retry',wait_for);end if;
 end if;
 select * into t from winter.trees where id=tree_id for update;
 if not found or t.purge_at<=now() then return '{"status":404}';end if;
 if role_name in ('guest','exchange') then
  wait_for:=winter.charge('tree-net:'||tree_id||':'||(p->>'ip'),lim.tree_ip_min);
  if wait_for>0 then return jsonb_build_object('status',429,'retry',wait_for);end if;
 end if;
 if op='exchange' then
  if data->>'kind'='invite' and t.invite_on and t.invite_digest=p->>'digest' then result:='{"ok":true}';
  elsif data->>'kind'='screen' and t.screen_digest=p->>'digest' then result:=jsonb_build_object('version',t.screen_nonce);
  else return '{"status":403}';end if;
  if t.closes<=now() then return '{"status":410}';end if;
  return result;
 end if;
 if role_name='owner' and uid=t.owner_id then null;
 elsif role_name='guest' and guest_id is not null then null; -- API verified the signed tree-specific session
 elsif role_name='screen' and p->>'version'=t.screen_nonce then null;
 else return '{"status":403}';end if;
 perform set_config('winter.actor',role_name,true);
 if t.closes<=now() and not (role_name='owner' and op in ('export','state')) then return '{"status":410}';end if;
 if role_name='screen' and op<>'state' or role_name='guest' and op not in ('state','letter') then return '{"status":403}';end if;
 if op='letter' then
  select * into previous from winter.receipts where tree=tree_id and guest=guest_id and key=data->>'requestKey';
  if found then
   if previous.fingerprint<>p->>'fingerprint' then return '{"status":409,"error":"key_reused"}';end if;
   return jsonb_build_object('ok',true,'id',previous.ornament);
  end if;
  if t.used>=lim.per_tree then return '{"status":409,"error":"tree_limit"}';end if;
  select count(*) into amount from winter.receipts where tree=tree_id and guest=guest_id;
  if amount>=lim.per_guest then return '{"status":409,"error":"guest_limit"}';end if;
  wait_for:=winter.charge('write:'||tree_id||':'||guest_id,lim.write_min);
  if wait_for>0 then return jsonb_build_object('status',429,'retry',wait_for);end if;
  insert into winter.ornaments(tree,idx,model,color,trim,twig,chars)
   values(tree_id,t.used,(data->>'model')::int,data->>'color',data->>'trim',(data->>'twig')::int,char_length(data->>'text')) returning id into receipt_id;
  insert into winter.letters values(tree_id,receipt_id,data->>'text',data->>'name');
  insert into winter.receipts values(tree_id,guest_id,data->>'requestKey',p->>'fingerprint',receipt_id);
  update winter.trees set used=used+1 where id=tree_id;
  return jsonb_build_object('ok',true,'id',receipt_id);
 elsif op='state' then
  if role_name in ('guest','screen') then
   wait_for:=winter.charge(role_name||':'||tree_id||':'||coalesce(guest_id,'projector'),case when role_name='guest' then lim.read_min else lim.show_min end);
   if wait_for>0 then return jsonb_build_object('status',429,'retry',wait_for);end if;
  end if;
  if role_name<>'guest' then stage:=winter.cue(t,null,null,null);end if;
  if role_name='guest' then
   select coalesce(jsonb_agg(jsonb_build_object('id',id,'idx',idx,'model',model,'color',color,'trim',trim,'twig',twig) order by idx),'[]')
    into result from winter.ornaments where tree=tree_id;
  else
   select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id',o.id,'idx',idx,'model',model,'color',color,'trim',trim,'twig',twig,'hidden',hidden,'text',l.body,'name',l.author)) order by idx),'[]')
    into result from winter.ornaments o left join winter.letters l on l.id=o.id and l.tree=o.tree where o.tree=tree_id;
  end if;
  result:=jsonb_build_object('items',result,'owner',role_name='owner','projector',role_name='screen','published',t.published,'settings',t.settings,'stage',stage,'closed',t.closes<=now());
  if role_name='owner' then result:=result||jsonb_build_object('invite_nonce',t.invite_nonce,'invite_on',t.invite_on,'screen_nonce',t.screen_nonce);end if;
  return result;
 elsif op='export' then
  select coalesce(jsonb_agg(jsonb_build_object('본문',body,'이름',author,'숨김',hidden) order by idx),'[]')
   into result from winter.letters l join winter.ornaments o using(tree,id) where tree=tree_id;return jsonb_build_object('letters',result);
 elsif op='moderate' then
  update winter.ornaments set hidden=(data->>'hidden')::boolean where tree=tree_id and id=(data->>'id')::bigint;
  if not found then return '{"status":404}';end if;
 elsif op='settings' then
  settings_key:=data->>'key';chosen:=data->>'value';
  if settings_key in ('candy','candle','wreath') and chosen<>'off' and exists(select 1 from jsonb_each_text(t.settings) k where k.key in ('candy','candle','wreath') and k.key<>settings_key and k.value=chosen)
  then return '{"status":409,"error":"occupied"}';end if;
  update winter.trees set settings=settings||jsonb_build_object(settings_key,chosen) where id=tree_id;
 elsif op='publish' then
  if not exists(select 1 from winter.ornaments where tree=tree_id and not hidden) then return '{"status":409,"error":"empty_programme"}';end if;
  update winter.trees set published=true where id=tree_id;t.published:=true;
  perform winter.cue(t,null,null,(data->>'first')::bigint);
 elsif op='control' then
  if not t.published then return '{"status":409}';end if;
  perform winter.cue(t,data->>'command',(data->>'seq')::bigint,null);
 elsif op='rotate' then
  update winter.trees set invite_on=true,invite_nonce=p->>'invite_nonce',invite_digest=p->>'invite_digest' where id=tree_id;
 elsif op='disable' then update winter.trees set invite_on=false where id=tree_id;
 elsif op='screen_rotate' then update winter.trees set screen_nonce=p->>'screen_nonce',screen_digest=p->>'screen_digest' where id=tree_id;
 elsif op='close' then update winter.trees set closes=now(),purge_at=now()+make_interval(days=>lim.retention) where id=tree_id;
 else return '{"status":400}';end if;
 return '{"ok":true}';
end$$;
grant create on schema public to winter_api;
alter function public.winter_request(jsonb) owner to winter_api;
revoke create on schema public from winter_api;
revoke all on function public.winter_request(jsonb) from public,anon,authenticated;
grant execute on function public.winter_request(jsonb) to service_role;
revoke all on all tables in schema winter from public,anon,authenticated;
revoke all on all functions in schema winter from public,anon,authenticated;
grant execute on all functions in schema winter to winter_api;
commit;
