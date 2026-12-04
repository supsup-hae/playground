-- 계정마다 올릴 수 있는 행 수 상한 (decisions D3).
-- 문장이 끝난 뒤 이 계정의 행 수를 세어 상한을 넘으면 그 문장 전체를 되돌린다.
-- 이미 있는 행을 고치는 upsert 는 행 수가 늘지 않으므로 막히지 않는다.
-- 동시에 여러 문장이 들어오면 상한을 조금 넘을 수 있다(엄격한 한도가 아니라 사고 방지용).
-- 앱은 오류 메시지의 "row_limit <표>: <상한>" 을 읽어 작업 기록에 쉬운 말로 남긴다.

create or replace function public.enforce_row_limit()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  max_rows bigint := tg_argv[0]::bigint;
  total bigint;
begin
  if auth.uid() is null then
    return null;
  end if;
  execute format('select count(*) from %I.%I where user_id = $1', tg_table_schema, tg_table_name)
    into total
    using auth.uid();
  if total > max_rows then
    raise exception 'row_limit %: %', tg_table_name, max_rows using errcode = 'P0001';
  end if;
  return null;
end;
$$;

comment on function public.enforce_row_limit() is '계정마다 행 수 상한. 인자: 상한.';

drop trigger if exists recipes_row_limit on public.recipes;
create trigger recipes_row_limit after insert on public.recipes
  for each statement execute function public.enforce_row_limit('2000');

drop trigger if exists loadouts_row_limit on public.loadouts;
create trigger loadouts_row_limit after insert on public.loadouts
  for each statement execute function public.enforce_row_limit('500');

drop trigger if exists recipe_versions_row_limit on public.recipe_versions;
create trigger recipe_versions_row_limit after insert on public.recipe_versions
  for each statement execute function public.enforce_row_limit('20000');

drop trigger if exists photos_row_limit on public.photos;
create trigger photos_row_limit after insert on public.photos
  for each statement execute function public.enforce_row_limit('50000');

drop trigger if exists place_logs_row_limit on public.place_logs;
create trigger place_logs_row_limit after insert on public.place_logs
  for each statement execute function public.enforce_row_limit('20000');

drop trigger if exists photo_sources_row_limit on public.photo_sources;
create trigger photo_sources_row_limit after insert on public.photo_sources
  for each statement execute function public.enforce_row_limit('100');
