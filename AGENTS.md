# 에이전트 작업 규칙 (저장소 공통)

이 저장소(playground)는 여러 프로젝트를 `Project/<이름>/` 아래에 따로 둔다. 여기에는 모든 프로젝트에 공통인 규칙만 적는다. 구조, 검사, 지킬 것, 디자인처럼 프로젝트마다 다른 것은 그 폴더의 `AGENTS.md` 에 적고, 그 폴더에서 일할 때는 그 파일을 함께 따른다. 둘이 다르면 프로젝트 쪽이 앞선다.

이 저장소는 Claude(Claude Code), GitHub Copilot, Notion AI 가 함께 다룬다. 계획과 병합은 사람(@supsup-hae)이 정한다.

## 프로젝트

| 경로 | 내용 | 규칙 |
|---|---|---|
| `Project/recipe-slot-manager` | 후지필름 X-T5 레시피 슬롯 관리 앱 (Flutter, macOS·Android) | `Project/recipe-slot-manager/AGENTS.md` |
| `Project/winter-atelier` | 크리스마스 트리 (Vercel·Supabase). PR #71 로 들어오는 중 | 그 폴더에 둔다 |

## 역할

| 누가 | 맡는 일 | 하지 않는 일 |
|---|---|---|
| 사람 | 계획·우선순위 결정, PR 병합 | |
| Claude | 계획 문서, 구현, PR 작성 | main 직접 푸시, 병합 |
| Copilot | 이슈를 맡아 PR 만들기, 모든 PR 코드 리뷰 | 계획 범위 변경, 병합 |
| Notion AI | 프로젝트 허브와 PR·이슈 현황 정리, 사람이 요청한 PR 리뷰 반영(코드 수정)과 병합 | main 직접 푸시, 요청 없는 코드 수정·병합 |

## 작업 흐름

1. 일은 노션 허브의 작업 DB 에서 정하고, 상태를 "준비됨"으로 바꾸면 노션의 오케스트레이터가 GitHub 이슈를 만들어 담당(Copilot·Claude·사람)에게 넘긴다. 노션 PR·이슈 DB 는 GitHub 에서 한 방향으로 동기화되므로 노션에서 고쳐도 GitHub 에 반영되지 않는다. 허브 주소는 프로젝트의 `AGENTS.md` 에 있다.
2. PR 하나는 프로젝트 하나만 고친다. 저장소 공통 파일(이 파일, `.github/`)을 고칠 때는 어느 프로젝트에 닿는지 PR 본문에 적는다.
3. 여러 단계인 일은 `Project/<이름>/docs/plans/<이름>.plan.md` 에 단계와 체크박스로 계획하고, 구현 중 바뀐 점도 같은 파일에 적는다.
4. 브랜치는 main 에서 `feat/`·`fix/`·`docs/`·`chore/`·`refactor/` 로 시작한다. main 은 보호되어 PR 로만 들어간다.
5. 커밋 메시지는 `feat:`·`fix:`·`docs:`·`chore:`·`refactor:` + 한국어 요약, 본문은 바뀐 것 목록이다.
6. PR 제목은 한국어다. 본문 첫 줄에 `Closes #이슈번호` 를 넣고(오케스트레이터가 이것으로 작업과 PR 을 잇는다), 계획 파일, 바뀐 것, 확인(검사 결과), 확인하지 못한 것을 적는다.
7. PR 을 열면 Copilot 이 자동으로 리뷰한다(저장소 설정). 리뷰가 오지 않으면(사용량 부족 등) PR 의 Reviewers 에서 Copilot 을 다시 요청하고, 그래도 오지 않으면 CodeRabbit 리뷰나 사람 리뷰로 대신한다. 지적을 반영한 뒤 병합은 사람이 한다.

## 워크플로·태그·라벨

프로젝트끼리 섞이지 않게 프로젝트 이름을 붙인다.

- 워크플로 파일: `<프로젝트>-<할 일>.yml` (예: `recipe-slot-manager-release.yml`). `on.pull_request.paths` 나 스크립트로 그 프로젝트 경로가 바뀔 때만 돌게 한다
- 태그와 Release: 프로젝트 접두사 + 버전 (예: `recipe-v1.0.1`)
- 라벨: 프로젝트 접두사 (예: `recipe-release:minor`)
- `copilot-setup-steps.yml` 은 지금 레시피 앱(Flutter)만 준비한다

## 지킬 것

- secret 키, service_role 키, 비밀번호, 서명 키 파일을 올리지 않는다. 비밀값은 GitHub 비밀값이나 저장소 밖에 둔다.
- 실제 기기·환경에서 확인하지 않은 동작을 확인했다고 쓰지 않는다.
- 문서는 쉬운 한국어로 쓴다.
