# 태그로 Android 앱 자동 릴리스 (2026-12-04)

D5 를 바꿈: release 키는 맥에서 만들어 비밀번호 관리자에 백업하고, GitHub 비밀값에도 올린다. 태그 `v1.2.0` 을 올리면 GitHub Actions 가 서명한 release APK 를 그 태그의 GitHub Release 에 붙인다. 맥 빌드는 그대로 `~/.recipe-slot-manager/key.properties` 를 읽는다. 절차는 `docs/release-signing.md`.

## 단계

- [x] 1. `android/app/build.gradle.kts`: 환경 변수 `RSM_KEYSTORE_FILE`·`RSM_KEYSTORE_PASSWORD`·`RSM_KEY_PASSWORD`(없으면 저장소 비밀번호)·`RSM_KEY_ALIAS`(기본 `upload`)가 있으면 그 키로, 없으면 `key.properties`, 둘 다 없으면 debug 키
- [x] 2. `.github/workflows/android-release.yml`: `v*` 태그 푸시 → 비밀값 확인 → keystore 풀기 → `flutter build apk --release`(버전 이름은 태그, 버전 코드는 실행 번호, 앱 설정은 `SUPABASE_JSON`) → `apksigner` 로 debug 키가 아닌지 확인 → Release 만들기(있으면 파일 바꾸기). 워크플로·Gradle 파일을 고친 PR 은 빌드만
- [x] 3. `release-signing.md` 에 비밀값 이름, base64 명령, 릴리스 방법. `review-fix.plan.md` 의 D5 기록, `unverified.md` 확인 항목
- [ ] 4. 사람: 비밀값 올리기, 병합 뒤 첫 태그로 확인

## 확인하지 못한 것

- 이 컨테이너에 Flutter·Android SDK 가 없어 Gradle 빌드는 돌리지 못했다. 서명 키를 고르는 부분만 Gradle 8.14 로 따로 돌려 세 경우(환경 변수, `key.properties`, 없음)를 확인했다. 실제 빌드는 이 PR 의 워크플로 실행으로 본다
