# Plan: 블루투스로 세트 저장 (7단계)

## Summary
6단계 조사(`docs/bluetooth-research.md`) 결과는 "부분 가능"이다. 블루투스로는 카메라 전체 설정 백업 파일(`backup.dat`)을 읽고 복원하는 길만 있다. 이 파일의 X-T5 슬롯 위치와 파일 전송 절차는 공개 자료에 없어 실기기 관찰이 먼저다. 그래서 7단계를 둘로 나눈다. 7a 는 관찰 기록으로 파일 읽기 절차를 확인한 뒤 하는 읽기 전용 준비이고, 7b 는 슬롯 위치와 복원 절차를 확인한 뒤의 쓰기다.

## Metadata
- **Complexity**: Large (7a Medium, 7b 관찰 결과에 따름)
- **Source PRD**: `docs/prd.md` 7단계
- **새 의존성**: 없음(제안 D2). Android 블루투스는 기존 채널처럼 Kotlin 으로 쓴다

---

## 결정 (2026-10-23 사용자 승인: D1–D4 제안대로)

| # | 무엇 | 제안 | 다른 선택 | 이유 |
|---|---|---|---|---|
| D1 | 지금 할 범위 | **승인** 7a 만: 페어링, 서비스 확인, `backup.dat` 읽어 기기에 저장, 두 백업의 차이를 보는 도구. 쓰기(7b)는 관찰로 슬롯 위치와 복원 절차를 확인한 뒤 계획한다 | 7b 까지 한 번에 | 형식을 모른 채 복원하면 카메라 전체 설정이 바뀔 수 있다 |
| D2 | 블루투스 구현 | **승인** Android Kotlin 채널(`BleChannel.kt`) | `flutter_blue_plus` 패키지 | PTP·사진·위치 채널과 같은 구조이고 의존성이 늘지 않는다 |
| D3 | 기기 | **승인** Android 만 | macOS 도 | 현장 교체는 휴대폰에서 한다(PRD) |
| D4 | 길 B(Wi-Fi PTP/IP) | **승인** 하지 않는다 | 7a 대신 시도 | 무선 모드에서 슬롯 속성이 열리는지 공개 근거가 없다 |

2026-12-04 다시 정함: 범위는 그대로 7a 이고, 사람이 `bluetooth-research.md` 의 "실기기 관찰 절차"로 관찰 기록을 뜨면 7a 를 시작한다.

2026-12-14 사람이 "7-a 작업 시작"을 요청했다. 읽기 절차는 관찰 기록 대신 공개 자료(maam00/fujikit `docs/FUJIFILM-PROTOCOL.md` §3.5–3.6, daveroz/Fuji_Remote, 둘 다 MIT)로 정했다(`bluetooth-research.md` "다시 조사 (2026-12-14)"). 관찰 기록은 이제 7a 의 조건이 아니고, 실기기에서 안 될 때 원인을 찾는 데 쓴다. D1–D4 는 그대로다.

## 7a 범위

착수 조건: ~~사용자가 관찰 기록과 백업 두 벌을 준비하면 구현한다~~ → 공개 절차로 시작함(2026-12-14). 백업 두 벌은 7b 슬롯 위치 찾기에 쓴다.
- 채널: `recipe_slot_manager/ble`(`BleChannel.kt`). `MainActivity.configureFlutterEngine` 에서 다른 채널과 같이 `MethodChannel` 로 등록하고, 권한 결과는 `onRequestPermissionsResult` 에서 넘긴다. 메서드:
  - `requestAccess` → bool (블루투스 연결·검색 권한)
  - `readBackup` → `{model, bytes}` (페어링·연결·파일 읽기를 한 번에). 오류 코드 `denied`·`disabled`·`notFound`·`notPaired`·`busy`·`protocol`
  - 페어링 단계와 조각 읽기 순서는 관찰 기록으로 정한다
- 저장: 백업 폴더(`SlotBackupStore` 와 같은 폴더)에 `camera-<기종>-<UTC 시각>.dat` 로 원본 바이트만 둔다. 같은 이름이면 덮어쓰지 않고 실패로 알린다. 자동으로 지우지 않는다. USB 슬롯 백업(`slots-*.json`)의 목록·복원에는 넣지 않는다(7a 는 읽기만)
- 화면: 사용자 설정 탭에 "블루투스로 백업 읽기"(Android). 받은 파일 이름과 크기를 로그에 남긴다
- 도구: `tool/backup_diff.dart` — 두 `backup.dat` 의 다른 바이트 위치를 출력한다
- 시험: 가짜 채널로 페어링 상태·읽기 조각 이어 붙이기·크기 검사

## 진행 (2026-12-14)

