# 디자인 시안

Recipe Slot Manager 화면 시안과, 시안을 브라우저에서 열어 스크린숏·검사하고 Figma 로 옮기는 도구.

- **원본: Figma 디자인 파일** [Recipe Slot Manager — Screens](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto) 의 "데스크톱 · 태블릿 화면"(`0:1`)·"모바일 화면"(`124:3631`) 페이지. 정지 화면과 디자인 값은 이 파일을 따른다. 이슈·계획에는 프레임 링크(Copy link to selection, `node-id` 포함)를 붙인다.
- 시안의 원본은 claude.ai 게시본(https://claude.ai/artifact/5JZhbKgERSkmZuAP45suk4)이다. `canvas/` 는 2026-12-01 까지 게시본과 맞춰 둔 사본이고, 그 뒤로는 커밋하지 않는다(게시본에만 올림). 시안을 만드는 스크립트(`tools/*.py`)는 커밋한다. 스크립트는 출력 폴더를 받아(예: `python3 tools/motion_final.py <게시본 작업 폴더>`) 그곳에 보드를 만들고, 그 파일을 게시본에 올린다. `canvas/` 에는 쓰지 않는다. 게시본의 화면은 Figma 로 옮긴 2026-10-30 시점과 같고, 이후 Figma 에서 바꾼 화면은 여기 반영되지 않는다.

## 폴더

| 경로 | 내용 |
|---|---|
| `canvas/canvas.json` | 캔버스 배치(보드 위치·크기·제목) |
| `canvas/*.dc.html` | 화면 하나가 보드 하나. `x-dc` 템플릿 + `DCLogic` 클래스 |
| `tools/shim.js` | 캔버스 런타임(`support.js`) 대신 쓰는 최소 구현. `sc-for`·`sc-if`·`{{}}`·`setState`. 게시본처럼 `{{}}` 는 점 경로만 받고, 식이면 오류를 낸다(2026-11-27) |
| `tools/click.js` | 화면 하나를 브라우저에서 열어 차례로 누른 뒤 스크린숏 |
| `tools/shoot.js` | 여러 폭으로 스크린숏, 상태 지정 가능 |
| `tools/probe.js` | 열린 화면에서 JS 식 하나를 계산해 출력 |
| `tools/audit.js` | 1280·390 폭에서 글자 대비, 누르는 영역, 이름 없는 버튼, 애니메이션 목록을 JSON 으로 |
| `tools/export_static.js` | 보드를 움직임이 끝난 모습의 정적 HTML 로 저장(Figma 로 옮길 때) |
| `tools/film_boards.py`·`film_studio.py`·`film_phone.py` | 필름 통 보드(`FilmLetters`·`FilmColors`·`FilmSelect`, `FilmStudio`, `FilmPhone`)를 만든다. `python3 tools/film_studio.py canvas` 처럼 실행 |
| `tools/motion_gaps.py` | 움직임 빈 곳·WB 판 높이·팝업 움직임 보드(`MotionWait`·`MotionSignIn`·`MotionRest`·`WbFit`·`PopupMotion`)를 만든다. `python3 tools/motion_gaps.py canvas` |
| `tools/motion_lens.py` | 움직임 2차 보드(`MotionAudit`·`WaitLens`·`SignInLens`·`RestLens`): 스킬 기준 전역 검수와 EMIL·JAKUB·JHEY 관점별 시안. `python3 tools/motion_lens.py canvas` |
| `tools/motion_final.py` | 움직임 확정안 보드(`FinalWait`·`FinalSignIn`·`FinalRest`·`FinalPopup`·`FinalWb`). `python3 tools/motion_final.py canvas` |
| `tools/google_handoff.py` | Google 로그인 진행·로그아웃 보드(`GoogleHandoff`). `python3 tools/google_handoff.py <게시본 작업 폴더> [<공식 G svg>]`. 공식 G 는 Google 의 `signin-assets.zip` 안 Dark·Show text=No·Square svg 를 넘긴다(저장소에 두지 않음) |
| `tools/account_link.py` | 계정 잇기 보드(`AccountLink`): 계정 메뉴 세 상태, LINK·PASSWORD 창, 연결 끊기 물음. `python3 tools/account_link.py <게시본 작업 폴더> [<공식 G svg>]` |
| `tools/wide_choices.py` | 정할 것 A1–A4 보드(`WideChoices`): 넓은 창 배치·값 판 폭·카메라 탭 카드·탭 아이콘 채움을 지금 앱 캡처와 안으로 나란히. `python3 tools/wide_choices.py <게시본 작업 폴더> <캡처 폴더(test/capture 의 1440×900)> <탭 아이콘 윤곽 json>` |
| `tools/wide_refine.py` | 정할 것 A 를 답에 맞춰 다듬은 보드(`WideRefine`): 카메라 탭 한 줄 머리 + 슬롯 카드 + 점 줄과 왼쪽 아래 "C1–C7 전체" 칸, 점 움직임(고르기·저장 전·쓰는 중·다 씀, 실제 속도), 세트 선반 + 넓게 펼친 카드. `wide_choices.py` 의 그리기 함수를 같이 쓴다. `python3 tools/wide_refine.py <게시본 작업 폴더>` |
| `tools/wide_figma.py` | 정한 넓은 창 A1–A4 화면 넷(카메라·세트 펼친 카드·사진 곁 칸 360·세트 편집 값 판 520, 1440×900, 고른 탭 채운 아이콘)을 Figma 로 옮길 `WideFigma.dc.html` 로 만든다. 탭 아이콘은 `assets/fonts` 의 Phosphor 글꼴에서 잘라 쓰므로 fontTools 가 필요하다(`pip install fonttools`). `python3 tools/wide_figma.py <폴더>` 뒤 `node tools/export_static.js <폴더> <출력> 1440 WideFigma.dc.html` |
| `tools/pending_choices.py` | 남은 결정 보드(`PendMotion` B2 이어지는 전환·`PendLabels` C3 판 제목 글씨·`PendParts` C4 레시피 고르기 칸·`PendSpacing` E1 간격 32). `--index` 를 주면 게시본 `canvas.json` 에 "⓪ 남은 결정" 페이지와 보드·메모를 더한다. `python3 tools/pending_choices.py <게시본 작업 폴더> --index` |
| `tools/ux_next.py` | 다음 UI/UX 제안 보드(`UxWide` N1 세트 비교 배치·N2 빈 사진 판·N3 가져오기 읽기 전, `UxDetail` N4 못 읽은 값·N5 빈 목록 칸·N6 세트 카드 "—"). 지금 모습은 캡처를 잘라 `ux/` 에 둔다. `--index` 를 주면 "⓪ 다음 UI/UX 제안" 페이지와 보드·메모를 더하고 그 페이지로 연다. `python3 tools/ux_next.py <게시본 작업 폴더>/project <캡처 폴더> --index` |
| `tools/bluetooth_motion.py` | 블루투스 백업 움직임 보드(`BtMotion`): T2 안 A 를 [받기]부터 닫기까지 재생. 상황(처음·두 번째부터·바쁨·못 찾음), 속도, 받는 중(A 빛 흐름·B 필름 감기)·단계 사이(A 연결선·B 체크만) 안을 고르고, 순간별 시간·곡선을 함께 보인다. `bt/` 캡처를 쓴다. `--index` 를 주면 블루투스 페이지 맨 앞에 두고 나머지 보드를 옮긴다. `python3 tools/bluetooth_motion.py <게시본 작업 폴더>/project --index` |
| `tools/bluetooth_flow.py` | 블루투스 백업 화면 제안 보드(`BtEntry` T1 입구·T2 진행(눌러 보기), `BtEnd` T3 페어링·T4 끝남과 실패별 단추). 지금 모습은 휴대폰 캡처(`camera bluetooth*`, 412×900)를 잘라 `bt/` 에 둔다. `--index` 를 주면 "⓪ 블루투스 백업 화면 제안" 페이지와 보드·메모를 더하고 그 페이지로 연다. `python3 tools/bluetooth_flow.py <게시본 작업 폴더>/project <캡처 폴더> --index` |
| `tools/recipe_view.py`·`drive_sync.py` | 레시피 넓은 창 보드(`RecipeView`), 드라이브 사진 폴더 보드(`DriveSync`). `python3 tools/drive_sync.py <게시본 작업 폴더>` |
| `tools/figma_componentize.js` | Figma 화면 프레임의 되풀이되는 칸을 디자인 시스템 부품 인스턴스로 바꾸는 `use_figma` 코드 |
| `icons/phosphor/` | 시안에 쓴 Phosphor 아이콘 SVG (MIT, `LICENSE.txt`) |

## 보드

| 파일 | 화면 | Figma |
|---|---|---|
| `SlotsScreen` | 사용자 설정 (C1–C7 읽기·쓰기, 레시피로 바꾸기) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=23-2) |
| `ApplyScreen` | 세트 비교·저장. 2026-11-27 Figma 는 R2-E 한 판으로 바꿈(보드는 옛 배치 기록) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=25-2) |
| `LoadoutListScreen` | 세트 목록 (옛 카드 모양. 앱은 2026-11-27 필름 통 선반·줄로 바뀜: `FilmStudio`·`FilmPhone`. Figma 프레임도 아직 옛 모양) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=26-2) |
| `LoadoutScreen` | 세트 편집 (사진 띠 포함) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=27-2) |
| `RecipeScreen` | 레시피 목록(찾기·태그·필름 묶음)과 편집, 버전 기록 | [모바일 펼쳐 보기](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=209-4182) (2026-12-04) · [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=28-2) · [대표 색 고르기 P1](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=191-1796) · [보기 V1·H1](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=201-1977) · [수정 중 V1](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=201-2795) · [닫힌 묶음 표시 H1](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=201-3446) (2026-12-02) |
| `ImportScreen` | 레시피 가져오기 (카메라·EXIF·OCR, OCR 은 이미지 고르기 → 읽는 중 → 결과). 2026-11-27 Figma `52:2`·`53:2` 는 R4-B 큰 미리보기 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=29-2) |
| `RawScreen` | RAW 미리보기 A·B 현상, 결과 크게 보기. 2026-11-21 기능 삭제, 기록으로 남김 | Figma 프레임은 2026-11-23 지움 |
| `PhotosScreen` | 사진 목록·지도·기록 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=31-2) |
| `PhotoDetailScreen` | 사진 상세. 2026-11-27 Figma 는 R5-E 사진 + 아래 한 줄(보드는 옛 배치 기록) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=32-2) |
| `LoadingScreen` | 초기 로딩 (다이얼 회전 채택) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=33-2) |
| `NavFinal` | 하단 노치 막대 (맥 560px 독, 안드로이드 아이콘 아래 이름) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=34-2) |
| `SystemScreens` | 출처, 로그인, 상태 막대, 로그, 복원, 빈 목록·실패(2026-11-27 Figma 는 R3 가운데 + 빨간 빗금), 삭제·되돌리기 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=35-2) |
| `ButtonsScreen` | 단추와 뒤로 가기: 뒤로 가기 A안(2026-11-17 정함), 단추 일곱 가지와 상태, 누를 때의 움직임, 촬영 단추의 저장 중 (`docs/plans/buttons.plan.md`). 게시본에는 2026-11-17 에 더했다 | Figma 보드는 2026-12-02 지움(보드 모양은 게시본에만) · [Back Tile](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=141-2536) |
| (Figma 디자인 시스템) | 아이콘 부품 `Icon/*` 23개와 `Icon Button` | [아이콘](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=144-2529) · [Icon Button](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=144-2619) |
| `InteractionScreen` | 인터랙션 개편: Emil Kowalski·impeccable·taste-skill 기준 검토, 상태 아이콘 컨트롤(카메라 연결·동기화·다시 읽기), 아이콘 단추, 움직임 정리, 앱 휴대폰 화면 (`docs/plans/interaction-redesign.plan.md`). 게시본에는 2026-11-18 에 더했다 | 보드는 옮기지 않음. 화면 단추는 아이콘 부품으로 교체함 |
| `CameraScreen` | 카메라 탭(전 C1–C7) 화면: 지금 · A안 다이얼 · B안 슬롯 카드 · B안 슬롯 열기(저장 전). B안 채택(2026-11-19), 앱의 휴대폰 화면에 반영. 바뀐 값 칩은 없애고 "현재 카메라 설정: (원래 이름)" 한 줄로 | [모바일 목록](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=98-55366) · [모바일 편집](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=98-55530) · [모바일 ⋯ 메뉴](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=151-4035) · [모바일 레시피 넣음](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=151-3928) · [데스크톱](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=23-2) · [Slot Card](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=146-2749) · [Value Chip](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=146-2638) |
| `WaitScreen` | 카메라 연결 대기 화면: 기존 대기 화면의 문제점과 개선안(A안 확인 순서 · B안 빈 슬롯 · B안 "연결이 안 될 때" 펼침). B안 채택, 안내는 회색 흐린 글(2026-11-19), 앱에 반영(`lib/ui/waiting_slots.dart`). 2026-12-04 넓은 배치(왼쪽 빈 C1–C7, 오른쪽 안내·빈 판)와 연결 실패 카드를 앱 캡처를 보고 Figma 에 그림 | [연결 실패](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=209-2775) · [모바일 연결 실패](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=209-4134) · [모바일 펼침](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=147-3911) · [모바일 접힘](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=151-4084) · [데스크톱](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=55-2) · [Blank Slot Card](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=146-2862) |
| `WideLayout` | 넓은 창(1440×900) 배치 제안: 공통 규칙 여섯 가지(머리 한 줄, 기록 줄 접기, 폭 단계, 칸 폭, 판은 내용 높이, 빈 상태는 자리를 채움)와 레시피·세트·카메라·연결 안 됨·사진·세트 편집 구조도(RAW 는 2026-11-21 기능 삭제로 뺌). 화면마다 지금 캡처(`shots/wide-*.png`)와 칸 밖 바탕 비율. 2026-11-21 제안 | Figma 보드는 2026-12-02 지움(보드 모양은 게시본에만) |
| `MotionSystem` | 움직임 체계: 몸체(카메라 막대·화면 머리·하단 막대)는 서 있고 글자만 굴러 바뀜. 탭은 다이얼 회전(유지), 같은 목록의 이웃(사진 이전·다음)은 필름 감기, 상세는 누른 카드가 커지는 초점 당기기, 메뉴·확인은 덮개, 상태 움직임. 시간 200·300·440, 곡선 ease 하나 (`docs/plans/motion-system.plan.md`). 2026-11-21 제안, 같은 날 앱에 적용 | Figma 보드는 2026-12-02 지움(보드 모양은 게시본에만) |
| `SharedParts` | 공통 요소 제안: 확인 팝업·빈 화면·알림·아래 판·판 머리 끝 단추를 저장 팝업의 재료(올린 면, 반경 16, 짙은 그림자, 실버 판 머리)로 맞춘다. 줄마다 A 는 앱에 적용된 안, B·C 는 고를 안. 규칙: 떠 있는 것은 가운데 또는 아래 끝, 안의 단추는 감싼 머리보다 크지 않음, 머리 끝 아이콘은 오른쪽 여백선. 2026-11-24 제안 | Figma 에서 지움(2026-11-27, 고른 안은 화면 프레임에) |
| `WideOptions` | 넓은 창 정할 것 세 가지의 비교: 1 연결 안 됨 화면(A 지금, B 연결된 화면과 같은 두 칸, C 가운데 연결 판, D 마지막으로 읽은 값), 2 넓은 창 값 판(A 세 판 한 줄, B FILM 위·TONE|WB 아래, C 두 기둥, D WB 가로 한 줄), 3 화면 구조(A 세 칸, B 두 칸+1600 이상 곁 칸, C 서랍, D 지금+최대 폭). 권장 1-B·2-B·3-B. 2026-11-24 | Figma 보드는 2026-12-02 지움(보드 모양은 게시본에만) |
| `WideRest` | 나머지 화면의 넓은 창 배치 비교(1-B·2-B·3-B 반영 뒤에도 빈 곳이 남은 다섯 화면): 세트 목록(A 지금, B 목록·고른 세트, C·D 카세트 요청안: 이름과 C1–C7 점만 보이는 작은 상자, 누르면 그 자리에서 커져 슬롯별 레시피를 고침), 세트 비교(B 값 판 전체 + 바뀐 줄 강조 권장), 사진(빈 상태 B 가운데 시작 판, 사진 있음 C 1600 이상 고른 사진 칸), 가져오기(B 큰 미리보기 + 2-B 값 판), 사진 상세(B 세로 사진이면 곁 칸을 넓게). 2026-11-24 | Figma 에서 지움(2026-11-27, 고른 안은 화면 프레임에) |
| `RecipeEditOptions` | 레시피 편집 시트 정리안 다섯 가지(바꾼 값 줄 실버는 유지): 1 값 줄 한 기둥 + 고정 조절 칸(권장), 2 판마다 같은 틀로 정렬만, 3 가운데 한 기둥 + 줄 아래 펼침, 4 조작반(조절기 늘 펼침, 다이얼 여섯 개 한 줄), 5 값 카드 격자 + 아래 조절 띠. 2026-11-24 | Figma 에서 지움(2026-11-27, 고른 안은 화면 프레임에) |
| `ReviewRound2` | 2차 검토(1차 답을 받아 다시 그린 안): R1 카세트 E 테이프·F 선반·G 홈 줄, R2 세트 비교 E 한 판·F 두 줄·G 칸 띠(레시피 바뀜만), R3 빈 상태 E 왼쪽 위·F 넓은 창 가운데, R5 사진 상세 E 아래 한 줄·F 사진 위 한 줄·G 얇은 곁 칸, E 레시피 편집 E6 다이얼 줄 높이에 맞춤·E7 가로 눈금자·E8 줄 안 −/+. 2026-11-25, 게시본에만 | — |
| `ReviewRound3` | 3차 검토(2차 답: R2-E·R3 가운데+없음 아이콘·R5-E 확정): R1 세트를 무엇에 빗댈까 H 필름 통·I 7컷 필름 띠·J 모드 다이얼·K 색 띠 카드, E6 다이얼 좌우 빈 곳 a 판 폭 나눔·b 다이얼 옆 값 읽기·c 값 줄 두 단, R3 확정 미리보기. 2026-11-25, 게시본에만 | — |
| `ReviewRound4` | 4차 검토(R1-H 필름 통 확정 뒤 다듬기): 실제 필름 통에서 가져온 요소 여섯 가지(출처 표시), 레시피 대표 색 C1–C7 그라데이션 통, 넓은 창 일곱 컷 한 줄, 휴대폰 펼치기 M1 세로로 풀림·M2 밀착 인화·M3 가로 감기 + 컷 막대, 대표 색 12색 팔레트. 2026-11-25, 게시본에만 | — |
| `ReviewRound5` | 5차 검토(4차 답: 김밥처럼 보임·결이 다름): 필름 통을 앱 재질로 다시(검은 몸체·실버 뚜껑과 라벨·점 줄, C1–C7 색은 라벨 아래 띠에만), 넓은 창 선반 + 지금 세트 카드, 휴대폰 작은 세운 통 줄, 대표 색 고르기 P1 색 고르기 판·P2 다이얼 + 격자. 2026-11-25, 게시본에만 | — |
| `ReviewRound6` | 6차 검토(5차 답: P1·M1·E6-a 확정): 필름 통을 원통 하나에 인쇄한 모양으로 다시(타원 실버 뚜껑, 검은 금속 몸체, 세트 이름·찬 슬롯 수·C1–C7 색 띠·DX 일곱 칸, 빛 막이와 필름 끝, 바닥 그림자), 넓은 창 선반 + 세트 카드, 휴대폰 M1, 크기별 200·150·96·34. 2026-11-25, 게시본에만 | — |
| `ReviewRound7` | 7차 검토(6차 답: 너무 사실적): 필름 통 그림체 S1 평면 실루엣·S2 선 아이콘·S3 2.5D 면 나눔·S4 위에서 본 링, 각각 고른 통 150·선반 76·휴대폰 줄 30. 2026-11-27, 게시본에만 | — |
| `FilmStudio` | 필름 통 S1 스튜디오: 글자 T1–T4·색 C1–C4·고를 때 A1–A5 를 바꾸고 통이나 휴대폰 줄을 눌러 움직임을 한 번씩 재생. `tools/film_studio.py` 로 만든다. 2026-11-27, 게시본 ⓪ 페이지에만 | — |
| `FilmPhone` | 필름 통 휴대폰에서 세트 열기 P1 지금 앱·P2 눌림+차례로·P3 필름 당김·P4 통이 머리로·P5 아래 판. 휴대폰 안의 줄을 눌러 재생. `tools/film_phone.py` 로 만든다. 2026-11-27, 게시본 ⓪ 페이지에만 | — |
| `FilmDetail` | 넓은 창에서 고른 세트 보기 D1 선반 아래로 펼침·D2 통에서 옆으로 풀림·D3 같은 틀 두 칸·D4 위 띠 + 아래 상세. 팝업 없이 휴대폰과 같은 움직임. `tools/film_detail.py` 로 만든다. 2026-11-27, 게시본 ⓪ 페이지에만 | — |
| `FilmLetters` | 필름 통 S1 글자 각인 후보 T1 숫자만·T2 세로쓰기 이름·T3 실버 라벨 띠·T4 음각. 2026-11-27, 게시본 ⓪ 페이지에만 | — |
| `FilmColors` | 필름 통 S1 색 후보 C1 일곱 칸에만·C2 몸체 어두운 톤·C3 뚜껑만 색·C4 세로 일곱 줄, 레시피 색 톤 단계와 대비 계산값. 2026-11-27, 게시본 ⓪ 페이지에만 | — |
| `FilmSelect` | 필름 통 S1 고를 때 후보 A1 들어 올림·A2 뚜껑 점등·A3 필름 당김·A4 휴대폰 펼침, 시간·곡선은 AppMotion 값. 2026-11-27, 게시본 ⓪ 페이지에만 | — |
| `MotionWait` | 연결 대기 C1–C7 움직임 W1 지금 앱·W2 훑는 빛·W3 차례로 떠오름·W4 케이블 선·W5 다이얼 눈금, "카메라 꽂아 보기"로 채워지는 순간까지. 2026-11-29, 게시본 ⓪ 움직임 페이지에만(`docs/plans/motion-gaps.plan.md`) | — |
| `MotionSignIn` | 로그인 팝업 움직임 L1 지금 앱·L2 차례로 + 완료 표시·L3 휴대폰 아래 판·L4 마크 눈금 맞춤, 결과(성공·틀린 비밀번호) 골라 재생. 2026-11-29, 게시본에만 | — |
| `MotionRest` | 나머지 움직임 빈 곳 여섯(앱 시작, 읽기 끝 슬롯 카드, 사진 칸, 빈 상태, 연결 실패, 레시피 사진 띠) A 지금·B 후보와 전수조사 표. 2026-11-29, 게시본에만 | — |
| `WbFit` | 레시피 편집 WB 판을 TONE 높이에 맞춤 B0 지금·B1 높이 맞춤 + 십자 단추·B2 높이 맞춤 + 격자 줄임, 색온도 칸 자리. 2026-11-29, 게시본에만 | — |
| `PopupMotion` | 팝업 움직임 지금 앱 / 새 안(emilkowalski/skills 기준): 확인 창·메뉴·아래 판·저장 팝업·슬롯 고르기·로그인, 4배 느리게 보기, 팝업별 비교와 규칙. 2026-12-01, 게시본 ⓪ 움직임 페이지에만 | — |
| `MotionAudit` | 움직임 전역 검수(2차): 앱의 움직임과 빈 곳 20곳을 유지·고침·줄임·더함으로 판정, 근거, 넣지 않을 곳 5곳, Reveal 간격·탭 막대 되튐 전후 재생. 2026-12-01, 게시본 ⓪ 움직임 2차 페이지에만 | — |
| `WaitLens` | 연결 대기 2차: N0 지금, E1 조용한 신호, J1 은은한 빛, J2 차례로 밝아짐, H1 케이블 신호, H2 필름 계수기. 카메라 꽂아 보기·4배 느리게. 2026-12-01, 게시본에만 | — |
| `SignInLens` | 로그인 팝업 2차: N0 지금, E1 최소, J1 흐림으로 또렷하게, J2 단추가 변함, H1 마크 눈금, M1 휴대폰 아래 판. 결과 골라 재생. 2026-12-01, 게시본에만 | — |
| `RestLens` | 나머지 빈 곳 2차: 앱 시작·슬롯 카드·사진 칸·빈 상태·연결 실패·사진 띠 × EMIL·JAKUB·JHEY. 2026-12-01, 게시본에만 | — |
| `SignUp` | 회원가입(V1 창): U1 같은 창에서 바꿈, U2 단계로 나눔, 가입 결과(확인 메일·이미 가입·짧은 비밀번호) 골라 재생, 지금 앱의 문제와 바꾸는 것. 2026-12-01, 게시본 ⓪ 확정안 페이지 | [모바일 회원가입 U1](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=194-2015) (2026-12-02, 화면만) |
| `SignInViewfinder` | 로그인 창 다시 구성: V2 상판 + 뷰파인더, V1 창 전체가 뷰파인더, V3 카메라 메뉴. 움직임 W1 + W3. 2026-12-01, 게시본 ⓪ 확정안 페이지 | [모바일 로그인 V1](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=193-2014) (2026-12-02, 화면만) |
| `WindowCamera` | 로그인 팝업에서 로고를 빼고 창 전체를 카메라로: W1 뷰파인더와 셔터, W2 셔터막, W3 뷰파인더 켜짐과 촬영, W4 필름 한 칸. 머리의 기록등. 2026-12-01, 게시본 ⓪ 확정안 페이지 | — |
| `CameraSignIn` | 로그인 팝업 로고를 카메라 동작으로: A1 노출계·A2 AF 초점·A3 조리개·A4 기록등과 셔터, 결과 골라 재생. 2026-12-01, 게시본 ⓪ 확정안 페이지 | — |
| `LogoMotion` | 로그인 H1 을 실제 로고로(돌아 들어옴, 점이 슬롯을 따라 움직임, 결과), 로그인이 일어나는 길, 앱 안 로고 움직임 정리와 BrandSpinner 바꿈 제안. 2026-12-01, 게시본 ⓪ 확정안 페이지 | — |
| `BootLogo` | 시작 화면 → 첫 화면에서 실제 로고(일자 슬롯·점 일곱 개)를 잇는 세 안 K1 날아가 작아짐(점 하나 판으로)·K2 슬롯이 제목을 끌어냄·K3 제자리에서 흐려짐. 2026-12-01, 게시본 ⓪ 확정안 페이지 | — |
| `FinalWait`·`FinalSignIn`·`FinalRest`·`FinalPopup`·`FinalWb` | 움직임 확정안(2026-12-01): 연결 대기 J1+J2, 로그인 V1·회원가입 U1, 앱 시작 K1·사진 띠 H·나머지 JAKUB, 팝업 지금 유지, WB B1(맥 격자 직접·휴대폰 축 단추). 게시본 ⓪ 확정안 페이지에만, 2026-12-01 앱 반영 | WB B1 화면만: [넓은 창 TONE·WB 판](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=198-3364) · [모바일 WB 판](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=195-2133) (2026-12-02). FinalSignIn 은 V1 이전의 H1 이라 옮기지 않음, 로그인·가입은 위 두 줄 |
| `DriveSync` | 드라이브 사진 폴더·Google 로그인·로그인 뒤 다시 연결: 장면 로그인·사진 출처·드라이브 폴더 고르기·새 맥에서 로그인한 뒤, 읽는 방법 D1–D3·Google 단추 자리 L1–L2·다시 연결 R1–R3(`docs/plans/drive-sync.plan.md`). 2026-12-02, 게시본 ⓪ 드라이브 페이지에만 | — |
| `GoogleHandoff` | Google 로그인 진행 표시 G1 두 고리와 점(이전 앱)·G2 초점 틀이 옮겨 감·G3 창 모서리만·G4 마크가 다녀옴·G5 Google 마크 하나가 흐렸다가 로그인되며 초점이 맞음(G2 의견 반영), 로그아웃 자리 O1 로그아웃 아이콘(이전 앱)·O2 계정 아이콘 → 메뉴·O3 동기화 메뉴 안. 맥 창과 휴대폰에서 같은 흐름(맥 시스템 로그인 창, 휴대폰 계정 고르기 판)을 함께 재생. G5·O2 로 정해 2026-12-03 앱 반영(Google 마크는 Phosphor 선 아이콘). 이어서 Google 규정에 맞춘 단추 B0 선 G·B1 공식 어두운 단추, G5 가운데 마크 M1 Google G·M2 계정·M3 앱 마크를 견줌. B1·M2 로 정해 2026-12-03 앱 반영. 게시본 ⓪ Google 페이지에만 | — |
| `AccountLink` | 계정 잇기(2026-12-03 앱 반영): 계정 메뉴 이메일만·Google 만·둘 다, 이메일 계정에 Google 잇기 LINK 창(준비·Google 에서 로그인 중·이어짐·다른 계정의 Google), Google 계정에 비밀번호 만들기 PASSWORD 창(메일 보내기·코드와 새 비밀번호), Google 연결 끊기 물음. 앱 모습 그대로, 게시본 ⓪ Google 페이지에만 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=220-2538) (2026-12-04, 앱 모습만) |
| `WideChoices` | 정할 것 A(2026-12-03, `docs/decisions.md`): A1 위쪽 한 줄·세트 화면 두 안·사진 고른 사진 칸, A2 세트 편집 값 판 520 과 사진 판, A3 맥 카메라 탭 슬롯 카드, A4 고른 탭 채운 아이콘. 게시본 ⓪ 정할 것 A 페이지에만 | — |
| `WideRefine` | 정할 것 A 다듬은 안(2026-12-03): 카메라 탭 한 줄 머리·슬롯 카드·점 줄·왼쪽 아래 "C1–C7 전체" 칸, 점 움직임 네 상태, 세트 선반 + 넓게 펼친 카드. 게시본 ⓪ 정할 것 A 페이지에만 | — |
| `UxWide`·`UxDetail` | 다음 UI/UX 제안 N1–N6(2026-12-14, `docs/plans/ux-next.plan.md`): 지금 캡처와 안을 나란히. 게시본 ⓪ 다음 UI/UX 제안 페이지에만 | — |
| `BtMotion` | 블루투스 백업 움직임(2026-12-15, A·A 확정·앱 반영 2026-12-16): T2 안 A 를 재생해 보는 보드. 게시본 ⓪ 블루투스 백업 화면 제안 페이지에만 | — |
| `BtEntry`·`BtEnd` | 블루투스 백업(7a) 화면 제안 T1–T4(2026-12-14, T1 A·T2 A·T3·T4 확정·앱 반영 2026-12-16, `docs/plans/phase-7-bluetooth.plan.md`): 지금 캡처와 안을 나란히. 게시본 ⓪ 블루투스 백업 화면 제안 페이지에만 | — |
| (Figma 에만 있음) | 넓은 창 정한 화면(2026-12-04, A1–A4): 카메라 한 줄 머리·슬롯 카드·점 줄, 세트 펼친 카드, 사진 고른 사진 칸 360, 세트 편집 값 판 520 | [카메라](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=234-2394) · [세트 목록](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=235-2394) · [사진](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=236-2394) · [세트 편집](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=237-2394) |
| (Figma 에만 있음) | 카메라에 저장 · 저장할 곳 고르기 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=119-3770) |
| (Figma 에만 있음) | 촬영 단추 블록(`Shutter Strip`, 높이 104, 위 투명 → 아래 바탕색. 모바일 프레임에서는 하단 탐색을 숨김), PREVIEW 판의 전후 비교선(`Before After`, 2026-11-21 앱에서 삭제). 사용자 설정·레시피·세트 편집·가져오기 프레임(데스크톱·태블릿·모바일) 안에 있다. 촬영 단추 띠와 하단 탐색은 고정 자식이라 스크롤해도 아래에 남는다 | [사용자 설정](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=23-2) · [레시피](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=28-2) |
| `NavOptions`, `Main`, `SilverPlate`, `IndexRing`, `Combined`, `Phone` | 앞 단계 비교안(기록용, 지금 값을 따르지 않음) | 옮기지 않음 |

