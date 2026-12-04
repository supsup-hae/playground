# 공용 부품 통일 (C4)

2026-12-04 사람이 권장안 B(따로 계획을 세워 한 부품으로)를 골랐다. 시안: 게시본 "⓪ 남은 결정" 페이지의 `PendParts`.

화면마다 조금씩 다르게 만든 부품을 하나로 묶는다. 화면 모습은 아래 "모양"대로 맞추고, 하는 일은 바꾸지 않는다.

## 1. 레시피 고르기 칸 (`RecipePick`)

지금 두 가지다(기록의 "세 가지" 중 하나는 코드에서 찾지 못함).

| 곳 | 지금 |
|---|---|
| 카메라 탭 슬롯 머리 (`slot_editor.dart` `SlotHeader._recipeMenu`) | 높이 48, 모서리 없음. 넣은 뒤 빨간 바탕 + 왼쪽 막대 4. 메뉴 줄은 이름·필름, 지금 것 표시 없음 |
| 세트 편집 슬롯 칸 (`loadout_editor_page.dart` `_menu`) | 높이 44, 반경 8, 우묵한 칸. 넣은 뒤 표시 없음. 메뉴 줄은 체크·이름·다른 슬롯 번호·필름, 맨 위 비워 둠 |

모양(하나로):
- 높이 44(`AppControl.touchMin`), 반경 8(`AppRadius.md`), 우묵한 칸(`AppDecor.well`)
- 칸 안: 이름(굵게) · 필름(숫자 글꼴, 흐림) · 아래 꺾쇠
- 저장 전(카메라에 아직 쓰지 않음)이면 왼쪽 빨간 막대 3(판의 고른 줄과 같음)
- 메뉴 줄: 체크 · 이름 · 다른 슬롯 번호(빨강) · 필름. 비워 둠은 세트에서만(`allowEmpty`)

- [x] `lib/ui/recipe_pick.dart` 부품과 시험(필름 이름 `filmOf` 가 `ui` 에 있어 `ui` 에 둠)
- [x] 카메라 탭 슬롯 머리와 세트 편집이 이 부품을 쓴다
- [x] Figma 부품(2026-12-04): [`Recipe Select`](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=47-22) 를 이 모양으로(높이 44, 반경 8, `State=Default·Pending·Empty`, Pending 은 올린 면 + 왼쪽 빨간 막대 3), [`Recipe Menu Item`](https://www.figma.com/design/e822HT1jJWk7yKyVgqPuto?node-id=70-1647) 은 체크·이름·다른 슬롯(`Slots`, `Show Slots`)·필름. 화면의 인스턴스 높이도 44 로

## 2. 빈 상태·오류 표시

- [ ] 화면마다 빈 상태가 `EmptyState`·`EmptyArea` 를 쓰는지 전수 조사, 안 쓰는 곳을 바꿈
- [ ] 불러오기 실패·오류 줄 모양을 하나로(아이콘 + 한 줄 + 다시 하기)

## 3. 밀어 넣은 화면 제목

- [ ] 밀어 넣은 화면(사진 상세, 세트 비교, 레시피 가져오기 등) 머리를 모두 `TitleRow` + `BackTile` 로

## 확인하지 못한 것

- 실기기에서 두 화면의 고르기 칸을 눌러 보지 않았다(`unverified.md`)
