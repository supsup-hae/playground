# Plan: 디자인 정비 (실버 다이얼과 세로 슬롯)

## Summary
시안(Recipe Slot Manager 디자인 시안 캔버스, 2026-10-26)에서 고른 방향으로 디자인 토큰과 공통 부품을 정비한다. 화면 구조는 두고 다음을 바꾼다: 앱 아이콘 마크를 키우고 앱 안에도 마크를 둔다, 색을 중립 검정(Graphite)으로, C1–C7 을 로고의 슬롯처럼 세로 줄로, 레시피 눈금 값을 X-T5 셔터 다이얼 같은 실버 노브로.

## 결정 (2026-10-26 사용자 확인, 시안 반복)

| # | 무엇 | 결정 |
|---|---|---|
| D1 | 로고 | 아이콘 마크 74% → 95%. 넓은 창은 레일 맨 위에 큰 판 마크(40px), 휴대폰은 위쪽 막대에 작은 판(28px) |
| D2 | 색 | Graphite: 파란 기를 뺀 중립 검정. 상판 실버는 세트 카드 머리와 강조 배지에 쓴다. 빨강은 지금 고른 슬롯 점과 다이얼 인덱스에만 |
| D3 | 슬롯 | 로고의 슬롯을 세운 세로 줄. C1 위, C7 아래. 레시피가 든 슬롯은 실버 점, 빈 슬롯은 빈 원. 고르면 이전 점은 줄며 사라지고 새 칸에서 점이 튀어나오며 물결 한 번, 칸 강조가 살짝 커졌다 자리 잡는다 |
| D4 | 다이얼 | 실버 셔터 다이얼형 노브. 인덱스는 왼쪽(9시)에 고정, 그 자리에 온 값이 설정값이고 그 숫자는 똑바로 선다. 0 이 가운데, 값 범위를 300° 에 편다. 깎은 금속 면의 빛 반사는 제자리, 테·눈금·숫자만 돈다. 가끔 빛줄기가 스친다(동작 줄이기면 끈다) |
| D5 | 다이얼 조작 | 노브 위에서 어느 방향으로 밀어도 손가락 각도를 따라 돈다. 휠·트랙패드, 방향 키. 값 숫자를 누르면 직접 입력. 가운데 단추를 누르면 0. +/− 버튼은 없다 |
| D6 | 다이얼 글자 | 값 이름은 영어(Highlight …), 이름·눈금·값은 좁은 각인 글꼴 Barlow Condensed(OFL, 앱에 넣는다) |
| D7 | 다이얼을 쓰지 않는 값 | 색온도(2500–10000K, 10K 간격 751칸)는 지금 눈금자를 그대로 쓴다 |

## Files to Change

| File | Action | 내용 |
|---|---|---|
| `tool/app_icon.py`, 아이콘 PNG·SVG, `assets/brand/README.md` | UPDATE | 마크 비율 0.95, 다시 생성 |
| `assets/fonts/BarlowCondensed-*.ttf`, `OFL.txt`, `pubspec.yaml` | CREATE/UPDATE | 각인 글꼴 |
| `lib/design/tokens.dart`, `app_theme.dart` | UPDATE | Graphite 색, 상판 색, 다이얼 글자 스타일 |
| `lib/design/brand_mark.dart` | CREATE | 마크(큰 판·작은 판) |
| `lib/design/slot_column.dart` | CREATE | 세로 슬롯과 선택 애니메이션 |
| `lib/design/dial_knob.dart` | CREATE | 실버 노브 |
| `lib/recipe/recipe_fields.dart` | UPDATE | 다이얼 영어 이름 |
| `lib/ui/app_shell.dart` | UPDATE | 레일·위쪽 막대 마크 |
| `lib/ui/loadout_list_page.dart`, `loadout_editor_page.dart` | UPDATE | 세트 카드·편집에 세로 슬롯 |
| `lib/ui/recipe_editor_page.dart` | UPDATE | 눈금 값을 노브 카드 격자로 |
| `lib/ui/design_gallery_page.dart` | UPDATE | 새 부품 |
| 시험 | CREATE/UPDATE | 노브(돌리기·휠·키·입력·초기화·의미 정보), 세로 슬롯, 마크, 휴대폰 크기 넘침 |

## NOT Building
- 팔레트 바꾸기 설정(Leather·Silver·Night 는 시안에만)
- 화면 구조 변경(B안), 다른 화면의 다이얼화(RAW 미리보기 등)
- 색온도 다이얼

## Validation
```bash
cd Project/recipe-slot-manager
flutter analyze
dart format --set-exit-if-changed lib test tool
flutter test
flutter build apk --debug
flutter run -d macos   # 실제 화면 확인
```

## Risks
| Risk | Mitigation |
|---|---|
| 노브 위에서 페이지 스크롤이 막힌다 | 노브만 제스처를 받고 카드 여백은 스크롤에 남긴다 |
| 모노 WC·MG(−18…+18)는 눈금이 촘촘하다 | 숫자는 간격이 18px 이상 되는 배수만 적는다 |
| 빛줄기 애니메이션이 화면을 계속 다시 그린다 | 노브 면만 다시 그리고, 동작 줄이기면 끈다 |
