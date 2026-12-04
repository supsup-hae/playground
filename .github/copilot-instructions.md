# Copilot 지침

공통 규칙은 저장소 루트의 `AGENTS.md` 를, 프로젝트마다의 규칙은 `Project/<이름>/AGENTS.md` 를 따른다. 여기에는 Copilot 이 맡는 일만 적는다. 이 저장소에는 여러 프로젝트가 있으니 PR 이 어느 프로젝트를 고치는지 먼저 본다.

## 이슈를 맡을 때

- 이슈 하나에 PR 하나다. 이슈 범위 밖은 고치지 않고 PR 본문의 "남은 것"에 적는다.
- 끝내기 전에 그 프로젝트 `AGENTS.md` 의 검사를 돌리고 결과를 PR 본문 "확인"에 적는다.
- 계획 파일(`Project/<이름>/docs/plans/*.plan.md`)이 있는 일이면 해당 체크박스를 갱신한다.
- 레시피 앱: 실제 Flutter 앱 화면과 카메라 동작은 클라우드에서 확인할 수 없다. 이런 항목은 "확인하지 못한 것"에 적고 `docs/unverified.md` 에도 남긴다.
- 레시피 앱: 화면 시안(`design/canvas/`)을 고쳤으면 `design/README.md` 의 "띄워 보기"(Node·Playwright)로 스크린숏과 `audit.js` 를 따로 돌리고 결과를 "확인"에 적는다.
- PR 제목과 본문은 한국어로 쓰고, 본문 첫 줄에 `Closes #이슈번호` 를 넣는다.

## 리뷰할 때

리뷰는 한국어로 쓰고, 지적마다 심각도(높음·중간·낮음)를 붙인다. 한 PR 이 여러 프로젝트를 고치면 나누라고 적는다.

레시피 앱(`Project/recipe-slot-manager`, 아래 경로는 이 폴더 기준) PR 에서 먼저 볼 것:

1. 카메라 쓰기(`lib/ptp`, `lib/camera`): 쓰기 전 백업, 연결이 끊기거나 다른 카메라가 연결될 때의 처리
2. 데이터(`lib/sync`, `supabase/`): 키 노출, RLS, 사진 파일을 올리지 않는지
3. 시험: 바뀐 동작에 시험이 있는지, analyze·format 을 통과하는지
4. 디자인(`lib/design`, `lib/ui`): `design/README.md` 단계 밖 값, 폰 폭에서 누르는 영역 44px, 움직임 줄이기 설정
5. 문서: 바뀐 동작이 `docs/` 와 맞는지
