# 정할 것

사람이 골라야 진행하는 것만 모았다(2026-12-03). 실기기로 확인할 것은 `unverified.md` 에 있다. 정하면 그 줄을 지우고, 결정은 해당 계획 파일(`plans/`)에 적는다.

## A. 화면 배치

| | 무엇 | 지금 | 고를 것 | 나온 곳 |
|---|---|---|---|---|
| A1 | 넓은 창(맥) 배치 제안 | 앱은 지금 배치. 제안은 세트 화면이 필름 통 선반으로 바뀌기 전에 그려 다시 봐야 함 | 공통: 카메라 막대와 제목 줄을 56 높이 한 줄로 · 세트: 목록 320 + 슬롯 카드 2열과 사진 + 곁 칸 340(비교·저장 기록·지도) · 카메라: 슬롯 카드 칸 380 + 편집 · 사진: 거르기 260 + 격자 + 고른 사진 360. 넷 각각 할지 말지 | `plans/mac-window.plan.md` 2-3, 넓은 창 배치 제안 |
| A2 | 세트 편집·가져오기 화면 값 판의 줄 폭 | 판이 칸 폭을 다 채움(FILM 위, TONE·WHITE BALANCE 아래) | 줄 폭을 값 길이에 맞추고 남는 폭을 PHOTOS 판에 줄지 | `plans/mac-window.plan.md` 1-2 |
| A3 | 넓은 창 카메라 탭 왼쪽 C1–C7 | 세트 편집·비교와 같은 줄 모양(`SlotColumn`) | 휴대폰처럼 카드로 바꿀지 | `plans/interaction-redesign.plan.md` 카메라 탭 |
| A4 | 하단 탭의 고른 아이콘 | 선 아이콘 그대로 | 채움 모양으로 바꿀지(Phosphor 채움 글꼴을 더해야 함) | `plans/convenience.plan.md` |

## B. 움직임

| | 무엇 | 지금 | 고를 것 | 나온 곳 |
|---|---|---|---|---|
| B1 | 팝업 움직임 새 안(게시본 `PopupMotion`) | 확인 창은 90% 에서 되튀며 열림(`AppMotion.dialogScale` 0.9), 메뉴는 Material 기본 | 새 안: 덮개 하나에 등장 하나, 되튐 없음, 96% 에서, 닫힘은 열림을 거꾸로 더 빠르게. 메뉴 200/120 · 확인 창 300/200 · 아래 판 440/300. 고르면 Figma `motion/dialog-scale` 도 0.96 으로. 2026-12-01 에 만든 앱 시도본(stash)은 그때 컨테이너에만 있어 지금은 없다 | `plans/motion-gaps.plan.md` 팝업 전수조사 |
| B2 | 이어지는 전환 | 없음 | 사진 목록 → 사진 상세를 이어지게 할지, 세트 비교 줄이 차례로 나타나게 할지 | `plans/convenience.plan.md` |

## C. 기능·안전

| | 무엇 | 지금 | 고를 것 | 나온 곳 |
|---|---|---|---|---|
| C1 | 세트를 비교 없이 바로 C1–C7 에 쓰기 | 세트 카드·줄의 바로 저장으로 쓸 수 있음(쓰기 전 백업은 남음) | 확인 창을 둘지. 편의 계획의 "바로 저장"과 부딪힘 | `plans/review-fix.plan.md` |
| C2 | 슬롯 코드를 모르는 값(WB CUSTOM 1–3, DR AUTO) | 고를 수 있음. CUSTOM 은 libgphoto2 값(0x8008–0x800A), DR AUTO 는 800 으로 씀(`recipe_fields.dart`) | 실기기 확인 전까지 막을지, 그대로 둘지 | `plans/review-fix.plan.md`, `unverified.md` 3 |
| C3 | 판 제목의 영어 각인 글씨(SAVE TO·RESTORE·SOURCES 등) | 영어 | 한국어로 바꿀지(Figma 시안도 같이 바꿈) | `plans/review-fix.plan.md` |
| C4 | 공용 부품 통일 | 레시피 고르기 칸 세 가지 모양, 빈 상태·오류 표시와 밀어 넣은 화면 제목이 화면마다 조금씩 다름 | 따로 계획을 세워 하나로 묶을지 | `plans/review-fix.plan.md` |

## D. 서버·데이터·배포

| | 무엇 | 지금 | 고를 것 | 나온 곳 |
|---|---|---|---|---|
| D1 | 서버의 사진 위치·위치 기록 지우기 | 앱이 서버에서 지우는 것은 사진 출처(`photo_sources`)뿐 | 지우는 정책, 앱에서 지우기·로그아웃 때 서버 자료를 어떻게 할지 | `plans/review-fix.plan.md` |
| D2 | 다른 계정으로 로그인할 때 이 기기의 자료 | 로그아웃해도 레시피와 사진 색인이 이 기기에 남음 | 섞이지 않게 비울지, 물을지 | `plans/review-fix.plan.md` |
| D3 | 사용자별 행 수 상한 | `supabase/*.sql` 에 상한 없음 | 둘지, 얼마로 | `plans/review-fix.plan.md` |
| D4 | 지도 타일·주소 변환 끄기 | 끄는 설정 없음(사진 상세 지도는 장소를 눌렀을 때만 받음) | 끄는 설정을 둘지 | `plans/review-fix.plan.md` |
| D5 | release 서명 키 | release 빌드도 debug 키로 서명(`android/app/build.gradle.kts`) | 키를 만들고 어디에 둘지(저장소 밖) | `plans/review-fix.plan.md` |
| D6 | 블루투스 연결(7단계) 범위 | 6단계 조사 결과 기다림 | 6단계 결과를 보고 할지·어디까지 할지 | `prd.md` 7단계, `bluetooth-research.md` |

## E. 디자인 단계

| | 무엇 | 지금 | 고를 것 | 나온 곳 |
|---|---|---|---|---|
| E1 | `AppSpacing.xxl = 32` | 코드에 있고 기록 줄 한 곳에서 씀. `design/README.md` 간격 단계(2·4·8·12·16·24·64)와 Figma 에는 없음 | 단계에 32 를 넣을지, 코드에서 없앨지 | `plans/review-fix.plan.md` |

## F. Figma 에 옮길 것 (사람이 확정하면)

앱에는 들어가 있고 게시본 시안도 있지만, Figma 에는 사람이 확정한 디자인만 넣으므로 기다린다. 확정하면 `design/README.md` 의 "Figma 로 옮기기"로 옮긴다.

| | 화면 | 게시본 보드 | 나온 곳 |
|---|---|---|---|
| F1 | 단추 자리(오른쪽 끝 [보조][주], 위험한 것은 왼쪽) | `ButtonsScreen` | `plans/button-layout.plan.md` |
| F2 | 연결 실패 카드, 레시피 펼쳐 보기 | `ButtonsScreen` 외 | `plans/buttons.plan.md` |
| F3 | 카메라 연결 대기의 넓은 배치(Figma `55:2`) | `WaitScreen` | `plans/mac-window.plan.md` 1-1 |
| F4 | 계정 잇기(계정 메뉴 세 상태, LINK, PASSWORD, 끊기 물음) | `AccountLink` | `plans/drive-sync.plan.md` |

## G. 물어볼 것

| | 무엇 | 나온 곳 |
|---|---|---|
| G1 | 휴대폰 점검 4-4: "미확인 구현 내용이 남아 있음"이 어느 화면의 무엇인지(후보: WB CUSTOM 1–3, C2), 크기가 맞지 않는 배지가 어느 것인지 | `plans/phone-check.plan.md` |
