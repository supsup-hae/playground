-- Replace the existing RPC in place; PostgreSQL retains the owner and execute grants.
-- Older databases cannot silently create a dated tree with the legacy cutoff.
begin;
create or replace function public.winter_request(p jsonb) returns jsonb
language plpgsql security definer set search_path=pg_catalog,winter as $$
declare
 op text:=p->>'op'; role_name text:=p->>'role'; tree_id uuid:=(p->>'tree')::uuid;
 uid uuid:=(p->>'owner')::uuid; guest_id text:=p->>'guest'; data jsonb:=coalesce(p->'data','{}');
 lim winter.limits; t winter.trees; previous winter.receipts; wait_for int; amount int; receipt_id bigint;
 ending timestamptz; special_day date; today_in_seoul date; stage jsonb; result jsonb; settings_key text; chosen text;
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
 if op in ('create','create_for_day','list') then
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
  if op='create_for_day' then
   if coalesce(data->>'specialDate','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then
    return '{"status":400,"error":"invalid_special_date"}';
   end if;
   begin
    special_day:=(data->>'specialDate')::date;
   exception when datetime_field_overflow or invalid_datetime_format then
    return '{"status":400,"error":"invalid_special_date"}';
   end;
   today_in_seoul:=(now() at time zone 'Asia/Seoul')::date;
   if special_day < today_in_seoul or special_day > today_in_seoul+365 then
    return '{"status":400,"error":"invalid_special_date"}';
   end if;
   ending:=(special_day+1)::timestamp at time zone 'Asia/Seoul';
  else
   -- Compatibility for earlier builds until they are replaced.
   ending:=(date_trunc('year',now() at time zone 'Asia/Seoul')+interval '1 year') at time zone 'Asia/Seoul';
  end if;
  insert into winter.trees(id,owner_id,closes,purge_at,invite_nonce,invite_digest,screen_nonce,screen_digest)
   values(tree_id,uid,ending,ending+make_interval(days=>lim.retention),p->>'invite_nonce',p->>'invite_digest',p->>'screen_nonce',p->>'screen_digest');
  return jsonb_build_object('id',tree_id,'closes',ending);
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
commit;
