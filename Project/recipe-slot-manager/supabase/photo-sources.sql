-- Recipe Slot Manager 계정의 사진 폴더 목록 표, 권한, RLS 정책. photo-log.sql 다음에 한 번 실행한다.
-- 폴더를 목록에서 빼면 그 행을 지우므로 delete 권한이 있다(본인 행만).
-- 사진 파일·맥 북마크·안드로이드 권한 값은 올리지 않는다.

create table if not exists public.photo_sources (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id text not null check (char_length(id) between 1 and 600),
  body jsonb not null check (octet_length(body::text) <= 16384),
  updated_at timestamptz not null,
  primary key (user_id, id)
);

comment on table public.photo_sources is '사용자 계정의 사진 폴더: 드라이브 폴더와 기기별 폴더.';
comment on column public.photo_sources.id is 'drive:<내 드라이브 안 경로(소문자)> 또는 dev:<기기 id>:<출처 id>.';
comment on column public.photo_sources.body is '앱의 AccountSource JSON (이름, 기기, ~ 로 줄인 경로, 드라이브 경로·폴더 id, 사진 수, 색인 시각).';
comment on column public.photo_sources.updated_at is '마지막으로 올린 시각.';

revoke all on public.photo_sources from anon, authenticated;
grant select, insert, update, delete on public.photo_sources to authenticated;

alter table public.photo_sources enable row level security;

create policy "photo_sources: select own" on public.photo_sources
  for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "photo_sources: insert own" on public.photo_sources
  for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "photo_sources: update own" on public.photo_sources
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "photo_sources: delete own" on public.photo_sources
  for delete to authenticated
  using ((select auth.uid()) = user_id);