## 미리 보기

Node 와 Playwright(Chromium) 가 필요하다.

```bash
cd Project/recipe-slot-manager/design
npm i --no-save playwright && npx playwright install chromium   # 처음 한 번
node tools/click.js canvas out.png SlotsScreen.dc.html 1280
node tools/click.js canvas out.png RawScreen.dc.html 1280 "[aria-label='결과 A 크게 보기']"
node tools/audit.js canvas audit.json SlotsScreen.dc.html ImportScreen.dc.html
```

`shim.js` 는 실제 캔버스 런타임이 아니다. 배치와 상태 변화는 맞지만, 캔버스 편집 기능(속성 패널 등)은 없다.

## 게시본·Figma 페이지 (2026-11-27)

- 게시본 캔버스 페이지: ⓪ 필름 통 S1(`FilmStudio`·`FilmPhone` 눌러 보기, `FilmLetters`·`FilmColors`·`FilmSelect`) ① 검토할 시안(2–7차 `ReviewRound*`, 1차 `WideRest`·`RecipeEditOptions`) ② 반영된 결정 · 기록(WideOptions W1–W3, SharedParts 등) ③ 화면 시안 ④ 초기 방향. 안마다 번호(예: R1-C)가 붙어 있어 그 번호로 고른다
- Figma(2026-12-02 정리): 페이지는 "데스크톱 · 태블릿 화면"(`0:1`)·"모바일 화면"(`124:3631`)·"디자인 시스템"(`45:2`) 셋뿐이다. 화면 프레임에는 앱 화면만 두고, 게시본 보드 모양(제목·설명 글·안 고르기 칩·정할 것)은 넣지 않는다. 기획 페이지 둘("기획 · 확정", "검토 중")과 보드 모양 프레임(로그인 V1·회원가입 U1·WB B1)은 지우고 기기 화면만 남겼고, 초기 로딩·연결 안 됨·하단 노치 막대·공통 상태 프레임의 설명 글과 미리보기 칩도 지웠다
- Figma 에 옮김(2026-11-27): 세트 목록 필름 통(넓은 창 D1 `26:2`, 휴대폰 M1·P2 `98:56050`), 레시피·슬롯 화면 E6-a(TONE 판 442 고정, WHITE BALANCE 가 나머지), 필름 색 견본. 움직임(A2·A4·P2)은 Figma 에 그리지 않고 게시본 `FilmStudio`·`FilmPhone` 에만 있다
- 2차 확정(R2-E·R3·R4-B·R5-E)과 P1 색 고르기는 앱에 넣었다(2026-11-27). Figma 에 옮긴 것은 아래 "보드" 표의 프레임 열

