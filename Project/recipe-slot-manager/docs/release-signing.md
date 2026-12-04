# release 서명 키 (D5)

2026-12-04 정함: 키는 맥 홈 폴더에 두고 저장소에는 올리지 않는다. 백업은 비밀번호 관리자에 둔다.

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

## 빌드

`flutter build apk --release` 또는 `flutter build appbundle`. `key.properties` 가 없으면(클라우드, CI) 지금처럼 debug 키로 서명한다.

Play 스토어에 올리면 Google 이 최종 서명 키를 맡고(Play 앱 서명), 이 키는 업로드 키가 된다.
