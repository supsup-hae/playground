-- 2026-12-08: a tree owner can give the tree a name (up to 20 characters).
-- The name is set when the tree is made, changed from the manage page, and shown
-- in the owner's tree list and on the guest and screen pages. A tree with no name
-- keeps the old look ("우리의 크리스마스 트리").
alter table winter.trees add column if not exists name text
 check (name is null or char_length(name) between 1 and 20);

-- Patches only the lines that need the name, keeping the rest of the live function as deployed.
do $$
declare
 d text:=pg_get_functiondef('winter.winter_request(jsonb)'::regprocedure);
 -- Pairs of {line as deployed, line with the name}.
 patches text[]:=array[
  -- the owner's tree list
  ['jsonb_build_object(''id'',id,''closes'',closes,''purgeAt'',purge_at)',
   'jsonb_build_object(''id'',id,''name'',name,''closes'',closes,''purgeAt'',purge_at)'],
  -- a new tree may come with a name
  ['invite_nonce,invite_digest,screen_nonce,screen_digest)',
   'invite_nonce,invite_digest,screen_nonce,screen_digest,name)'],
  ['p->>''screen_nonce'',p->>''screen_digest'');',
   'p->>''screen_nonce'',p->>''screen_digest'',nullif(btrim(data->>''name''),''''));'],
  -- every page that reads the tree sees its name
  ['''closed'',t.closes<=now());',
   '''closed'',t.closes<=now(),''name'',t.name);'],
  -- the owner renames the tree (an empty name clears it)
  [' elsif op=''moderate'' then',
   ' elsif op=''rename'' and role_name=''owner'' then
  update winter.trees set name=nullif(btrim(data->>''name''),'''') where id=tree_id;
 elsif op=''moderate'' then']
 ];
 i int;
begin
 for i in 1..array_length(patches,1) loop
  if position(patches[i][2] in d)>0 then continue; end if;
  if position(patches[i][1] in d)=0 then raise exception 'winter_request: line % not found', i; end if;
  d:=replace(d,patches[i][1],patches[i][2]);
 end loop;
 execute d;
end$$;