## Figma 로 옮기기

보드를 Figma 파일에 다시 담을 때. 사람이 확정한 디자인만 옮긴다(여러 안을 견주는 제안 보드는 게시본에만 둔다, 2026-11-25). Figma 원격 MCP(`.mcp.json`)가 필요하다.

1. 정적 HTML 로 저장한다. 아이콘은 SVG 이미지로, 다이얼처럼 변환기가 그리지 못하는 부분은 2배 그림으로 바뀐다.
   ```bash
   node tools/export_static.js canvas /tmp/figma 1280 SlotsScreen.dc.html
   # 단추를 누른 상태(메뉴 펼침·저장 팝업 등)는 누를 곳과 기다릴 시간을 준다
   CLICKS='["text=C3에 저장"]' WAIT=1300 SUFFIX=saved node tools/export_static.js canvas /tmp/figma 1280 SlotsScreen.dc.html
   ```
2. `html_to_figma`(fileKey `e822HT1jJWk7yKyVgqPuto`, nodeId 는 "데스크톱 · 태블릿 화면" 페이지 `0:1`)로 받은 주소에 HTML 을 POST 한다.
   ```bash
   curl -sS -X POST "<submitUrl>" -H "Content-Type: text/html" --data-binary @/tmp/figma/SlotsScreen-1280.html
   ```
