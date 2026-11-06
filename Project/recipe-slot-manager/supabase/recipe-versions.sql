-- Recipe Slot Manager 레시피 버전 테이블, 권한, RLS 정책. setup.sql 다음에 한 번 실행한다.
-- 버전은 바뀌지 않으므로 행은 더하기만 한다(update·delete 권한 없음).

create table if not exists public.recipe_versions (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  key text not null check (char_length(key) between 1 and 100),
  body jsonb not null check (octet_length(body::text) <= 65536),
  saved_at timestamptz not null,
  primary key (user_id, key)
);

comment on table public.recipe_versions is '사용자별 레시피 저장 기록. 행 하나가 앱의 RecipeVersion 하나다.';
comment on column public.recipe_versions.key is '레시피 id|저장 시각(ISO 8601 UTC).';
comment on column public.recipe_versions.body is '앱의 RecipeVersion JSON (recipeId, savedAt, name, values).';
comment on column public.recipe_versions.saved_at is '그 버전을 저장한 시각.';

create index if not exists recipe_versions_user_saved_idx on public.recipe_versions (user_id, saved_at);

revoke all on public.recipe_versions from anon, authenticated;
grant select, insert on public.recipe_versions to authenticated;

alter table public.recipe_versions enable row level security;

create policy "recipe_versions: select own" on public.recipe_versions
  for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "recipe_versions: insert own" on public.recipe_versions
  for insert to authenticated
  with check ((select auth.uid()) = user_id);
