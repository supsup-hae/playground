# 움직임 체계 다시 기획

화면을 옮길 때와 상태가 바뀔 때의 움직임을 역할별로 하나로 정한다. 사진 상세에서 이전·다음 사진으로 갈 때 머리(뒤로·파일 이름·번호)까지 다이얼처럼 좌우로 도는 것이 어색하다는 지적(2026-11-21)에서 시작했다. 시안: 게시본 보드 `MotionSystem`(`design/canvas/MotionSystem.dc.html`).

## 지금 앱 (코드에서 확인)

| 역할 | 지금 | 코드 |
|---|---|---|
| 탭 전환 | 화면 아래 1600 축으로 5° 돌며 바뀜, 440ms. 제목 줄도 같이 돈다 | `app_shell.dart` `dialTurn`, 제목은 화면마다 `TitledScreen` |
| 사진 이전·다음 | 화면을 `pushReplacement` 로 통째로 바꾸며 탭과 같은 회전. 머리까지 돈다 | `photo_detail_page.dart` `_step` |
| 상세 열기·닫기 | 머리까지 화면 전체가 0.94 → 1 로 커지며 나타나고 뒤 화면은 1.06 으로 커지며 사라짐. 누른 자리와 무관 | `motion.dart` `FocusPullTransitionsBuilder` |
| 확인 창 | 가운데에서 0.94 → 1, 닫을 때 페이드 | `showAppDialog` |
| 메뉴 | Flutter 기본 | `PopupMenuButton` |
| 값·나타남·누름·기다림·저장 | 굴림 200, 떠오름 40ms 간격, 98%, 다이얼 돎, 셔터 점 | `RollSwitcher`, `Reveal`, `PressScale`, `dial_spin_loader`, `save_popup` |
| 움직임 줄이기 | 모든 움직임 0 | `AppMotion.of` |

## 제안 규칙

1. 몸체는 서 있다: 카메라 막대·화면 머리·하단 막대는 움직이지 않고, 머리 안의 글자만 굴러 바뀐다
2. 방향이 곧 관계: 회전 = 탭, 가로 = 이웃, 깊이 = 상세, 아래→위 = 덮개, 세로 굴림 = 값
3. 시간 200·300·440, 곡선 ease 하나(spring 은 셔터 점만)
4. 닫기가 더 빠르다: 440 → 300, 300 → 200
5. 손가락이 먼저: 넘기기·닫기는 손가락을 따라가다 놓으면 남은 거리만
6. 움직임 줄이기: 화면 전환은 200ms 디졸브만

## 할 일 (2026-11-21 전체 반영 요청)

공통 코드는 `lib/design/motion/` 에 역할별로 둔다. 화면 코드는 `design/motion.dart` 하나만 가져온다.

| 파일 | 역할 |
|---|---|
| `screen_turn.dart` | `ScreenTurn`(탭 다이얼 회전), `StillChrome`(그 안에서 머리만 제자리) |
| `film_strip.dart` | `FilmStrip`·`FilmController`(같은 목록의 이웃을 필름처럼 감기) |
| `page_route.dart` | `AppPageRoute`(열기 440·닫기 300), `OpenFrom`·`PressOrigin`(누른 카드에서 커지기), `FocusPullTransitionsBuilder` |
| `covers.dart` | `showAppDialog`(모든 화면에서 저장 팝업처럼 가운데 카드, 2026-11-24 변경), `showAppSheet`, `coverAnimation`(메뉴) |
| `feedback.dart` | 떠오름·누름·굴림·흔들기(기존) |

시간은 `AppMotion.open·close·coverIn·coverOut·advance`(200·300·440 의 별칭), 움직임 줄이기는 `AppMotion.reduced`·`change`.

- [x] 사진 이전·다음: 머리는 그대로, 본문만 `FilmStrip` 으로 감기. 파일 이름·번호는 `RollSwitcher`. 넓은 창은 옆 지도가 끌리므로 손가락 따라가기 대신 사진 위 튕기기로 넘긴다
- [x] 탭 전환: 셸로 옮기는 대신 `StillChrome` 이 화면의 회전을 되돌려 머리를 제자리에 둔다(화면 구조는 그대로). 휴대폰의 레시피·카메라·연결 안 됨 머리는 세트·사진처럼 목록 위에 고정했다(목록의 잘림 틀이 돌면서 머리를 자르던 것)
- [x] 상세 열기: 새 패키지 없이 `OpenFrom` 카드(레시피 줄과 펼친 요약, 세트 카드, 사진 격자 칸, 레시피 PHOTOS 큰 사진)에서 커진다. 누른 카드가 없으면 가운데에서 0.94 → 1. `MaterialPageRoute` 는 모두 `AppPageRoute` 로
- [x] ~~휴대폰 확인 창을 아래 끝으로, 아래로 끌면 닫힘(null)~~ → 2026-11-24 가운데 카드로 통일
- [x] 메뉴: Flutter 메뉴가 이미 누른 단추 모서리에서 펼쳐지므로 길이(300 · 200)와 곡선만 맞췄다. 뒤를 어둡게 하는 것은 `PopupMenuButton` 이 지원하지 않아 하지 않았다
- [x] 시트(사진 거르기·폴더·지도 묶음·기록)를 같은 덮개 길이로
- [x] 움직임 줄이기: 탭·화면·확인 창은 200ms 디졸브
- [x] 실패: 상태 점이 한 번 깜빡이고 기록 줄이 아래에서 올라온다
- [x] (하지 않기로 정함) 휴대폰 뒤로 가기 제스처를 끄는 동안 상세가 손가락을 따라 줄어들기(Android 예측 뒤로 가기) — 하지 않음
- [x] Figma 로 옮기기(2026-11-23): 보드 `154:2135`, 역할 별칭 변수 `motion/open·close·cover-in·cover-out·advance`, RAW 프레임·하단 막대 RAW 칸 지움

## 확인하지 못한 것

- 시안은 CSS 로 흉내 낸 것이다. 손가락 따라가기, 끝 저항, 움직이는 중 다시 누르기는 앱에서만 볼 수 있다
- 맥 트랙패드 두 손가락 가로 쓸기로 사진이 넘어가는지(넓은 창은 손가락 따라가기를 끔)
- 실기기에서 탭 회전 중 머리가 흔들리지 않는지
