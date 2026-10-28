# 디자인 시안

Recipe Slot Manager 화면 시안 원본과, 시안을 브라우저로 띄워 스크린숏·검사하는 도구.

- 게시본: https://claude.ai/artifact/5JZhbKgERSkmZuAP45suk4 (claude.ai 디자인 캔버스, 소유자만 열람)
- 이 폴더의 `canvas/` 는 게시본 v75 와 같다. 시안을 고치면 이 폴더와 게시본을 같이 맞춘다.

## 폴더

| 경로 | 내용 |
|---|---|
| `canvas/canvas.json` | 캔버스 배치(보드 위치·크기·제목) |
| `canvas/*.dc.html` | 화면 하나가 보드 하나. `x-dc` 템플릿 + `DCLogic` 클래스 |
| `tools/shim.js` | 캔버스 런타임(`support.js`) 대신 쓰는 최소 구현. `sc-for`·`sc-if`·`{{}}`·`setState` |
| `tools/click.js` | 화면 하나를 띄워 차례로 누른 뒤 스크린숏 |
| `tools/shoot.js` | 여러 폭으로 스크린숏, 상태 지정 가능 |
| `tools/probe.js` | 띄운 화면에서 JS 식 하나를 계산해 출력 |
| `tools/audit.js` | 1280·390 폭에서 글자 대비, 누르는 영역, 이름 없는 버튼, 애니메이션 목록을 JSON 으로 |
| `icons/phosphor/` | 시안에 쓴 Phosphor 아이콘 SVG (MIT, `LICENSE.txt`) |

## 보드

| 파일 | 화면 |
|---|---|
| `SlotsScreen` | 사용자 설정 (C1–C7 읽기·쓰기, 레시피로 바꾸기) |
| `ApplyScreen` | 세트 비교·저장 |
| `LoadoutListScreen` / `LoadoutScreen` | 세트 목록 / 세트 편집 (사진 띠 포함) |
| `RecipeScreen` | 레시피 목록(찾기·태그·필름 묶음)과 편집, 버전 기록 |
| `ImportScreen` | 레시피 가져오기 (카메라·EXIF·OCR, OCR 은 이미지 고르기 → 읽는 중 → 결과) |
| `RawScreen` | RAW 미리보기 A·B 현상, 결과 크게 보기 |
| `PhotosScreen` / `PhotoDetailScreen` | 사진 목록·지도·기록 / 사진 상세 |
| `LoadingScreen` | 초기 로딩 (다이얼 회전 채택) |
| `NavFinal` | 하단 노치 막대 (맥 560px 독, 안드로이드 아이콘 아래 이름) |
| `SystemScreens` | 출처, 로그인, 상태 막대, 로그, 복원, 빈 목록·실패, 삭제·되돌리기 |
| `NavOptions`, `Main`, `SilverPlate`, `IndexRing`, `Combined`, `Phone` | 앞 단계 비교안(기록용, 지금 값을 따르지 않음) |

## 띄워 보기

Node 와 Playwright(Chromium) 가 필요하다.

```bash
cd Project/recipe-slot-manager/design
npm i --no-save playwright && npx playwright install chromium   # 처음 한 번
node tools/click.js canvas out.png SlotsScreen.dc.html 1280
node tools/click.js canvas out.png RawScreen.dc.html 1280 "[aria-label='결과 A 크게 보기']"
node tools/audit.js canvas audit.json SlotsScreen.dc.html ImportScreen.dc.html
```

`shim.js` 는 실제 캔버스 런타임이 아니다. 배치와 상태 변화는 맞지만, 캔버스 편집 기능(속성 패널 등)은 없다.

## 디자인 값

redesign-skill(elayadesign) 점검을 반영한 값. 시안의 값은 모두 아래 단계 안에 있다.

| 항목 | 값 |
|---|---|
| 바탕(따뜻한 회색) | 홈 `#0B0A09` · 화면 `#131210` · 카드 `#1A1917` · 띄운 면 `#201F1D` · 구분선 `#262523` · 테두리 `#2F2D2B` · 진한 테두리 `#3B3936` |
| 글자 | 본문 `#EDEDEB` · 보조 `#9C9A96` · 흐림 `#8A8781`(4.5:1 이상) · 꺼짐 `#5E5C59`(비활성 전용) |
| 실버 상판 | `linear-gradient(180deg, #F1EFEA, #DCD9D2)`, 단추 `#E6E3DD`, 판 위 글자 `#131210` |
| 빨강 | 점·막대·글자 `#E85A47`(채도 78%, 어두운 면에서 4.7:1) · 작은 칩 바탕 `#B8331F` · 고른 줄 바탕 `#3B1E1A` |
| 글자 크기 | 12 · 14 · 16 · 18 · 20 · 24 · 30 · 48 (한글 본문은 시스템 글꼴, 카메라 값·번호는 Barlow Condensed) |
| 간격 | 2 · 4 · 8 · 12 · 16 · 24 · 64 |
| 반경 | 2 · 4 · 8 · 12 · 16 · 24 · 원형. 안쪽 반경 = 바깥 반경 − 간격 |
| 움직임 | 기본 `cubic-bezier(0.22, 1, 0.36, 1)`, 점 튀어나옴 `cubic-bezier(0.34, 1.56, 0.64, 1)`, 색 전환 200ms 이상, transform·opacity 만 움직임, 움직임 줄이기 설정 따름 |
| 누르기 | 마우스 올림 밝기 1.15, 누름 98%, 폰 폭에서 누르는 영역 44px 이상 |
| 아이콘 | Phosphor Regular (앱은 `lib/design/app_icons.dart`) |

## 정한 것

- 고른 것: 넓은 면은 빨간빛 바탕 `#3B1E1A` + 왼쪽 4px 빨간 막대, 작은 칩은 `#B8331F`. 카드는 테두리 전체.
- 바뀐 값은 실버. 묶음 머리는 실버 판.
- 선택지는 드롭다운, 숫자는 다이얼.
- 저장 팝업: 위 실버 판(슬롯 번호·세트 이름·버전), 가운데 C1–C7 홈의 점 7개 중 해당 슬롯만 켜짐, 아래 이름과 완료 문구. 실패는 빈 빨간 고리와 흔들림.
- 슬롯 홈은 양 끝이 둥글다.
- 화면을 설명하는 문장은 쓰지 않는다.