- [x] `BleChannel.kt`: 검색(제조사 0x04D8), OS 페어링(6자리 확인), 연결(MTU 517, 서비스 찾기 3번), 읽기·쓰기·알림 켜기/끄기. 한 번에 한 작업, 15초 제한
- [x] `lib/ble/`: 채널(`ble_link.dart`), UUID 와 광고(`fuji_gatt.dart`), 조각·합계·파일 정보·zlib 풀기(`file_transfer.dart`), 흐름(`ble_backup.dart`)
- [x] 저장: 백업 폴더에 `camera-<기종>-<UTC>.dat`(풀린 파일), 같은 이름이면 실패. 카메라별 식별 번호는 `backups/ble-cameras.json`
- [x] 화면: 카메라 탭 "연결 안 됨"의 "블루투스로 백업 읽기"(Android). 진행 단계·받은 크기·결과를 창에 보이고 기록에 남긴다
- [x] 도구: `tool/backup_diff.dart`
- [x] 시험: 가짜 `BleLink` 로 성공·페어링·식별 번호 거부·없음·예전 방식·바쁨·답 없음·합계 틀림·덮어쓰기 막기
- [ ] 실기기(Android + X-T5): `unverified.md` §12
- [x] Kotlin 컴파일: 클라우드 컨테이너에서 `flutter build apk --debug` 성공(Maven Central 429 로 다섯 번째에 됨), APK 안에 `BleChannel` 이 들어 있음
- [x] 화면 다듬기(2026-12-16 확정·구현): 게시본 시안 T1 A·T2 A·T3 도움말·T4 안(`design/tools/bluetooth_flow.py`), 움직임 A·A(`BtMotion`, `design/tools/bluetooth_motion.py`)
  - T1: 카메라 탭 "연결 안 됨"의 도움말 아래 카드 "블루투스로 백업 받기" + [받기]. 받은 적이 있으면 "마지막 오늘 HH:mm · 크기"(백업 폴더의 가장 새 `camera-*.dat`), 없으면 "설정 백업만 · 슬롯 바꾸기는 USB 로"
  - T2: 아래 판(`lib/ui/ble_backup_sheet.dart`). 다섯 단계 줄(카메라 찾기·연결·페어링·카메라에 등록·받기)과 [그만두기]. 바깥을 눌러도 닫히지 않는다. 카메라를 찾으면 제목 아래와 카메라 막대에 이름("X-T5", 블루투스 표시)이 나온다
  - T3: 페어링 줄 아래에 6자리 숫자 확인 도움말. 이미 페어링된 카메라는 "페어링됨"으로 건너뛴다
  - T4: 끝나면 받은 파일 이름·기종·크기·걸린 시간. 실패면 실패한 줄 아래 짧은 글 + 도움말 + 단추 하나(권한 허용, 두 번 거절하면 설정 열기 · 블루투스 켜기 · 다시 찾기 · 다시 페어링 · 다시). 읽기 실패처럼 사람이 고칠 수 없으면 [닫기]만
  - 움직임: 받는 중은 받기 줄 아래로 빛이 흐르고, 단계가 끝나면 체크가 그려진 뒤 연결선이 다음 단계까지 차오른다. 판은 440ms 로 열리고 300ms 로 닫힌다. 움직임 줄이기에서는 빛 흐름을 멈추고 바로 바뀐다
  - 그만두기: `BleBackupReader.cancel()`. 등록 전이면 바로 끊고, 받는 중이면 카메라에 실패를 알리고 끊는다. 파일은 남기지 않는다
  - Android 채널에 `requestEnable`(블루투스 켜기 창)과 `openSettings`(앱 설정 화면)를 더했다
### 구현 중 바뀐 점

- 채널을 `readBackup` 한 번에 하지 않고, Kotlin 은 GATT 읽기·쓰기·알림만 맡고 절차는 Dart 가 한다(PTP 채널과 같은 나눔). 절차를 가짜 링크로 시험할 수 있다
- 보안 방식(펌웨어 4.30 이후 X-T5) 만 한다. 예전 방식(4바이트 토큰) 카메라는 `notSecure` 로 펌웨어를 올리라고 알린다(Fuji_Remote 와 같은 선택)
- 카메라에 알리는 앱 이름은 "Recipe Slot Manager" 다. XApp 이라고 하지 않는다
- 식별 번호: 처음엔 카메라가 준 값의 넷째 바이트를 0x20 으로 바꿔 돌려주고, 그 값을 저장해 다음 연결에 쓴다. 카메라가 거부하면 카메라 값으로 다시 한 번 연결한다(Fuji_Remote)
- 받은 파일은 zlib(78 9C)으로 오는 기종이 있어 풀어서 저장한다. `FUJIFILMX-BACKUP` 머리가 아니면 저장하지 않는다
- 메뉴 자리: 계획은 "사용자 설정 탭"이었고, USB 가 꽂혀 있으면 카메라가 블루투스 백업에 "바쁨"으로 답하므로(fujikit) USB 연결 전 화면에만 둔다
- 오류 코드에 `unsupported`(BLE 없음), `notSecure`, `noAnswer`, `exists` 를 더했다

## NOT Building (지금)
- 블루투스 복원·슬롯 쓰기(7b)
- macOS 블루투스, Wi-Fi PTP/IP

## Risks
| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| 관찰 기록 없이는 읽기 절차를 확정할 수 없다 | H | H | 7a 착수 조건으로 둔다 |
| 백업 파일이 암호화·서명돼 있다 | M | H | 차이 도구로 먼저 확인한다. 서명이면 7b 를 접는다 |
| XApp·다른 앱이 카메라를 잡고 있으면 연결이 안 된다 | M | L | 안내 문구 |