3. 변환기는 가운데 정렬 세로 칸의 높이를 접어 버리는 일이 있다(내용이 칸 밖으로 넘친다). `use_figma` 로 자식이 넘치는 자동 배치 프레임의 `primaryAxisSizingMode` 를 `'AUTO'` 로 바꾼다. 같은 축으로 늘어나는 자식(`layoutGrow = 1`)이나 `layoutAlign = 'STRETCH'` 자식이 있는 프레임은 바꾸지 않고 `'FIXED'` 로 둔다.
4. 색 변수 연결: 단색 칠·선이 아래 변수 값과 정확히 같으면 `setBoundVariableForPaint` 로 해당 변수에 잇는다. 글자는 `TEXT_FILL`, 선은 `STROKE_COLOR` 범위 변수를 먼저 고른다.
5. 예전 프레임을 지우고 새 프레임을 같은 자리·이름으로 둔 뒤, 위 표와 이슈·계획에 붙인 프레임 링크(`node-id`)를 고친다. 링크를 그대로 두려면 예전 프레임을 지우지 말고 기존 프레임 안의 내용만 새 프레임 내용으로 바꾼다.

클라우드 세션에서는 환경의 허용 도메인에 `mcp.figma.com` 이 있어야 2단계가 된다.

### Figma 변수

