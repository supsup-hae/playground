# 움직임 빈 곳 · WB 판 높이 맞춤 (2026-11-29)

휴대폰·맥에 설치해 본 뒤 사용자가 요청한 것:

1. 움직임이 없는 곳을 모두 찾아, 로그인·연결 대기 등의 움직임 후보를 게시본에 올린다. 연결 대기 C1–C7 은 더 역동적으로
2. 레시피 편집에서 WHITE BALANCE 모드 목록을 왼쪽 TONE 판 높이에 맞추고 스크롤로 고르게 한다. WB 시프트 격자도 그에 맞춰 크기를 바꾼다

시안은 게시본 ⓪ "움직임 빈 곳 · WB 판 높이" 페이지에만 그렸다(`design/tools/motion_gaps.py`). Figma 에는 고른 뒤 옮긴다.

## 1. 움직임 빈 곳 (조사 2026-11-29)

조사 방법: `lib/ui`·`lib/design` 각 파일의 움직임 부품 수(Reveal·PressScale·RollSwitcher·AnimatedSwitcher·AnimatedSize·AnimatedOpacity·AnimatedContainer·AnimationController·showAppDialog·showAppSheet)를 세고, 0–3곳인 화면은 코드를 읽었다. 실기기 화면 녹화로 본 것은 아니다.

| 화면·상태 | 코드 | 지금 | 보드 |
|---|---|---|---|
| 연결 대기 C1–C7 | `waiting_slots.dart` | 번호 색만 350ms 마다 딱 바뀜, 연결되면 바로 바뀜 | `MotionWait` W1–W5 |
| 로그인 팝업 안 | `sign_in_page.dart` | 열기·단추 글자·흔들림만. 성공 표시 없음 | `MotionSignIn` L1–L4 |
| 앱 시작 → 첫 화면 | `boot_screen.dart`, `main.dart` | `runApp` 이 화면을 통째로 바꿈 | `MotionRest` |
| 읽기 끝 → 슬롯 카드 | `slots_page.dart` | 카드가 한 번에 나타남 | `MotionRest` |
| 사진 칸 | `photo_thumbnail.dart` | 썸네일이 툭 나타남 | `MotionRest` |
| 빈 상태 | `EmptyState`(5곳) | 멈춤 | `MotionRest` |
| 연결 실패 카드 | `ConnectingVeil` | 200ms 서로 바뀜만 | `MotionRest` |
| 레시피 사진 판·띠 | `recipe_photos_plate.dart`, `recipe_photo_strip.dart` | 한 번에 나타남 | `MotionRest` |
| 사진 목록·지도·장소 기록 | `photo_list_view` 0곳, `photo_map_view`·`place_log_list_view` 1곳 | 차례로 나타남 없음 | 표에만 |
| 대표 색 고르기·세트 저장 창 | `recipe_color_picker`, `save_loadout` | 팝업 열기만 | 표에만(작아서 뺌) |
| 복원·가져오기 단계 | `restore_dialog`, `import_page` | 서로 바뀜만 | 표에만 |

움직임이 있는 곳(탭, 화면 열기·닫기, 팝업·아래 판, 레시피·세트 목록, 값 판·값 글자, 셔터·저장 팝업·동기화 표시, 연결 중 다이얼)은 그대로 둔다.

후보는 모두 앱 움직임 값(`AppMotion`: press 120 · fade 200 · move 300 · slide 440 · 간격 40, ease 곡선)만 쓴다. 권장: W3, L2, 나머지는 B.

### 고르면 고칠 곳

- W2–W5: `WaitingSlots._run` 하나로 시간을 재고 카드마다 구간을 나눈다(W3 는 `_blankCard` 를 `Transform.translate` + 테두리 색으로). 채움은 `SlotsPage` 가 처음 카드를 그릴 때 `Reveal(index: slot)` 로 감싼다. `WaitingSlots` 와 `SlotsPage` 는 서로 다른 위젯이라 "같은 카드가 채워진다"는 느낌은 카드 위치를 같게 두는 것으로 낸다
- L2: `SignInDialog` 안 마크·칸·단추를 `Reveal` 로, 로그인 중 줄은 `PlateCard` 머리 아래 2px `LinearProgressIndicator` 대신 새로 그린 흐르는 줄(색 accent), 성공은 `_submit` 에서 결과를 받은 뒤 상태 `done` 으로 500ms 남기고 `pop(true)`
- L3: 휴대폰(`AppBreakpoints.isCompact`)에서만 `showAppSheet` 로 띄운다. 자판이 올라올 때 판이 함께 올라가는지 기기에서 봐야 함
- 나머지 B: 앱 시작은 `main.dart` 가 `BootScreen` 다음 `runApp` 하는 대신 한 `MaterialApp` 안에서 `AnimatedSwitcher` 로 넘긴다(가장 큰 손질). 사진 칸은 `Image.memory(frameBuilder:)` 로 처음 받은 프레임에만 fade. 빈 상태는 `EmptyState` 안을 `Reveal`. 연결 실패는 `_Veil` 에 기존 흔들림(`sign_in_page` 의 shake)을 같이 쓴다. 사진 띠는 `FilmStrip` 을 쓴다

