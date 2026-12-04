-- 계정 삭제 (decisions D1). 앱의 계정 메뉴 "계정 삭제"가 부른다.
-- auth.users 행을 지우면 이 계정의 모든 표(레시피, 세트, 버전, 사진 색인, 세트 기록, 사진 출처)가
-- on delete cascade 로 함께 지워진다. 로그아웃은 서버 자료를 건드리지 않는다.

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

comment on function public.delete_my_account() is '로그인한 계정과 그 계정의 서버 자료를 모두 지운다.';

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