컬렉션 `Recipe Slot Manager`(모드 `Dark`)는 `lib/design/tokens.dart` 와 이름이 같다. 앱 값을 바꾸면 변수도 같이 바꾼다.

| 묶음 | 변수 |
|---|---|
| `color/*` | `AppColors` (`color/background`, `color/accent` …). `color/scrim`(팝업 뒤 가림막, 검정 50%)은 2026-11-24 더함 |
| `film/*` | 필름 통 C1–C7 칸 색 15개(`film/provia` … `film/unknown`, 2026-11-27 더함). 앱은 `filmColor()`(`lib/design/film_canister.dart`) |
| `space/*` | `AppSpacing` xs·sm·md·lg·xl (xxl 32 은 2026-12-04 E1 로 지움) |
| `radius/*` | `AppRadius` sm·md·lg·xl·pill |
| `type/*` | 글자 크기 12–48(`type/size-28` 다이얼 값은 2026-12-03 더함), `type/dial-family`(Barlow Condensed) |
| `motion/*` | `AppMotion` fade·move·slide·press·stagger(시간), ease·spring·swing·drawer(곡선, swing·drawer 는 2026-12-01 더함), waveMs·waveRise·tabTurn(물결 간격·떠오름·탭 회전, 2026-12-01), pressScale·rise·dialogScale·arriveScale(크기, arriveScale 0.96 은 2026-12-02 연결 실패 카드). lamp 900ms·lampLow 0.35(카메라 탭 점 줄의 쓰는 중 깜박임, 2026-12-03 A3. Figma 변수 `motion/lamp`(시간)·`motion/lamp-low` 는 2026-12-04 더함). Figma 에 2026-12-02 더함: `motion/swing`·`motion/drawer`·`motion/tab-turn`(move 를 가리킴)·`motion/wave-rise`·`motion/wave-ms/0`–`6`·`motion/arrive-scale`. 역할 별칭(2026-11-21): open=slide, close=move, coverIn=move, coverOut=fade, advance=move (`MotionSystem` 보드, 코드는 `lib/design/motion/`). Figma 에서는 `motion/press`·`motion/stagger`·`motion/press-scale`·`motion/dialog-scale`(0.9, 2026-11-24 저장 팝업과 맞춤)·`motion/rise` (2026-11-13 더함), 역할 별칭 `motion/open`·`close`·`cover-in`·`cover-out`·`advance` 는 각각 slide·move·move·fade·move 변수를 가리킨다(2026-11-23 더함) |
| `control/*`, `color/onChip`, `color/focus` | `AppControl` desktopHeight·buttonHeight·touchMin·inputHeight·focusWidth·hoverBrightness(1.15, 2026-12-03 더함), `AppColors.onChip`·`focus` |
| `breakpoint/*` | `AppBreakpoints` compactWidth·compactHeight·split·wide·sideColumn·maxBody(split–maxBody 는 2026-12-03 더함) |

