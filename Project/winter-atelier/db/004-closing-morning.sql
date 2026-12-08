-- 2026-12-08: a tree for day D now closes at D+1 06:00 Korea time, not at midnight,
-- so a party that runs past midnight can still light the tree and read letters.
-- Patches only the closing line of the live function, keeping the rest exactly as deployed.
do $$
declare
 d text:=pg_get_functiondef('winter.winter_request(jsonb)'::regprocedure);
 before text:='ending:=(special_day+1)::timestamp at time zone ''Asia/Seoul'';';
 after text:='ending:=((special_day+1)::timestamp+interval ''6 hours'') at time zone ''Asia/Seoul'';';
begin
 if position(after in d)>0 then return; end if;
 if position(before in d)=0 then raise exception 'winter_request: closing line not found'; end if;
 execute replace(d,before,after);
end$$;

-- Trees still open that close at midnight Korea time move to 06:00 the same morning,
-- and their letters are kept 6 hours longer to match.
update winter.trees
 set closes=closes+interval '6 hours', purge_at=purge_at+interval '6 hours'
 where closes>now() and (closes at time zone 'Asia/Seoul')::time='00:00';
