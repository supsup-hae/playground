# 레시피 앱 작업 규칙

`Project/recipe-slot-manager` 에서 일할 때 저장소 루트의 `AGENTS.md`(공통 규칙)와 함께 따른다. 이 파일의 경로는 이 폴더 기준이다.

- 프로젝트 허브(노션): https://app.notion.com/p/9e97b7b1fa0b4c4f911f022a3af701ca
- Figma 는 앱 아이콘(Figma Make), 화면 시안 원본과 디자인 변수를 맡는다. Claude 는 화면 시안(`design/`) 수정도 맡는다.

## 구조

| 경로 | 내용 |
|---|---|
| `.` | Flutter 앱 (Dart SDK ^3.13.5, macOS·Android) |
| `lib` | `camera`·`ptp`(카메라 연결), `recipe`·`library`·`import`, `photo`, `sync`(Supabase), `ui`, `design`(디자인 토큰·공용 부품), `util` |
| `docs` | `prd.md`, `photo-log.prd.md`, `plans/`, `decisions.md`(사람이 정할 것), `unverified.md`(실기기 확인), `analysis.md`, `bluetooth-research.md`, `release-signing.md`(서명 키·릴리스) |
| `design` | 시안을 만들고 브라우저에서 미리 보고 Figma 로 옮기는 도구(`tools/`), 디자인 값·Figma 프레임 링크(`README.md`). `canvas/` 는 2026-12-01 까지의 게시본 사본(기록) |

릴리스: `.github/workflows/recipe-slot-manager-release.yml`. main 에 앱 파일을 바꾼 PR 을 병합하면 `recipe-v*` 태그로 APK·DMG 가 나온다. 라벨 `recipe-release:minor`·`recipe-release:major`·`recipe-release:skip`. 자세한 것은 `docs/release-signing.md`.

## 검사

```bash
cd Project/recipe-slot-manager
flutter pub get
flutter analyze
dart format --set-exit-if-changed lib test tool
flutter test
```

`test/photo/folder_reader_test.dart` 의 "읽을 수 없는 하위 폴더…" 는 root 로 도는 클라우드 컨테이너에서 실패한다(main 에서도 같음, 원인 미확인). 그 밖의 실패는 고친다.

## 기록

실제 카메라·기기로 확인하지 못한 동작은 `docs/unverified.md` 의 분야별 절에, 사람이 골라야 진행할 것은 `docs/decisions.md` 에 남긴다. 확인·결정이 끝난 줄은 지운다.

## 지킬 것

- `supabase.json`, secret 키, service_role 키를 올리지 않는다. 앱에는 publishable key 만 쓴다.
- 사진 파일은 동기화하지 않는다. 색인과 기록만 올린다.
- 카메라 슬롯에 쓰기 전 백업 흐름을 깨지 않는다.
- 실기기에서 확인하지 않은 동작을 확인했다고 쓰지 않는다.
- 문서와 화면 문구는 쉬운 한국어로 쓴다. 화면을 설명하는 문장은 넣지 않는다.
- 새로 쓰는 코드 주석(문서 주석 `///` 포함)은 영어로 쓴다. 기존 한국어 주석은 그 줄을 고칠 때 영어로 바꾼다.
- 색·글자 크기·간격·반경·움직임은 `design/README.md` 의 단계 안에서만 고른다.

## 디자인

- 화면 시안 원본: Figma 디자인 https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto (Recipe Slot Manager — Screens) 의 "데스크톱 · 태블릿 화면"(`0:1`)·"모바일 화면"(`124:3631`) 페이지. 보드별 프레임 링크는 `design/README.md` 의 "보드" 표에 있다. 이슈·계획에는 프레임 링크(Copy link to selection, `node-id` 포함)를 붙인다.
- 디자인 값: Figma 변수 컬렉션 `Recipe Slot Manager` 는 `lib/design/tokens.dart` 와 이름이 같다. 한쪽을 바꾸면 다른 쪽도 맞춘다.
- 움직임·누르기 동작을 띄워 보는 시안은 claude.ai 게시본이 원본이다. 여러 안을 견주는 제안 시안은 게시본에만 그리고, 시안 HTML(`design/canvas/`)은 커밋하지 않는다(2026-12-01 부터, 그 전 파일은 기록으로 남김). 시안을 만드는 스크립트(`design/tools/`)는 커밋한다. 게시본이 지워졌으면 스크립트로 다시 만들거나 게시본을 읽어 온다. Figma 에는 사람이 고른(확정한) 디자인만 `design/README.md` 의 "Figma 로 옮기기"로 옮긴다.
- 앱 아이콘: https://www.figma.com/make/2Kaid9Ec8LFLvVLooHmgnU/Create-app-icon-design (Figma Make)