### 디자인 시스템 페이지

[디자인 시스템](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=45-2) 페이지에 색·글자·부품을 모아 둔다. 화면 시안에서 되풀이되는 칸은 이 페이지 컴포넌트의 인스턴스다. 새 화면은 이 부품과 변수·스타일로만 만든다(Figma AI 에 맡길 때도 이 페이지를 가리킨다).

| 자리 | 내용 |
|---|---|
| 색 팔레트 | `color/*` 변수 견본, 필름 색(`film/*`) 견본 |
| 글자 | 글자 스타일 `Text/*`·`Dial/*`, 효과 스타일 `Shadow/Popup`(앱 `AppDecor.popupShadow`, 2026-12-03 값 대조함)·`Shadow/Dial`·`Inset/Plate` |
| 컴포넌트 원본 | 기본 부품 9개: Button(2026-12-04 `Size=Desktop` 높이 40 `control/buttonHeight`·`Touch` 44 `control/touchMin`, 모바일 화면은 Touch), Option, Change Chip, Compare Badge, Search Field, Recipe Select(앱 `RecipePick`, 2026-12-04 높이 44·`Default`·`Pending`·`Empty`), Section Header, Value Row, Slot Tab. 그리고 `Film Canister`(변형 `Size=Shelf·Row` × `Selected=Off·On`, 글자 속성 `Count`) |
| 화면 부품 | 화면별 부품 32개(아래) |

