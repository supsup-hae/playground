# 정할 것

사람이 골라야 진행하는 것만 모았다(2026-12-03). 실기기로 확인할 것은 `unverified.md` 에 있다. 정하면 그 줄을 지우고, 결정은 해당 계획 파일(`plans/`)에 적는다.

## C. 기능·안전

| | 무엇 | 지금 | 고를 것 | 나온 곳 |
|---|---|---|---|---|
| C1 | 세트를 비교 없이 바로 C1–C7 에 쓰기 | 세트 카드·줄의 바로 저장으로 쓸 수 있음(쓰기 전 백업은 남음) | 확인 창을 둘지. 편의 계획의 "바로 저장"과 부딪힘 | `plans/review-fix.plan.md` |
| C2 | 슬롯 코드를 모르는 값(WB CUSTOM 1–3, DR AUTO) | 고를 수 있음. CUSTOM 은 libgphoto2 값(0x8008–0x800A), DR AUTO 는 800 으로 씀(`recipe_fields.dart`) | 실기기 확인 전까지 막을지, 그대로 둘지 | `plans/review-fix.plan.md`, `unverified.md` 3 |

## D. 서버·데이터·배포

| | 무엇 | 지금 | 고를 것 | 나온 곳 |
|---|---|---|---|---|
| D1 | 서버의 사진 위치·위치 기록 지우기 | 앱이 서버에서 지우는 것은 사진 출처(`photo_sources`)뿐 | 지우는 정책, 앱에서 지우기·로그아웃 때 서버 자료를 어떻게 할지 | `plans/review-fix.plan.md` |
| D2 | 다른 계정으로 로그인할 때 이 기기의 자료 | 로그아웃해도 레시피와 사진 색인이 이 기기에 남음 | 섞이지 않게 비울지, 물을지 | `plans/review-fix.plan.md` |
| D3 | 사용자별 행 수 상한 | `supabase/*.sql` 에 상한 없음 | 둘지, 얼마로 | `plans/review-fix.plan.md` |
| D4 | 지도 타일·주소 변환 끄기 | 끄는 설정 없음(사진 상세 지도는 장소를 눌렀을 때만 받음) | 끄는 설정을 둘지 | `plans/review-fix.plan.md` |
| D5 | release 서명 키 | release 빌드도 debug 키로 서명(`android/app/build.gradle.kts`) | 키를 만들고 어디에 둘지(저장소 밖) | `plans/review-fix.plan.md` |
| D6 | 블루투스 연결(7단계) 범위 | 6단계 조사 결과 기다림 | 6단계 결과를 보고 할지·어디까지 할지 | `prd.md` 7단계, `bluetooth-research.md` |

## F. Figma 에 옮길 것 (사람이 확정하면)

앱에는 들어가 있고 게시본 시안도 있지만, Figma 에는 사람이 확정한 디자인만 넣으므로 기다린다. 확정하면 `design/README.md` 의 "Figma 로 옮기기"로 옮긴다.

| | 화면 | 게시본 보드 | 나온 곳 |
|---|---|---|---|
| F1 | 단추 자리(오른쪽 끝 [보조][주], 위험한 것은 왼쪽) | `ButtonsScreen` | `plans/button-layout.plan.md` |
| F2 | 연결 실패 카드, 레시피 펼쳐 보기 | `ButtonsScreen` 외 | `plans/buttons.plan.md` |
| F3 | 카메라 연결 대기의 넓은 배치(Figma `55:2`) | `WaitScreen` | `plans/mac-window.plan.md` 1-1 |
| F4 | 계정 잇기(계정 메뉴 세 상태, LINK, PASSWORD, 끊기 물음) | `AccountLink` | `plans/drive-sync.plan.md` |
