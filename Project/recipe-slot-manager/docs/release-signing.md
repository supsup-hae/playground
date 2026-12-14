# release 서명 키 (D5)

2026-12-04 정함: 키는 맥 홈 폴더에서 만들어 저장소에는 올리지 않고, 백업은 비밀번호 관리자에 둔다. 같은 날 바꿈: 태그를 올리면 GitHub Actions 가 이 키로 release APK 를 빌드해 GitHub Release 에 붙이도록, 키와 비밀번호를 GitHub 비밀값에도 올린다. 맥에서 직접 빌드하는 것도 그대로 된다.

## 처음 한 번 (맥)

1. 폴더를 만들고 키를 만든다. 비밀번호와 이름을 묻는다

   ```bash
   mkdir -p ~/.recipe-slot-manager
   keytool -genkey -v -keystore ~/.recipe-slot-manager/upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. `~/.recipe-slot-manager/key.properties` 를 만든다

   ```properties
   storePassword=<키 저장소 비밀번호>
   keyPassword=<키 비밀번호>
   keyAlias=upload
   storeFile=upload-keystore.jks
   ```

   `storeFile` 이 상대 경로면 `key.properties` 가 있는 폴더에서 찾는다. 다른 곳에 두려면 `RSM_KEY_PROPERTIES` 환경 변수에 파일 경로를 넣는다

3. `upload-keystore.jks` 와 두 비밀번호를 비밀번호 관리자에 올린다. 키를 잃으면 같은 앱으로 업데이트를 낼 수 없다
4. 새 키의 SHA-1 을 Google Cloud 의 Android OAuth 클라이언트에 더한다(없으면 release 빌드에서 Google 로그인이 안 된다)

   ```bash
   keytool -list -v -keystore ~/.recipe-slot-manager/upload-keystore.jks -alias upload
   ```

## GitHub 비밀값 (처음 한 번)

저장소 Settings → Secrets and variables → Actions → New repository secret 에 넣는다.

| 이름 | 값 |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `upload-keystore.jks` 를 base64 로 바꾼 글 |
| `ANDROID_KEYSTORE_PASSWORD` | 키 저장소 비밀번호 |
| `ANDROID_KEY_PASSWORD` | 키 비밀번호. 키 저장소 비밀번호와 같으면 넣지 않는다 |
| `SUPABASE_JSON` | `supabase.json` 내용 전체(Supabase URL, publishable key, Google 웹 클라이언트 id) |

맥에서 base64 를 클립보드에 담는다

```bash
base64 -i ~/.recipe-slot-manager/upload-keystore.jks | pbcopy
```

`gh` 가 있으면 저장소 폴더에서 바로 올려도 된다. 비밀번호는 묻는 칸에 붙여 넣는다

```bash
base64 -i ~/.recipe-slot-manager/upload-keystore.jks | gh secret set ANDROID_KEYSTORE_BASE64
gh secret set ANDROID_KEYSTORE_PASSWORD
gh secret set SUPABASE_JSON < Project/recipe-slot-manager/supabase.json
```

## 릴리스 (GitHub)

PR 을 main 에 병합하면 저절로 나온다. `.github/workflows/recipe-slot-manager-release.yml` 이 다음 버전 태그(예: `recipe-v1.0.1`)를 병합 커밋에 달고, 그 Release 에 `recipe-slot-manager-v1.0.1.apk`, 맥 앱 `recipe-slot-manager-v1.0.1-macos.dmg`(열어서 앱을 응용 프로그램 폴더로 끌어 놓는다), 각각의 SHA-256 파일을 붙인다.

이 저장소에는 다른 프로젝트도 있어서 태그는 `recipe-v`, 라벨은 `recipe-release:` 로 시작한다. 첫 릴리스 `v1.0.0` 은 이 규칙 전에 나왔고, 다음 버전은 거기서 이어진다.

| PR 라벨 | 다음 버전 (지금 `recipe-v1.2.3` 이면) |
|---|---|
| 없음 | `recipe-v1.2.4` |
| `recipe-release:minor` | `recipe-v1.3.0` |
| `recipe-release:major` | `recipe-v2.0.0` |
| `recipe-release:skip` | 릴리스 안 함 |

- 레시피 앱 파일(`Project/recipe-slot-manager` 의 `lib`, `android`, `macos`, `assets`, `pubspec.yaml`·`pubspec.lock`)이 바뀌지 않은 병합(문서, 시안 도구, 워크플로, 다른 프로젝트)은 릴리스하지 않는다
- 라벨은 병합 전에 단다. 같은 병합을 다시 실행하면 이미 단 태그를 그대로 쓴다. 빌드가 실패하면 태그만 남고, 다음 병합은 그 다음 번호로 간다
- 손으로 태그(`git tag recipe-v1.4.0 && git push origin recipe-v1.4.0`)를 올려도 그 버전으로 릴리스한다. 태그는 `recipe-v숫자.숫자.숫자` 꼴이다
- 버전 이름은 태그에서, 버전 코드는 워크플로 실행 번호 + 100 에서 가져온다(올릴 때마다 커져서 휴대폰이 업데이트로 받는다). `pubspec.yaml` 의 `version` 은 바꾸지 않는다(태그가 하나도 없을 때만 시작 버전으로 쓴다)
- `ANDROID_KEY_PASSWORD` 말고 비밀값이 하나라도 없거나, debug 키로 서명되면 멈춘다
- 맥 앱은 Apple 인증서 없이(ad-hoc) 서명하고 공증하지 않는다. 브라우저로 받으면 "Apple은 … 확인할 수 없습니다" 로 막힌다. 그래서 맥에는 아래 "맥 앱 설치" 의 스크립트로 깐다. 브라우저로 받았다면 `xattr -dr com.apple.quarantine /Applications/recipe_slot_manager.app` 를 실행하거나 시스템 설정 → 개인정보 보호 및 보안 → "그래도 열기" 를 누른다. 맥 빌드에는 `SUPABASE_JSON` 만 쓴다
- 워크플로 파일이나 `android/app/build.gradle.kts` 를 고친 PR 에서는 두 앱을 빌드만 해 본다(Release 에는 붙이지 않음)

## 맥 앱 설치

저장소 폴더에서 실행한다. `gh` 가 필요하다(`brew install gh && gh auth login`).

```bash
Project/recipe-slot-manager/tool/install-macos.sh               # 가장 새 recipe-v 릴리스
Project/recipe-slot-manager/tool/install-macos.sh recipe-v1.0.1 # 버전을 골라서
```

`gh` 로 DMG 와 SHA-256 을 받아 맞는지 보고, 앱을 `/Applications/recipe_slot_manager.app` 에 덮어 깐 뒤 연다. 브라우저를 거치지 않아 "인터넷에서 받은 파일" 표시가 붙지 않으므로 경고 없이 열린다. 앱이 켜져 있으면 멈춘다.

## 빌드

맥: `flutter build apk --release --dart-define-from-file=supabase.json` 또는 `flutter build appbundle …`. `key.properties` 를 읽는다.

Gradle 은 환경 변수 `RSM_KEYSTORE_FILE`(와 `RSM_KEYSTORE_PASSWORD`·`RSM_KEY_PASSWORD`·`RSM_KEY_ALIAS`, 별칭 기본값 `upload`)가 있으면 그것을, 없으면 `key.properties` 를 쓴다. 둘 다 없으면(클라우드) debug 키로 서명한다.

GitHub 에서 받은 APK(버전 코드가 큼)를 깐 휴대폰에는 맥에서 만든 release APK(`pubspec.yaml` 의 버전 코드)를 덮어 깔 수 없다. 맥 빌드에 `--build-number` 를 더 크게 주거나 앱을 지우고 깐다.

Play 스토어에 올리면 Google 이 최종 서명 키를 맡고(Play 앱 서명), 이 키는 업로드 키가 된다.