화면 부품: Slot Row, (Loadout Line·Loadout Card Title·Footer 는 필름 통 화면으로 바뀐 뒤 2026-11-27 지움), Compare Row·Header, Recipe Row, Folder Row, Recipe Menu Item, Import Source, Import Field, OCR Line, Raw Recipe Card·Raw Value(RAW 삭제로 2026-11-24 지움), Photo Tile, Photo Filter Row, Filter Select, Photo Meta, Photo Source Card, Version Row, History Row, Status Row, Text Field, Group Label, Sub Option, WB Shift Stepper, Nav Item(2026-12-04 `Selected=Yes·No` 더함: 고른 탭은 채운 아이콘, A4), Screen Title, Tag, Link Pill, Connect Pill, Login Pill, Info Pill, Value Badge, Board Caption.

- 이름은 영어, 상태는 변형(`State=…`), 바뀌는 글자는 글자 속성(`Recipe`, `Film` …)이다. 컴포넌트마다 한국어 설명이 있다.
- 한 번만 나오는 글자(화면 안내문 등)와 판 배치는 화면 프레임에 그대로 둔다.
- 보드를 다시 옮겨 오면(위 "Figma 로 옮기기") 새 프레임은 컴포넌트가 아니다. `tools/figma_componentize.js` 를 `use_figma` 에 붙여 넣고 부품별로 다시 바꾼다.

### 상태 프레임과 프로토타입

"데스크톱 · 태블릿 화면" 페이지 보드 아래에 누른 뒤 모습 7개를 둔다: 메뉴 펼침·저장 팝업(사용자 설정), OCR 읽는 중·결과(레시피 가져오기), 실패 팝업(공통 상태), 카메라 없음(초기 로딩). RAW 미리보기의 결과 크게 보기는 2026-11-23 기능 삭제로 지웠다. 보드와 상태 프레임은 프로토타입 연결로 이어져 있고 시작점은 6개다. 부품을 바꾼 뒤에는 단추에 붙은 연결이 빠지지 않았는지 프로토타입 보기로 확인한다.

## 디자인 값

redesign-skill(elayadesign) 점검을 반영한 값. 시안의 값은 모두 아래 단계 안에 있다.

| 항목 | 값 |
|---|---|
| 바탕(따뜻한 회색) | 홈 `#0B0A09` · 화면 `#131210` · 카드 `#1A1917` · 띄운 면 `#201F1D` · 구분선 `#262523` · 테두리 `#2F2D2B` · 진한 테두리 `#3B3936` |
| 글자 | 본문 `#EDEDEB` · 보조 `#9C9A96` · 흐림 `#8A8781`(4.5:1 이상) · 꺼짐 `#5E5C59`(비활성 전용) |
| 실버 상판 | `linear-gradient(180deg, #F1EFEA, #DCD9D2)`, 단추 `#E6E3DD`, 판 위 글자 `#131210` |
| 빨강 | 점·막대·글자 `#E85A47`(채도 78%, 어두운 면에서 4.7:1) · 작은 칩 바탕 `#B8331F` · 고른 줄 바탕 `#3B1E1A` |
| 글자 크기 | 12 · 14 · 16 · 18 · 20 · 24 · 28 · 30 · 48 (한글 본문은 시스템 글꼴, 카메라 값·번호는 Barlow Condensed. 28 은 다이얼 값 `AppType.dialValue`) |
| 단계 밖 예외 | 실물을 그린 것만 단계 밖 값을 쓴다: 다이얼 손잡이 금속(`dial_knob_painter.dart`·`dial_knob.dart`), 앱 마크 몸체(`brand_mark.dart`), 필름 통 각인(통 크기에 맞춰 줄어듦), 대표 색 고르기의 색상 띠, Google 단추(B1). 그 밖에 지도 맞춤 여백 48, 다이얼 값 입력칸 세로 여백 6, 저장 팝업 C1–C7 꺼진 점 `#4A4845` |
| 간격 | 2 · 4 · 8 · 12 · 16 · 24 · 64 |
| 반경 | 2 · 4 · 8 · 12 · 16 · 24 · 원형. 안쪽 반경 = 바깥 반경 − 간격 |
| 움직임 | 기본 `cubic-bezier(0.22, 1, 0.36, 1)`, 점 튀어나옴 `cubic-bezier(0.34, 1.56, 0.64, 1)`, 색 전환 200ms 이상, transform·opacity 만 움직임, 움직임 줄이기 설정 따름. 차례로 나타남(물결): 0·30·55·75·90·100·105ms 에 8px 떠오르며 300ms(드문 무리는 4px + 흐림 2px: 빈 상태, 읽은 슬롯 카드 일곱). 제자리에 나타나는 카드(연결 실패)는 96% 에서 흐림과 함께 커짐. 작업 중 표시는 빨간 점만 1.6초에 한 번 숨쉼(45% 에 1.35배·투명 0.8). 카메라가 슬롯을 쓰는 중에는 그 슬롯 점만 기록등처럼 0.9초 박자로 투명 0.35 까지 흐려졌다 돌아옴(꺼지지 않음), 다 쓰면 물결 한 번. 저장 전 슬롯은 깜박임 없는 빨간 고리. 탭 바꿈 다이얼 회전 300ms. 날아감 `cubic-bezier(0.77, 0, 0.175, 1)`(시작 로고·로그인 성공), 서랍 `cubic-bezier(0.32, 0.72, 0, 1)` 620ms(레시피 사진 띠). 누름: 120ms 에 98%, 뗄 때 튀어나옴 곡선. 값 바뀜: 200ms 에 아래에서 올라옴 |
| 누르기 | 물결 효과 없음, 마우스 올림 밝기 1.15(회색 덮개 없이 색만, `AppControl.hoverBrightness`), 누름 98%, 폰 폭에서 누르는 영역 44px 이상 |
| 단추 자리 | 카드·창·대화상자의 단추는 오른쪽 끝에 이름 폭으로 [보조][주], 사이 8, 위험한 것은 왼쪽 끝(`ActionRow`). 안내 글은 왼쪽 정렬 |
| 단추 높이·본문 폭 | 화면 단추(채움·테·글자) 40, 휴대폰 44(2026-12-03 정함, `AppControl.buttonHeight`). 작은 조절(세그먼트·다이얼 손잡이) 32. 로그인 창 단추 44. 본문은 1920 까지만 넓어지고 넘으면 가운데(`AppBreakpoints.maxBody`), 카메라 막대·기록 줄은 창 폭 |
| 아이콘 | Phosphor Regular (앱은 `lib/design/app_icons.dart`) |
| 필름 색 | 필름 통의 C1–C7 칸에만. 필름 시뮬레이션마다 하나: PROVIA `#3F6FA8` · Velvia `#C8553D` · ASTIA `#B85C7A` · CLASSIC CHROME `#7A8C8E` · REALA ACE `#5C8F6E` · PRO Neg. Hi `#C98F6B` · PRO Neg. Std `#B9A58A` · CLASSIC Neg. `#8C9A4B` · NOSTALGIC Neg. `#D98A3A` · ETERNA `#3E8A8A` · ETERNA BLEACH BYPASS `#6E7780` · ACROS `#B4B4B4` · MONOCHROME `#8A8A8A` · SEPIA `#A07850` · 모름 `#8F8B85`. 찬 칸은 `#8A8781` 테두리(몸체와 3:1 이상). 앱은 `lib/design/film_canister.dart` |

