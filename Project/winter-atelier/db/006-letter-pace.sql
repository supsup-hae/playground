-- 2026-12-16 Letters on the projector come round faster: shorter flights (2 s each way instead of 2.8),
-- reading time max(4, 2 + 0.1 s per character) instead of max(5.5, 2.5 + 0.15), and a 0.5 s rest instead of 2.
-- assets/solstice-atelier.html counts the same (driftTime, readingTime, LETTER_REST); change both together.
create or replace function winter.cue(t winter.trees, cmd text, expected bigint, first_id bigint) returns jsonb
language plpgsql set search_path to 'pg_catalog', 'winter' as $$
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
  select sum(.95+4.0+greatest(4,2+.1*c)+.5) into cycle from unnest(lengths)c;
  loop
   if sequence_no>1 and elapsed>=cycle then
    rounds:=floor(elapsed/cycle);sequence_no:=sequence_no+n*rounds;start_at:=start_at+cycle*rounds;elapsed:=greatest(0,elapsed-cycle*rounds);
   end if;
   lead:=case when sequence_no=1 then 2.4 else .95 end;
   d:=lead+4.0+greatest(4,2+.1*lengths[pos])+.5;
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