## 2. WB 판 TONE 높이 맞춤

### 잰 값

`SettingsPlates` 를 1000·1280·1600 폭으로 그려 쟀다(flutter test, 2026-11-29):

| | 폭 | 높이 |
|---|---|---|
| TONE | 442 | 274 (머리 32 + 몸 242) |
| WHITE BALANCE | 550·830·1150 | 494, 색온도를 고르면 586 |
| WB 시프트 격자 | 192 | 192 (칸 10) |

- WB 몸 높이는 모드 목록이 정한다: 11줄(30px, 데스크톱) + FL 1–3 줄 + 여백. 시프트 칸은 위 값 줄 + 격자 192 + 아래 R 단추 줄로 290 정도
- 흑백 필름이면 TONE 에서 COLOR 줄이 빠져 더 낮아진다(재지 않음)
- 나란히 두는 것은 900 폭 이상(`SettingsPlates._sideBySide`). 그 밑에서는 TONE 위, WB 아래로 쌓이므로 이번 변경과 상관없다

### 안 (게시본 `WbFit`)

- **B0 지금**: WB 판이 TONE 보다 220px 길다
- **B1 높이 맞춤 + 십자 단추 (권장)**: WB 판 높이 = TONE 높이. 목록은 그 안에서 스크롤, FL 1–3 은 목록 아래 고정. 시프트는 [WB SHIFT 값 + 십자 단추(▲B ◀R ▶R ▼B)] 칸 옆에 격자가 남은 높이를 다 쓴다. 칸 = ⌊(몸 높이 − 24 − 2) ÷ 19⌋ = 11px → 격자 211px(지금보다 큼)
- **B2 높이 맞춤 + 격자 줄임**: 시프트 칸 모양은 그대로 두고 격자만 줄인다. 칸 7px, 격자 135px. 한 칸 누르기 어려워 권하지 않음

### B1 구조

1. 높이 맞춤: `settings_plates.dart` 의 나란한 `Row` 를 새 배치 위젯으로 바꾼다. 첫째 아이(TONE)를 먼저 재고, 둘째 아이(WB)를 그 높이로 꽉 채워 잰다. `IntrinsicHeight` 는 더 큰 쪽(WB)에 맞추므로 쓸 수 없다. 작은 `RenderBox`(아이 둘, 약 60줄) 또는 `CustomMultiChildLayout` 이 아닌 직접 만든 배치가 필요하다(`CustomMultiChildLayout` 은 자기 크기를 아이로 정하지 못함)
2. WB 판 최소 높이: 격자 칸 10px(격자 192) + 여백 + 머리 = 248. TONE 이 그보다 낮으면 WB 판은 248 로 두고 두 판 아래 끝이 어긋나는 것을 받아들인다
3. 모드 목록: `KnobSelector` 에 세로 목록을 틀(well) 안에서 굴리는 설정(예: `scroll: true`)을 더한다. 틀은 그대로 두고 안의 `Column` 만 `SingleChildScrollView` + `Scrollbar` 로. 처음 그릴 때와 값이 바뀔 때 고른 줄이 보이게 굴린다(줄 높이 × 순서로 바로 계산, 키보드 위아래로 옮길 때도). 아래 끝 24px 흐림으로 더 있음을 알림
4. 시프트: `_WbShift` 에 받은 높이로 칸을 정하는 길을 더한다(`_cellOf` 가 지금은 폭만 봄). 칸 = 폭과 높이 중 작은 쪽으로 계산, 10–14px. 위 값 줄과 아래 R 단추 줄을 빼고 왼쪽 칸 [WB SHIFT, 값, 십자 단추 3×36 + 간격]으로 옮긴다. 폭이 모자라면(창 1000 에서 WB 판 550) 칸 10px 로 줄이고, 그래도 모자라면 지금처럼 위아래로 쌓는다
5. 색온도(K) 칸: 정해야 함(아래). 기본은 지금처럼 판 아래(판이 92px 길어짐)

### 정할 것

1. B1 / B2 / 그대로
2. 색온도를 골랐을 때 K 칸: 판 아래(높이 어긋남) / 목록 칸 아래(높이 유지, 목록이 그만큼 짧아짐)
3. 바깥 페이지 스크롤과 목록 스크롤이 겹친다. 맥에서 마우스 휠로 목록 끝까지 가면 휠이 바깥으로 넘어가지 않는다(Flutter 기본). 목록 끝에서 바깥으로 넘기는 처리를 넣을지

