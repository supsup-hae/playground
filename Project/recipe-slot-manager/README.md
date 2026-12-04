# Recipe Slot Manager

후지필름 X-T5의 사용자 설정 C1–C7을 USB(PTP)로 읽고 쓰는 본인용 앱이다. 레시피 보관함과 사진 기록도 함께 다룬다. macOS와 Android에서 돈다.

## 화면

| 탭 | 하는 일 |
|---|---|
| 레시피 | 레시피(필름 시뮬레이션과 값) 만들기·고치기. 눈금 값은 셔터 다이얼 같은 실버 노브를 돌려 고른다(색온도만 눈금자). 카메라 슬롯, 후지 JPEG 의 EXIF, 레시피 사진(OCR — 파일 고르기·끌어다 놓기·붙여 넣기)에서 가져오기. 레시피마다 그 레시피로 찍은 사진을 보이고, 보관함에 없는 설정으로 찍은 사진은 "이름 없는 설정" 에서 레시피로 저장 |
| 세트 | C1–C7에 넣을 레시피 7개 묶음. 슬롯은 C1 이 위인 세로 줄로 보인다. 카메라의 현재 슬롯과 비교한 뒤 한 번에 저장하고, 저장 전에 자동으로 백업한다 |
| 카메라 | 카메라의 사용자 설정 C1–C7을 읽고 슬롯 하나씩 쓰기, 백업에서 되돌리기 |
| 사진 | 지정한 폴더의 사진을 색인해 촬영 시각·장소·레시피·필름 시뮬레이션으로 찾기(목록·지도), 세트를 저장한 위치 기록 |

Supabase 설정이 있으면 로그인해 레시피·레시피 버전·세트·사진 색인·세트 저장 기록을 기기 사이에 동기화한다(사진 파일은 올리지 않는다). 사진·세트 저장 기록의 위치는 동기화 메뉴에서 켰을 때만 약 100m 로 반올림해 올리고, 끄면 이미 올라간 위치도 지운다. 없으면 기기에만 저장한다.

## 실행

Flutter(Dart SDK 3.13 이상)가 필요하다.

```bash
flutter pub get
flutter run -d macos
```

Android 는 `flutter run -d <기기 id>` 로 실행한다. 휴대폰 설치, 카메라를 꽂은 채 무선 디버깅으로 로그 받기는 `docs/android-install.md`.

카메라를 연결하기 전에 카메라 메뉴에서 `PC 연결 모드 → USB RAW 변환/백업 복원` 을 고른다. macOS 에서는 사진 앱과 이미지 캡처를 닫는다(카메라를 먼저 잡는다).

### Supabase 동기화 (선택)

1. Supabase 프로젝트의 SQL 편집기에서 `supabase/setup.sql`(레시피·세트), `supabase/photo-log.sql`(사진 색인·세트 저장 기록), `supabase/recipe-versions.sql`(레시피 버전), `supabase/photo-sources.sql`(계정의 사진 폴더 목록), `supabase/account-delete.sql`(앱의 계정 삭제), `supabase/row-limits.sql`(계정마다 행 수 상한)을 차례로 실행한다(테이블, 권한, RLS)
2. `supabase.example.json` 을 `supabase.json` 으로 복사하고 프로젝트 URL 과 publishable key 를 넣는다. 이 파일은 저장소에 올리지 않는다
3. `flutter run -d macos --dart-define-from-file=supabase.json`

secret 키나 service_role 키는 넣지 않는다.

### Google 로그인·드라이브 (선택)

1. Google Cloud 에서 OAuth 동의 화면과 클라이언트 id 를 만든다: 웹(Supabase 용), Android(패키지 이름과 서명 키 SHA-1). 휴대폰에서 드라이브 폴더를 읽으려면 `drive.readonly` 범위를 더한다
2. 웹 클라이언트의 "승인된 리디렉션 URI" 에 Supabase 의 Google 공급자 화면에 나오는 Callback URL(`https://<프로젝트>.supabase.co/auth/v1/callback`)을 넣는다. 빠지면 Google 이 `redirect_uri_mismatch` 를 낸다
3. Supabase 의 Authentication → Providers → Google 에 웹 클라이언트 id·비밀을 넣는다. Authentication → URL Configuration 의 Redirect URLs 에 `dev.supsuphae.recipeslotmanager://login-callback`(맥 로그인 창이 닫히며 앱으로 돌아오는 주소)을 더한다. 빠지면 Site URL(`localhost:3000`)로 가 버린다
4. 계정 잇기(계정 메뉴의 "Google 계정 잇기"): Supabase 프로젝트의 수동 계정 잇기(manual linking, 설정 이름 `GOTRUE_SECURITY_MANUAL_LINKING_ENABLED`)를 켠다. 대시보드에서 어느 화면인지는 아직 확인하지 않았다. 꺼져 있으면 잇기를 누를 때 "서버에서 계정 잇기가 꺼져 있습니다" 가 뜬다. Google 계정의 "비밀번호 만들기" 는 비밀번호 재설정 메일(코드 `{{ .Token }}`)을 쓴다
5. `supabase.json` 에 `"GOOGLE_SERVER_CLIENT_ID": "<웹 클라이언트 id>"` 를 더하고 `--dart-define-from-file=supabase.json` 으로 실행한다(값을 바꾸면 다시 실행). 비어 있으면 Google 단추와 휴대폰 드라이브 읽기가 숨는다

맥은 드라이브를 Google Drive 데스크톱 앱 폴더(`~/Library/CloudStorage/GoogleDrive-…`)로 읽으므로 API 권한이 필요 없다.

## 검사

```bash
flutter analyze
dart format --set-exit-if-changed lib test tool
flutter test
```

## 문서

| 문서 | 내용 |
|---|---|
| `docs/prd.md` | 슬롯 관리 요구사항과 단계 |
| `docs/photo-log.prd.md` | 사진 기록 요구사항과 단계 |
| `docs/plans/` | 단계별 구현 계획과 구현 중 바뀐 점 |
| `docs/unverified.md` | 실제 카메라·기기로 아직 확인하지 못한 항목 |
| `docs/android-install.md` | Android 휴대폰 설치, 무선 디버깅, 로그 명령 |
| `docs/analysis.md` | 참고한 앱(Community for Fuji) 분석, X-T5 슬롯 프로토콜 |
| `docs/bluetooth-research.md` | 블루투스로 슬롯을 쓸 수 있는지 조사, 실기기 관찰 절차 |
| `design/` | 화면 시안 원본, 디자인 값, 시안을 브라우저에서 미리 보는 도구 |
