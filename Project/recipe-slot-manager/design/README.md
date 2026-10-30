# 디자인 시안

Recipe Slot Manager 화면 시안과, 시안을 브라우저로 띄워 스크린숏·검사하고 Figma 로 옮기는 도구.

- **원본: Figma 디자인 파일** [Recipe Slot Manager — Screens](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto) 의 "화면 시안" 페이지. 정지 화면과 디자인 값은 이 파일을 따른다. 이슈·계획에는 프레임 링크(Copy link to selection, `node-id` 포함)를 붙인다.
- `canvas/` 와 claude.ai 게시본(https://claude.ai/artifact/5JZhbKgERSkmZuAP45suk4, v75)은 움직임·누르기 동작을 띄워 보는 기록이다. Figma 로 옮긴 2026-10-30 시점의 화면과 같다. 이후 Figma 에서 바꾼 화면은 여기 반영되지 않는다.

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
| `tools/export_static.js` | 보드를 움직임이 끝난 모습의 정적 HTML 로 저장(Figma 로 옮길 때) |
| `icons/phosphor/` | 시안에 쓴 Phosphor 아이콘 SVG (MIT, `LICENSE.txt`) |

## 보드

| 파일 | 화면 | Figma |
|---|---|---|
| `SlotsScreen` | 사용자 설정 (C1–C7 읽기·쓰기, 레시피로 바꾸기) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=23-2) |
| `ApplyScreen` | 세트 비교·저장 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=25-2) |
| `LoadoutListScreen` | 세트 목록 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=26-2) |
| `LoadoutScreen` | 세트 편집 (사진 띠 포함) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=27-2) |
| `RecipeScreen` | 레시피 목록(찾기·태그·필름 묶음)과 편집, 버전 기록 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=28-2) |
| `ImportScreen` | 레시피 가져오기 (카메라·EXIF·OCR, OCR 은 이미지 고르기 → 읽는 중 → 결과) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=29-2) |
| `RawScreen` | RAW 미리보기 A·B 현상, 결과 크게 보기 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=30-2) |
| `PhotosScreen` | 사진 목록·지도·기록 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=31-2) |
| `PhotoDetailScreen` | 사진 상세 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=32-2) |
| `LoadingScreen` | 초기 로딩 (다이얼 회전 채택) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=33-2) |
| `NavFinal` | 하단 노치 막대 (맥 560px 독, 안드로이드 아이콘 아래 이름) | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=34-2) |
| `SystemScreens` | 출처, 로그인, 상태 막대, 로그, 복원, 빈 목록·실패, 삭제·되돌리기 | [프레임](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=35-2) |
| `NavOptions`, `Main`, `SilverPlate`, `IndexRing`, `Combined`, `Phone` | 앞 단계 비교안(기록용, 지금 값을 따르지 않음) | 옮기지 않음 |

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

## Figma 로 옮기기

보드를 Figma 파일에 다시 담을 때(시안을 `canvas/` 에서 고친 경우). Figma 원격 MCP(`.mcp.json`)가 필요하다.

1. 정적 HTML 로 저장한다. 아이콘은 SVG 이미지로, 다이얼처럼 변환기가 그리지 못하는 부분은 2배 그림으로 바뀐다.
   ```bash
   node tools/export_static.js canvas /tmp/figma 1280 SlotsScreen.dc.html
   # 단추를 누른 상태(메뉴 펼침·저장 팝업 등)는 누를 곳과 기다릴 시간을 준다
   CLICKS='["text=C3에 저장"]' WAIT=1300 SUFFIX=saved node tools/export_static.js canvas /tmp/figma 1280 SlotsScreen.dc.html
   ```
2. `html_to_figma`(fileKey `e822HT1jJWk7yKyVgqPuto`, nodeId 는 "화면 시안" 페이지 `0:1`)로 받은 주소에 HTML 을 POST 한다.
   ```bash
   curl -sS -X POST "<submitUrl>" -H "Content-Type: text/html" --data-binary @/tmp/figma/SlotsScreen-1280.html
   ```
3. 변환기는 가운데 정렬 세로 칸의 높이를 접어 버리는 일이 있다(내용이 칸 밖으로 넘친다). `use_figma` 로 자식이 넘치는 자동 배치 프레임의 `primaryAxisSizingMode` 를 `'AUTO'` 로 바꾼다. 같은 축으로 늘어나는 자식(`layoutGrow = 1`)이나 `layoutAlign = 'STRETCH'` 자식이 있는 프레임은 바꾸지 않고 `'FIXED'` 로 둔다.
4. 색 변수 연결: 단색 칠·선이 아래 변수 값과 정확히 같으면 `setBoundVariableForPaint` 로 그 변수에 잇는다. 글자는 `TEXT_FILL`, 선은 `STROKE_COLOR` 범위 변수를 먼저 고른다.
5. 예전 프레임을 지우고 새 프레임을 같은 자리·이름으로 둔 뒤, 위 표와 이슈·계획에 붙인 프레임 링크(`node-id`)를 고친다. 링크를 그대로 두려면 예전 프레임을 지우지 말고 그 안의 내용만 새 프레임 내용으로 바꾼다.

클라우드 세션에서는 환경의 허용 도메인에 `mcp.figma.com` 이 있어야 2단계가 된다.

### Figma 변수

컬렉션 `Recipe Slot Manager`(모드 `Dark`)는 `lib/design/tokens.dart` 와 이름이 같다. 앱 값을 바꾸면 변수도 같이 바꾼다.

| 묶음 | 변수 |
|---|---|
| `color/*` | `AppColors` 24개 (`color/background`, `color/accent` …) |
| `space/*` | `AppSpacing` xs·sm·md·lg·xl·xxl |
| `radius/*` | `AppRadius` sm·md·lg·xl·pill |
| `type/*` | 글자 크기 12–48, `type/dial-family`(Barlow Condensed) |
| `motion/*` | `AppMotion` fade·move·slide(시간), ease·spring(곡선) |
| `breakpoint/*` | `AppBreakpoints` compactWidth·compactHeight |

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
