# 크리스마스 트리 이관과 검수

- [x] 기존 앱과 분리해 `Project/winter-atelier`에 최신 Supabase 검수판을 추가한다.
- [x] 지정된 새 Supabase `winter-atelier` (`yfyomfiamzzdsldgoizx`)에 001 기본 스키마와 002 보관 정리 작업을 적용한다.
- [x] 실제 DB에서 롤백 테스트로 편지 권한·한도·재시도·마감 후 내보내기·삭제를 확인한다. 트리와 편지 레코드가 남지 않았고 공개 역할의 RPC 실행은 차단되어 있다.
- [ ] Vercel에 가져올 때 Root Directory를 `Project/winter-atelier`로 지정한다. 운영 배포 전에 고정 검수 주소와 필요한 환경변수를 등록한다.
- [ ] 로그인용 테스트 계정과 Auth URL을 설정하고 Vercel 검수 주소에서 실제 흐름을 확인한다. 별도 세션의 QR, 로그인·상영·모바일 테스트를 진행한다.

DB는 지정 프로젝트에만 설정했으며 기존 Supabase 프로젝트와 SQLite 데이터는 건드리지 않았다. 정리 작업 예약은 확인했지만 실시간 예약 실행 여부와 Vercel에서의 호출은 아직 검수하지 않았다. 키와 비밀번호는 Git이나 PR에 올리지 않는다. 필요한 값과 실행 순서는 `시작하기.txt`를 본다.
