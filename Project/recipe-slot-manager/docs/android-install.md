# Android 휴대폰에 설치하고 로그 보기

휴대폰(갤럭시 S26 울트라 기준)에 디버그 앱을 올리고, X-T5 를 꽂은 채 로그를 받는 방법이다. 명령은 모두 컴퓨터의 `Project/recipe-slot-manager` 에서 실행한다.

## 1. 준비 (처음 한 번)

1. 컴퓨터: Flutter 와 Android SDK(`adb` 가 든 platform-tools). `flutter doctor` 에서 Android 줄이 통과해야 한다
2. 휴대폰: 설정 › 휴대전화 정보 › 소프트웨어 정보 › 빌드번호를 일곱 번 눌러 개발자 옵션을 켠다
3. 설정 › 개발자 옵션 › **USB 디버깅** 켜기
4. 동기화를 쓰면 `supabase.example.json` 을 `supabase.json` 으로 복사해 URL 과 publishable key 를 넣는다(저장소에 올리지 않는다)

## 2. 설치

휴대폰을 컴퓨터에 USB 로 꽂고 "USB 디버깅 허용"을 누른 뒤:

```bash
flutter pub get
flutter devices                      # 휴대폰 id 확인

# 설치하고 바로 실행, 콘솔에 로그가 계속 나온다 (끝내려면 q)
flutter run -d <휴대폰 id> --dart-define-from-file=supabase.json

# 또는 APK 만 만들어 설치
flutter build apk --debug --dart-define-from-file=supabase.json
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

동기화를 쓰지 않으면 `--dart-define-from-file=…` 를 빼도 된다.

릴리스 빌드는 켜자마자 꺼지던 문제(R8, `unverified.md` 2026-11-18)를 아직 확인하지 못했다. 디버그로 먼저 보고, 시간이 되면 `flutter run --release -d <휴대폰 id>` 로 켜지는지만 본다.

## 3. 카메라를 꽂은 채 로그 받기 (무선 디버깅)

휴대폰 USB-C 하나를 X-T5 가 쓰므로, 컴퓨터와는 와이파이로 잇는다. 휴대폰과 컴퓨터가 같은 와이파이에 있어야 한다.

1. 개발자 옵션 › **무선 디버깅** 켜기 › "페어링 코드로 기기 페어링"
2. 화면에 나온 주소와 코드로:

   ```bash
   adb pair <IP>:<페어링 포트>        # 코드 6자리 입력
   adb connect <IP>:<연결 포트>       # 무선 디버깅 첫 화면의 "IP 주소 및 포트"
   adb devices                          # <IP>:<포트> 가 device 로 보이면 됨
   ```

3. 이제 USB 케이블을 빼고 X-T5 를 꽂는다. 카메라는 `PC 연결 모드 → USB RAW 변환/백업 복원`

카메라를 꽂을 때:
- 카메라 전원을 끈 채 꽂고 켜면 가장 깔끔하다. 앱은 꽂힌 것을 알아채고 1초 뒤 스스로 연결하며, 실패하면 2초 뒤 한 번 더 한다
- 휴대폰이 "USB 제어"를 물으면 **이 기기**(휴대폰). "앱으로 열기"가 뜨면 이 앱을 고른다(항상 체크 가능)
- 삼성 사진 가져오기·내 파일이 카메라를 열면 닫는다. 같은 카메라를 두 앱이 함께 쓰면 응답이 섞인다
- 기록에 "상태 0x2019"(카메라 사용 중)가 계속 나오면 다른 앱이 카메라에 먼저 명령을 보낸 것일 수 있다(추정). 설정 › 애플리케이션 › 시스템 앱 표시에서 **MTP 호스트**를 찾아 강제 중지한 뒤, 카메라를 다시 꽂아 본다

무선으로 설치·실행도 된다: `flutter run -d <IP>:<포트> --dart-define-from-file=supabase.json`

## 4. 로그 명령

| 보고 싶은 것 | 명령 |
|---|---|
| 앱 작업 기록만(카메라 읽기·쓰기, 색인, 동기화) | `adb logcat -v time \| grep RSM` |
| 앱의 Flutter 출력 전부(오류·예외 포함) | `adb logcat -v time -s flutter` |
| 이 앱 프로세스의 모든 줄 | `adb logcat -v time --pid=$(adb shell pidof -s dev.supsuphae.recipe_slot_manager)` |
| 카메라 USB 단계(열기·쓰기·읽기·초기화·꽂힘·빠짐) | `adb logcat -v time -s RSM-USB flutter` |
| 앱이 꺼졌을 때 원인 | `adb logcat -b crash -v time` |
| USB 권한·연결 | `adb logcat -v time \| grep -iE "usb\|RSM\|AndroidRuntime"` |
| 파일로 남기기 | `adb logcat -c` 로 비운 뒤 `adb logcat -v threadtime > log.txt`, 재현하고 Ctrl+C |

- `flutter run` 으로 실행했다면 그 콘솔에 Flutter 출력과 `RSM` 줄이 함께 나온다
- 앱 기록 줄은 디버그·프로필 빌드에서만 콘솔로 나간다(위치가 들어 있을 수 있어 릴리스에서는 앱 안에만 남긴다)
- 명령 없이: 앱 아래 기록 줄을 눌러 펼치고 오른쪽 위 **기록 복사** 단추 → 남은 기록(최대 500줄)이 시각과 함께 클립보드에 담긴다

## 5. 문제를 알릴 때

- 로그(텍스트나 `log.txt`)와 그 순간 스크린숏
- 무엇을 언제 눌렀는지 한 줄(예: "14:02 세트 '도쿄 밤' 카메라에 저장 → 멈춤")
- 확인 목록은 `docs/unverified.md`, 이번 화면 변경분은 "세트 목록 필름 통"·"2차 확정 화면과 대표 색" 절
