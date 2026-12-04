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

## 7a 범위

착수 조건: 사용자가 관찰 기록과 백업 두 벌을 준비하면 구현한다.

- 사전 조건(사용자): `docs/bluetooth-research.md` 의 관찰 절차로 XApp 백업·복원 기록과 백업 두 벌을 만든다. 기록은 저장소에 올리지 않는다
- 관찰 기록으로 파일 서비스의 읽기 절차(파일 이름 쓰기 → 모드 → 조각 읽기)를 확정한 뒤 구현한다
- 채널: `recipe_slot_manager/ble`(`BleChannel.kt`). `MainActivity.configureFlutterEngine` 에서 다른 채널과 같이 `MethodChannel` 로 등록하고, 권한 결과는 `onRequestPermissionsResult` 에서 넘긴다. 메서드:
  - `requestAccess` → bool (블루투스 연결·검색 권한)
  - `readBackup` → `{model, bytes}` (페어링·연결·파일 읽기를 한 번에). 오류 코드 `denied`·`disabled`·`notFound`·`notPaired`·`busy`·`protocol`
  - 페어링 단계와 조각 읽기 순서는 관찰 기록으로 정한다
- 저장: 백업 폴더(`SlotBackupStore` 와 같은 폴더)에 `camera-<기종>-<UTC 시각>.dat` 로 원본 바이트만 둔다. 같은 이름이면 덮어쓰지 않고 실패로 알린다. 자동으로 지우지 않는다. USB 슬롯 백업(`slots-*.json`)의 목록·복원에는 넣지 않는다(7a 는 읽기만)
- 화면: 사용자 설정 탭에 "블루투스로 백업 읽기"(Android). 받은 파일 이름과 크기를 로그에 남긴다
- 도구: `tool/backup_diff.dart` — 두 `backup.dat` 의 다른 바이트 위치를 출력한다
- 시험: 가짜 채널로 페어링 상태·읽기 조각 이어 붙이기·크기 검사

## NOT Building (지금)
- 블루투스 복원·슬롯 쓰기(7b)
- macOS 블루투스, Wi-Fi PTP/IP

## Risks
| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| 관찰 기록 없이는 읽기 절차를 확정할 수 없다 | H | H | 7a 착수 조건으로 둔다 |
| 백업 파일이 암호화·서명돼 있다 | M | H | 차이 도구로 먼저 확인한다. 서명이면 7b 를 접는다 |
| XApp·다른 앱이 카메라를 잡고 있으면 연결이 안 된다 | M | L | 안내 문구 |