### 시험 (구현할 때)

- 넓은 폭(1000·1280·1600)에서 TONE·WB 높이 같음, 격자 칸 10–14
- 흑백 필름(TONE 이 낮을 때) WB 최소 높이
- 목록 끝(UNDERWATER)을 골랐을 때 그 줄이 보임, 키보드 위아래
- 격자 누르기·끌기 위치(`settings_plates_test.dart` 의 격자 가운데 누르기는 그대로 통과해야 함)
- 500 폭 쌓임은 지금과 같음

## 답 (2026-12-01, 앱 반영은 아직 정하지 않음)

- 고름: W3, L2, 나머지 B, WB B1. WB 는 맥에서 격자를 직접 눌러 고르고 상하좌우 단추를 없앤다. 휴대폰은 지금처럼 가로·세로 축에 단추를 둔다
- 팝업 움직임이 앱의 다른 움직임과 결이 다르고 깔끔하지 않다 → skills.sh 에서 찾은 `emilkowalski/skills`(review-animations·choreograph·animate) 기준으로 새 안을 게시본 `PopupMotion` 에 그렸다. 지금 앱과 번갈아 보고, 4배 느리게 볼 수 있다

### 팝업 전수조사 (코드, 2026-12-01)

| 팝업 | 곳 | 지금 | 어긋난 점 |
|---|---|---|---|
| 확인 창 `showAppDialog` | 7 | 90% 에서 되튀는 곡선 300ms, 닫을 때 흐려지기만 | 되튐, 0.9, 닫힘이 열림과 다름 |
| 메뉴 `PopupMenuButton`·`showMenu` | 5 | Material: 판이 펼쳐지며 줄이 하나씩 흐려져 나타남 | 자주 여는 메뉴의 줄 차례 |
| 아래 판 `showAppSheet`·대표 색 | 5 | 300 올라옴 / 200 내려감 | 대표 색 판은 앱 길이가 아닌 기본값 |
| 저장 팝업 `showSavePopup` | 9 | 배경 흐림 200 + 카드 90% 되튐 460 + 판·몸 벌어짐 420 | 한 물체에 곡선 셋 |
| 슬롯 고르기 SAVE TO | 1 | 창이 커지는 동안 번호가 60ms 간격으로 튀어나옴 | 등장 두 겹 |
| 로그인(L2) | 1 | 창이 커진 뒤 칸이 40ms 간격으로 떠오름 | 등장 두 겹 |
| 대표 색 넓은 창 팝오버 | 1 | 흐려지기만 200 | 누른 곳에서 커지지 않음 |
| 알림 줄 SnackBar | 8 | Material 기본(높이 + 늦은 흐림 250) | 길이만 바꿀 수 있음. 이번 안에서 뺌 |
| 말풍선 Tooltip | 4 | Material 기본 흐림 | 그대로 둠 |

새 안 규칙: 덮개 하나에 등장 하나, 되튐 없음(ease 하나), 96% 에서, 닫힘은 열림을 거꾸로 더 빠르게(뒤 어둠도 같은 곡선), 메뉴 200/120 · 확인 창 300/200 · 아래 판 440/300. 반영하면 `motion/dialog-scale` 이 0.9 → 0.96 으로 바뀌어 Figma 변수도 맞춰야 한다.

앱 코드로 먼저 만들어 본 것(팝업 새 안, 로그인 L2 고친 안, W3)은 결정 전이라 커밋하지 않고 `git stash` 에 "팝업 움직임·W3 앱 반영 시도 (2026-12-01, 결정 전 보관)" 로 두었다(시험 1,018개 통과, W3 시험 하나는 고치던 중).

## 2차: 스킬 기준 전역 검수와 시안 (2026-12-01)

1차 후보(W·L·A/B)는 스킬을 쓰기 전에 그린 것이라, 전체를 다시 검수하고 곳마다 새 시안을 여러 개 그렸다. 게시본 ⓪ "움직임 2차" 페이지(1차는 ⓪-1 로 옮겨 기록으로 둠).

- 기준: `emilkowalski/skills`(find-animation-opportunities, review-animations, improve-animations AUDIT, choreograph, animate)와 `design-motion-principles`(Emil·Jakub·Jhey). 이 앱은 휴대폰 도구라 Jakub 주, Emil 다음, Jhey 는 드문 순간(기다림·빈 상태·성공)만
- `MotionAudit`: 20곳 판정(유지 7, 고침 4, 줄임 2, 더함·새로 7. 팝업 다섯 가지는 한 줄로 묶음), 거절 5곳. 새로 찾은 고칠 곳: 하단 탭 막대 홈의 되튐(spring 440), 탭 회전 440ms, Reveal 같은 간격, 앱 시작 다이얼을 끝까지 기다림(약 1.8초)
- `WaitLens` 6안, `SignInLens` 6안, `RestLens` 6곳 × 3안, `PopupMotion` 은 그대로 같은 페이지로 옮김
- 시안에만 쓴 곡선 두 개(Emil 의 강한 ease-in-out `0.77, 0, 0.175, 1`, 서랍 `0.32, 0.72, 0, 1`)는 앱 토큰에 없다. 고르면 `design/README.md` 단계와 `tokens.dart` 에 더해야 한다

