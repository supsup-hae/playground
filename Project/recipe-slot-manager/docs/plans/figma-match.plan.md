# Plan: 화면을 Figma 시안에 맞추기

## Summary
앱 화면을 Figma 파일 `e822HT1jJWk7yKyVgqPuto` 의 "화면 시안" 페이지에 맞춘다. 지금까지는 HTML 시안(`design/canvas/`)을 보고 옮겼고, `design-apply.plan.md` 에서 뺀 것(레시피 목록·편집 나란히, 편집 화면 FILM·WB·TONE 판, WB 시프트 격자)과 Figma 에서 새로 그린 휴대폰·태블릿 프레임이 앱에 없다.

비교는 `test/capture/`(올리지 않음)로 앱 화면을 PNG 로 찍어 Figma 프레임 화면과 나란히 본다. 값은 `design/README.md`·`lib/design/tokens.dart` 단계 안에서만 고른다.

## 단계

| # | 단계 | Figma 프레임 | 주요 파일 | 상태 |
|---|---|---|---|---|
| F1 | 공용 FILM·WB·TONE 판: FILM 은 Color/B&W 토글과 필름 격자, WB 는 모드 목록·FL 1–3·시프트 격자(가로 R, 세로 B)와 화살표, TONE 은 줄과 다이얼. 넓으면 WB·TONE 나란히 | 23:2, 28:2 | `lib/ui/settings_plates.dart`(새), `slot_editor.dart`, `slots_page.dart` | 완료 |
| F2 | 레시피 화면: 왼쪽 목록(찾기·태그·CAMERA·필름 묶음·새 레시피), 오른쪽 편집(vN·이름·필름, 바뀐 값, vN+1 저장, 판, VERSIONS). 좁으면 목록 → 편집 화면 | 28:2, 98:56719, 98:56954 | `recipe_list_page.dart`, `recipe_editor_page.dart` | 완료 |
| F3 | 사용자 설정 화면: 화면 제목(사용자 설정 X-T5)과 틀. 좁으면 C1–C7 목록 + 고른 슬롯 요약 카드 + 편집 화면 | 23:2, 98:55366, 98:55530, 98:58104 | `slots_page.dart` | |
| F4 | 나머지 화면 대조·수정: 세트 목록·편집·비교, 가져오기, RAW, 사진, 사진 상세, 로딩, 공통 상태, 셸 | 25:2–35:2, 50:2–56:2, 98:* | 화면별 | |

## 확인 방법
- 단계마다 화면 시험을 먼저 쓰고(RED), 구현 뒤 `flutter analyze`·`dart format`·`flutter test`.
- 캡처: `CAPTURE_DIR=<폴더> KR_FONT=<한글 ttf> flutter test test/capture --tags capture`.
- 실제 맥·안드로이드에서 본 모양은 확인하지 못한다(클라우드). PR 에 미확인으로 적는다.

## 바뀐 점
- 다이얼 끌기를 손가락 각도 대신 위아래 밀기로 바꿨다(위·오른쪽이 큰 값, 8px 한 칸). 각도 방식은 노브 왼쪽·오른쪽에서 반대로 돌고 가운데를 지나면 끝 값으로 튀었다(`0bfd614`).
- F1: 선택지(KnobSelector)를 Figma "Option"처럼 한 틀 안의 칸으로 바꾸고 줄마다 폭을 채운다. 세로 목록·같은 폭·끔 상태를 더했다. 판 줄 높이 40(휴대폰 44), 값은 줄 오른쪽 끝, `Color Chrome FX Blue` 는 판에서 `FX BLUE`. Figma 에 없는 SMOOTH SKIN 줄과 Color Temp 모드는 카메라 기능이라 남겼다.
- F2: 넓은 창(840 이상, 휴대폰 가로는 제외)은 목록 300 옆에 편집을 둔다. 처음에는 목록 첫 레시피를 고르고 고정한다(찾기·태그·카메라 읽기로 바뀌지 않음). 저장하지 않은 변경이 있으면 다른 레시피로 가기 전에 묻는다. 좁은 창은 목록 → 편집 화면("← 레시피 목록").
- F2: 편집은 Figma 처럼 머리(vN·이름·필름·태그, 바뀐 값 칩, 삭제, 저장) + FILM·WB·TONE 판 + VERSIONS. 값을 정하지 않은 칸은 "카메라 설정 유지", × 로 되돌린다. Figma 에 없는 것 중 기능이라 남긴 것: 태그 입력(머리의 `#태그`), 삭제 단추, 가져오기 단추(목록 아래), 사진 띠(PHOTOS 판), 사진에만 있는 설정("이름 없는 설정" 묶음).

