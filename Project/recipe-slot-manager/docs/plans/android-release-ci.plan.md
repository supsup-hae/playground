# 태그로 Android·맥 앱 자동 릴리스 (2026-12-04)

D5 를 바꿈: release 키는 맥에서 만들어 비밀번호 관리자에 백업하고, GitHub 비밀값에도 올린다. 태그 `v1.2.0` 을 올리면 GitHub Actions 가 서명한 release APK 를 그 태그의 GitHub Release 에 붙인다. 맥 빌드는 그대로 `~/.recipe-slot-manager/key.properties` 를 읽는다. 절차는 `docs/release-signing.md`.

## 단계

- [x] 1. `android/app/build.gradle.kts`: 환경 변수 `RSM_KEYSTORE_FILE`·`RSM_KEYSTORE_PASSWORD`·`RSM_KEY_PASSWORD`(없으면 저장소 비밀번호)·`RSM_KEY_ALIAS`(기본 `upload`)가 있으면 그 키로, 없으면 `key.properties`, 둘 다 없으면 debug 키
- [x] 2. `.github/workflows/release.yml`(처음 이름 `android-release.yml`): `v*` 태그 푸시 → 비밀값 확인 → keystore 풀기 → `flutter build apk --release`(버전 이름은 태그, 버전 코드는 실행 번호, 앱 설정은 `SUPABASE_JSON`) → `apksigner` 로 debug 키가 아닌지 확인 → Release 만들기(있으면 파일 바꾸기). 워크플로·Gradle 파일을 고친 PR 은 빌드만
- [x] 3. `release-signing.md` 에 비밀값 이름, base64 명령, 릴리스 방법. `review-fix.plan.md` 의 D5 기록, `unverified.md` 확인 항목
- [x] 4. 같은 태그 릴리스에 맥 앱도 붙인다(사람 요청). `macos` 작업이 `macos-latest` 에서 `flutter build macos --release` → `codesign --verify` → `.app` 과 응용 프로그램 폴더 바로가기를 담은 DMG(`hdiutil create -format UDZO`, 처음에는 zip 이었다가 사람 요청으로 바꿈) → Release 에 붙이기. 서명은 지금처럼 ad-hoc(`CODE_SIGN_IDENTITY = "-"`)이고 공증은 하지 않는다. 두 작업이 동시에 Release 를 만들 수 있어 `.github/scripts/attach-to-release.sh` 가 올리기 → 없으면 만들기 → 그사이 생겼으면 다시 올리기 순으로 한다
- [x] 5. main 병합마다 자동 릴리스(사람 요청, 2026-12-04). `version` 작업이 버전을 정한다: 태그 푸시는 그 태그, main 푸시는 바뀐 파일에 앱 파일이 없으면 건너뛰고, 병합한 PR 라벨(`release:skip`·`release:minor`·`release:major`, 없으면 패치)로 최근 `v*` 태그에서 다음 번호를 골라 병합 커밋에 태그를 단다(이미 단 태그가 있으면 그것). `GITHUB_TOKEN` 으로 만든 태그는 워크플로를 다시 부르지 않아서 같은 실행에서 빌드·릴리스한다. `pubspec.yaml` 은 main 이 보호되어 있어 고쳐 올리지 않는다. 앱 파일 거르기를 `paths` 로 하지 않은 것은 같은 `push` 아래 태그 푸시까지 걸러질 수 있어서다
- [x] 6. 저장소에 다른 프로젝트(`Project/winter-atelier`)가 들어와 레시피 앱 것으로 나눔(사람 요청, 2026-12-04): 워크플로 이름 `recipe-slot-manager-release.yml`, 태그 `recipe-v*`(이전 `v1.0.0` 에서 이어감), 라벨 `recipe-release:*`. 파일 이름을 바꾸면 실행 번호가 1 부터 다시 시작해 버전 코드에 100 을 더한다(`v1.0.0` 의 버전 코드는 3)
- [x] 7. 브라우저로 받은 맥 앱이 Gatekeeper("Apple은 … 확인할 수 없습니다")에 막힘(사람 확인, 2026-12-04). 공증(연 99달러) 대신 `tool/install-macos.sh` 를 더함(사람이 고름): `gh release download` 로 받은 파일에는 격리 표시가 붙지 않는다. SHA-256 확인, `/Applications` 에 덮어 깔기, 앱이 켜져 있으면 멈춤
- [x] 8. 사람: 비밀값 올리기, 병합 뒤 첫 태그로 확인. `recipe-v1.0.2`(2026-12-05)·`recipe-v1.0.3`(2026-12-14) 릴리스 작업이 성공했다(GitHub 기록으로 확인, 받은 앱을 기기에 깐 것은 확인하지 않음)

## 맥 앱 서명·공증 (하지 않음)

Apple 개발자 프로그램(연 99달러)의 Developer ID 인증서로 서명하고 공증하면 처음 열 때 경고가 없다. 하려면 비밀값 `MACOS_CERTIFICATE_P12_BASE64`·`MACOS_CERTIFICATE_PASSWORD`·`APPLE_ID`·`APPLE_APP_PASSWORD`(앱 암호)·`APPLE_TEAM_ID` 를 더하고 서명·`notarytool`·`stapler` 단계를 넣는다. 지금은 내려받은 앱을 처음 열 때 시스템 설정 → 개인정보 보호 및 보안 → "그래도 열기" 를 한 번 누른다.

## 확인하지 못한 것

- 이 컨테이너에 Flutter·Android SDK 가 없어 Gradle 빌드는 돌리지 못했다. 서명 키를 고르는 부분만 Gradle 8.14 로 따로 돌려 세 경우(환경 변수, `key.properties`, 없음)를 확인했다. 실제 빌드는 이 PR 의 워크플로 실행으로 본다