## 확정안 (2026-12-01, 앱 반영 전)

게시본 ⓪ "움직임 확정안" 페이지(`tools/motion_final.py`).

- 연결 대기: J1 + J2. 빈 줄 위 은은한 빛(1.6초) + 카드 하나씩 고른 카드처럼 6px 튀어 오르며(올라감 260ms 되튐, 내려앉음 180ms) C1→C7 순회, 450ms 마다, 한 바퀴 뒤 0.3초 쉼. 연결되면 흐림에서 4px 떠오르는 물결(0·30·55·75·90·100·110ms)
- 로그인: H1, 실제 로고로 다시 그림(`LogoMotion`). 앞 H1 은 둥근 눈금 점이라 로고와 달랐음. 팝업 움직임은 지금 그대로, 안의 로고만: 열 때 −150° 에서 돌아 들어옴(440ms) + 점 C1→C7 한 번 빨갛게, 로그인 중 점이 슬롯을 따라 차례로 빨갛게 커짐(연결 대기 다이얼과 같은 1.6초, 돌지 않음), 되면 점 일곱 개가 함께 한 번 + 0.44초 뒤 닫힘, 틀리면 첫 점만 남고 나머지 잠깐 꺼짐 + 칸 흔들림. 팝업 로고 44 → 64px(점이 보이게)
- 로그인이 일어나는 곳(코드 확인): 아래 동기화 막대의 로그인 아이콘 하나(`sync_bar.dart` → `showSignIn`), 맥·휴대폰 같은 팝업. 된 뒤 바로 동기화. 저장된 로그인이 있으면 팝업 없이 시작
- 로고 움직임을 한 가지 말로: 로고는 돌아 들어오기(시작·로그인 열기)만 돌고, 일하는 동안은 점이 슬롯을 따라 움직인다. 작업 중 표시 `BrandSpinner`(3곳, 작은 로고가 통째로 계속 돎)는 빨간 점만 숨쉬게 바꾸는 안을 제안(정할 것)
- 앱 시작 → 첫 화면: K1 확정(2026-12-01). 시작 애니메이션이 끝난 실제 로고가 위 카메라 막대 왼쪽의 28px 마크 자리(`CameraBar showMark`, 앱에 이미 있음)로 날아가며 작아지고, 32px 아래에서 점 하나 판으로 바뀜. 새 마크를 둘 필요 없음(`BootLogo`)
- 레시피 사진 띠: H 필름 감김, 부드럽게(사용자 수정): ease-in-out 440ms → 서랍 곡선(0.32, 0.72, 0, 1) 620ms 한 번의 미끄러짐, 시작은 흐리게, 사진이 필름보다 24ms 씩 살짝 늦게 내려앉음. 슬롯 카드·사진 칸·빈 상태·연결 실패: JAKUB
- 팝업: 지금 앱 유지(새 안보다 역동적). `git stash` 의 팝업 새 안 코드는 쓰지 않음
- WB: B1. 맥은 격자 직접 클릭, 상하좌우 단추 없음(칸 11, 격자 211). 휴대폰은 지금처럼 축 단추, 모드 목록 줄 높이를 낮춤(사용자 수정: 시안 30px. 앱의 휴대폰 최소 누르는 높이 44 보다 작아 넣을 때 확인)
- 남은 결정: 검수의 고침·줄임(탭 막대 되튐, 탭 회전 길이, Reveal 간격, 시작 다이얼 기다림), WB 색온도 칸 자리, 앱 반영 시점

## 할 일

- [x] 움직임 빈 곳 조사와 후보 보드 `MotionWait`·`MotionSignIn`·`MotionRest`, WB 보드 `WbFit` (게시본 ⓪, 2026-11-29)
- [x] 사용자 답: W3·L2·나머지 B·WB B1(맥 격자 직접, 휴대폰 축 단추) (2026-12-01)
- [x] 팝업 움직임 새 안 보드 `PopupMotion` (2026-12-01)
- [x] 2차 전역 검수와 시안 보드 (2026-12-01)
- [x] 2차에서 곳마다 고름, 확정안 페이지 (2026-12-01)
- [ ] 검수의 고침·줄임 결정, 앱 반영 여부 결정
- [ ] WB 정할 것 2(색온도 칸 자리)·3(휠 넘김)
- [ ] 고른 것 앱 반영, 시험, `design/README.md`·Figma(확정분만), `unverified.md`
