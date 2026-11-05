# Plan: 디자인 시안 적용 (따뜻한 회색, 노치 막대, 저장 팝업, 화면별 재구성)

## Summary
`design/` 의 시안(claude.ai 디자인 캔버스 v75, 2026-10-27~28 확정)을 앱에 단계별로 옮긴다. 값은 `design/README.md` 의 디자인 값을 따른다. 단계마다 ECC 순서(조사 → 시험 먼저 → 구현 → 리뷰 → 커밋)로 하고, 몇 단계씩 묶어 main 에 머지한다.

## 결정 (시안 반복에서 사용자 확인)

| # | 무엇 | 결정 |
|---|---|---|
| A1 | 바탕 | 글자 회색·실버와 같은 따뜻한 회색 7단계. 빨강은 채도 80% 아래 `#E85A47` |
| A2 | 고른 것 | 넓은 면은 빨간빛 바탕 + 왼쪽 4px 빨간 막대, 작은 칩은 `#B8331F`, 카드는 테두리 전체 |
| A3 | 화면 이동 | 하단 노치 막대. 맥은 가운데 560px 독(⌘1–5), 안드로이드는 폭을 나누고 아이콘 아래 이름 |
| A4 | 저장 알림 | 실버 판 + C1–C7 홈의 점 중 저장한 슬롯만 켜짐. 세트 저장·레시피 수정·가져오기·복원·실패 변형 |
| A5 | 로딩 | 다이얼 회전: 마크가 돌아 들어와 멈춘 뒤 C1–C7 점이 차례로 켜짐. 카메라 없으면 점이 천천히 돈다 |
| A6 | 레시피 | 목록은 찾기·태그·CAMERA 묶음·필름 계열 실버 판 묶음. 편집은 버전 기록 |
| A7 | 아이콘 | Phosphor Regular (`lib/design/app_icons.dart`) |
| A8 | 문구 | 화면을 설명하는 문장은 쓰지 않는다 |
| A9 | 아이콘 움직임 | Phosphor 하나만 쓴다. 움직임이 필요한 곳만 Flutter 의 회전·크기·투명도로 만든다(Lucide 움직이는 아이콘은 쓰지 않음, 2026-11-04) |

## 단계