## 정한 것

- 고른 것: 넓은 면은 빨간빛 바탕 `#3B1E1A` + 왼쪽 4px 빨간 막대, 작은 칩은 `#B8331F`. 카드는 테두리 전체.
- 바뀐 값은 실버. 묶음 머리는 실버 판.
- 선택지는 드롭다운, 숫자는 다이얼.
- 세트 목록(2026-11-27, `FilmStudio`): 세트 = 평면 필름 통(S1). 넓은 창은 고른 통의 선반 줄 아래로 그 세트 카드가 펼쳐진다(D1, `FilmDetail`, C1–C7 두 줄). 통에는 찬 슬롯 수만 새기고(T1), 색은 C1–C7 칸에만(C1). 고르면 뚜껑 점이 튀어나오듯 켜지며(점 튀어나옴 곡선) 빛이 한 번 퍼지고 빨간 테두리(A2). 작은 통(휴대폰 줄)에서도 점은 2px, 빛은 9px 이상, 넓은 창은 나머지 통이 흐려지며 물러남(A4). 휴대폰은 줄을 누르면 눌렸다 돌아오고 그 아래로 카드가 펼쳐지며(M1), 카드의 C1–C7 줄이 차례로 떠오른다(P2, `FilmPhone`). 나머지 줄은 흐려지기만 한다.
- 세트 비교(2026-11-27, `ReviewRound2` R2-E): C1–C7 한 판. 레시피가 바뀌는 슬롯만 실버 줄로 "카메라 지금 → 세트"(빨간 화살표), 나머지는 낮고 흐리게 "같음"·"카메라 그대로". 값은 비교하지 않는다. 판 아래 "바뀌는 슬롯 N · C4". 넓은 창에서 판 폭은 880 까지
- 빈 화면(2026-11-27, `ReviewRound3` R3 확정): 레시피·세트·사진 폴더·카메라 없음 모두 빈 칸 가운데에 56 아이콘 칸(그 화면 물건 아이콘 + 빨간 빗금 한 줄 "없음"), 이름, 할 일 하나. 사진 탭은 사진이 생기기 전까지 거르기 판과 장수 줄을 숨긴다. 앱은 `EmptyState`·`EmptyArea`(`lib/design/slot_dots.dart`)
- 가져오기(2026-11-27, `WideRest` R4-B): 읽은 이미지를 높이 360 으로 크게(잘라내지 않고 어두운 바탕에) 두고 그 아래 읽은 줄, 오른쪽은 값 판 2-B
- 사진 상세(2026-11-27, `ReviewRound2` R5-E): 사진이 틀의 폭을 다 쓰고, 같은 틀 아래 한 줄에 레시피 이름(누르면 레시피 편집)·필름·값 · 시각·기종·장소. 장소를 누르면 그때 지도를 틀 아래에 받는다(누르기 전에는 지도 타일을 받지 않음). 판(SHOT·RECIPE·PLACE)은 없앴다
- 레시피 대표 색(2026-11-27, `ReviewRound5` P1): 레시피 편집 이름 앞 색 점을 누르면 색 고르기 판(진하기·밝기 네모, 색조 막대, HEX, 기본값, 이 색이 든 세트의 통 미리보기). 넓은 창은 점 아래에 뜨고, 휴대폰은 아래에서 올라온다. 고르지 않으면 필름 색. 레시피 JSON 의 `color`(`#RRGGBB`)로 저장·동기화하고, 색만 바꿔서는 버전이 늘지 않는다
- 로그인(2026-11-29): 화면 전환 없이 팝업 카드(SIGN IN 실버 판 머리 + 닫기, 마크, 이메일·비밀번호 칸, [계정 만들기] [로그인]). 다른 팝업처럼 0.9 에서 커지며 들어온다. 로그인 중에는 칸이 쉬고 단추 글자만 "로그인 중"으로 굴러 바뀐다(단추 안에서 도는 마크는 없앰)
- 카메라 레시피 저장(2026-11-29): 카메라 탭 ⋯ 메뉴 "레시피로 모두 저장"·"세트로 저장", 슬롯 머리의 책갈피 단추. 같은 값이면 보관함 레시피를 그대로 쓰고, 같은 이름이면 새 버전. 결과는 저장 팝업(아래 이름과 "새 레시피 2 · 그대로 5")
- 저장 팝업: 위 실버 판(슬롯 번호·세트 이름·버전), 가운데 C1–C7 홈의 점 7개 중 해당 슬롯만 켜짐, 아래 이름과 완료 문구. 실패는 빈 빨간 고리와 흔들림.
- 슬롯 홈은 양 끝이 둥글다.
- 화면을 설명하는 문장은 쓰지 않는다.
- Google 로그인 단추(2026-12-03, `GoogleHandoff` B1·M2): Google 규정 때문에 디자인 값 밖의 색·반경을 쓰는 유일한 곳. Google 어두운 단추 그대로(바탕 `#131314`, 테두리 `#8E918F` 1px, 글자 `#E3E3E3`, 반경 4, 공식 색 G 20px, 사이 10px, 좌우 12px). 앱은 `lib/design/google_button.dart`, G 는 `assets/google/`. G 는 단추 밖에 쓰지 않고, 로그인 진행(G5) 가운데는 계정 아이콘
- 카메라의 C1–C7 전체는 "사용자 설정", C1–C7 각 칸은 "슬롯", 앱에서 7칸을 묶어 저장해 두는 프리셋은 "세트"라 부른다(2026-11-20). 후지필름 한국어 설명서의 메뉴 이름은 "사용자 설정 편집/저장"·"사용자 설정 선택"이고, 코드 이름은 `slot` 그대로다.
- 안내 글(연결 방법 등)은 상자·카드로 감싸지 않고 회색 흐린 글로 쓴다. 제목·아이콘은 `textMuted`, 설명은 `textDim`.