| # | 단계 | 상태 | 주요 파일 | 시험 |
|---|---|---|---|---|
| 1 | 디자인 토큰 | 완료 `c165a74` | `lib/design/tokens.dart`, `app_theme.dart` | 대비 4.5:1(바탕·면·띄운 면), 칩·실버 판 대비, 빨강 채도 |
| 2 | 하단 노치 막대 | 완료 `4af48f8` | `lib/design/notch_nav_bar.dart`, `lib/ui/app_shell.dart` | 칸 배치·누르기·의미 정보·360 폭 72px·독 560px·큰 글자·제스처 막대, 셸 이동·단축키·배치 전환 |
| 3 | 저장 팝업 | 완료 `13d3ab0` | `lib/design/save_popup.dart`, `slots_page`, `apply_loadout_page`, `loadout_editor_page`, `recipe_editor_page` | 켜진 점·문구·자동 닫힘·화면 읽기·움직임 줄이기·실패와 다시 시도, 흐름별 팝업 |
| 4 | 다이얼 회전 로딩 | 완료 `bf92392` (카메라 막대의 작은 진행 표시는 그대로 둠) | `lib/design/dial_spin_loader.dart`, `slots_page`, `apply_loadout_page` | 읽는 동안 보임·끝나면 사라짐, 카메라 없음 대기 모드, 움직임 줄이기, 화면 읽기 문구 |
| 5 | 사용자 설정 화면 | 완료 `1b2254e` (WB 시프트 격자는 일반 다이얼로 둠) | `lib/ui/slots_page.dart`, 부품 `slot_column`·`dial_knob`·`knob_selector` 재사용 | 슬롯 고르기, 레시피로 바꾸기(드롭다운), 바뀐 값 실버, 저장·다시 읽기·복원, 휴대폰 위쪽 탭 |
| 6 | 세트 목록·편집·비교 | 완료 (편집 화면의 PHOTOS 띠는 9단계 사진과 함께) | `loadout_list_page`, `loadout_editor_page`, `apply_loadout_page` | 카드 머리 실버 판과 홈 점, 카메라 표시, 정렬, 편집 3열(FILM·WB·TONE), 비교 묶음 |
| 7 | 레시피 목록 분류·버전 | 완료: 버전 기록 `00083c3`, 목록 찾기·태그·CAMERA·필름 묶음 `f666529`, 편집 화면 VERSIONS·이전 버전 불러오기·`v{n+1} 저장`. 뺀 것: 목록·편집 나란히 배치, 필름 색 견본, 편집 머리의 바뀐 값 칩, 바뀐 것 없을 때 저장 막기, 편집 화면 FILM·WB·TONE 판 재배치 | `recipe_list_page`, `recipe_editor_page`, `lib/library/recipe_history.dart`(새, 로컬 파일) | 찾기·태그·묶음 접기, 저장마다 버전 추가, 이전 버전 불러오기 |
| 7d | 레시피 버전 원격 동기화 (2026-11-05 사용자 요청으로 추가) | 완료 (실제 Supabase 는 미확인) | `lib/sync/sync_service.dart`, `remote_library.dart`, `supabase/recipe-versions.sql`(새 표 `recipe_versions`, 더하기만) | 올리기·받기·건너뛰기, 버전 동기화 실패해도 보관함 동기화 성공, 합친 뒤 20개 |
| 8 | 가져오기 | 완료: 출처 카드 셋, 원본 판(C1–C7·사진·글자 줄), 가져올 값 판, OCR 줄과 값 서로 가리키기, 바로 저장(v1 팝업). 뺀 것: 끌어다 놓는 곳의 점선 테두리(실선) | `lib/ui/import_page.dart`, `import_parts.dart`, `value_groups.dart`(세트 편집과 같이 씀) | 출처 카드 셋, OCR 이미지 고르기 → 읽는 중 → 결과, 줄과 값 연결 |
| 8b | OCR 이미지 끌어다 놓기·붙여 넣기 (2026-11-05 사용자 요청으로 추가) | 완료 (실기기 미확인). `desktop_drop` 0.8.4(0.9 는 file_selector 와 cross_file 판이 맞지 않음)·`pasteboard` 0.6.0, 둘 다 Apache-2.0 | 가져오기 화면, `lib/import/file_pick.dart` | 이미지 파일 놓기, 클립보드 이미지 붙여 넣기 → OCR |
| 9 | 사진·사진 상세 | 완료: 거르기 실버 판·조건 칩 `a798d08`, 기록 달 판 `320d2f9`, 상세 SHOT·RECIPE·PLACE와 지도 높이 맞춤 `ce390d0`, 세트 편집 PHOTOS 판. 뺀 것: 사진 칸 위 레시피·장소 이름표, 지도 묶음 아래 사진 띠, 상세의 이전·다음, PHOTOS 의 큰 사진과 넘기기 | `photos_page`, `photo_detail_page`, `photo_map_view`, `place_log_list_view` | 실버 판 거르기, 상세의 레시피 이름·지도 높이 맞춤 |
| 10 | 공통 상태 | 완료: 위쪽 막대 여섯 상태 `7efbfa7`, 로그 접기 `40d7f22`, 복원 목록(때·이유·슬롯 점) `01d9516`, 삭제 확인·5초 되돌리기 `20e71c6`, RAW 크게 보기·SOURCES 판·빈 목록 `47c806c`. 뺀 것: 사진 읽기 멈추기(앱에 그 기능이 없음), 로그인 화면 재구성, 끌어다 놓는 곳의 점선 | `sync_bar`, `log_panel`, `photo_sources_panel`, 편집 화면 삭제, `raw_preview_page` | 상태 막대 여섯 상태, 로그 접기, 복원 전 백업, 삭제 되돌리기(5초), RAW 결과 크게 보기 |

머지 묶음: 1–3, 4–5, 6–7, 8–10.

## 단계마다 하는 일

1. 조사: 바꿀 화면의 지금 코드와 시험, 시안 보드(`design/canvas/*.dc.html`)를 읽는다
2. 시험 먼저: 시안의 동작을 시험으로 쓰고 실패를 확인한다
3. 구현: 시험을 통과시키고, 값은 `tokens.dart` 에서만 가져온다
4. 리뷰: flutter-reviewer 로 바뀐 파일을 리뷰하고 CRITICAL·HIGH 를 고친다
5. 확인: 아래 Validation, 커밋

## NOT Building
- 다크 지도 타일(OSM 밝은 타일 그대로)
- 앞 단계 비교안 보드(`NavOptions`, `Main` 등)

## Validation
```bash
cd Project/recipe-slot-manager
dart format --set-exit-if-changed lib test
flutter analyze
flutter test        # folder_reader "읽을 수 없는 하위 폴더" 1개는 root 로 도는 클라우드에서 main 도 실패
flutter run -d macos   # 실제 화면 확인 (클라우드에서는 못 함)
```

## Risks
| Risk | Mitigation |
|---|---|
| 클라우드에서 실제 화면(macOS·Android)을 볼 수 없다 | 위젯 시험과 임시 골든 렌더로 모양을 확인하고, PR 본문에 미확인으로 적는다 |
| 저장 팝업이 화면을 덮어 다음 조작 시험이 막힌다 | 팝업은 2–3초 뒤 닫히고, 시험은 시간을 흘려 닫은 뒤 이어간다 |
| 레시피 버전 파일이 커진다 | 레시피마다 최근 20개만 둔다 |
| 사용자 설정 재구성으로 원시 값 표(확인용)를 잃는다 | 표는 개발용 디자인 화면 쪽으로 옮겨 남긴다 |
