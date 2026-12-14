# 블루투스 조사 (6단계)

결론: **부분 가능.** X-T5 의 블루투스로 슬롯 값 하나를 바꾸는 명령은 공개 자료에 없다. 다만 카메라 전체 설정 백업 파일(`backup.dat`)을 블루투스로 읽고 되돌려 쓰는 길이 있고, 다른 앱이 이 길로 슬롯을 쓴다. 이 길을 쓰려면 X-T5 백업 파일 안의 슬롯 위치와 파일 전송 절차를 실기기 관찰로 알아내야 한다.

조사일: 2026-10-23. 방법: 공개 저장소의 코드와 문서, 설치된 Community for Fuji 1.9.10 의 문자열과 번역 파일(실행·디컴파일·통신 관찰은 하지 않음).

## 다시 조사 (2026-12-14)

공개 저장소의 문서와 코드만 읽었다(실행·실기기 확인 없음). 바뀐 점:

- **파일 받기·보내기 절차가 공개됐다.** [maam00/fujikit](https://github.com/maam00/fujikit)(MIT, 2026-11-30 공개, 2026-12-07 갱신)의 `docs/FUJIFILM-PROTOCOL.md` §3.6·3.7 에 블루투스 백업 받기와 복원 보내기의 특성 UUID, 120바이트 조각, 합계, 상태 값이 있다. 받은 파일은 zlib 로 묶여 있고(풀면 X100VI 는 70,524 바이트), 같은 파일을 USB(`GetObject(0)`)로도 받는다. X100VI 펌웨어 1.10 에서 받기와 "고치지 않은 파일 되돌려 보내기"를 실기기로 확인했다고 한다
- **고친 파일을 블루투스로 보내는 것은 아직 실험이다.** fujikit 은 X100VI 에서 한 번 성공(C7 이름이 바뀜, 전원 껐다 켜기 확인 없음)했을 뿐이고 실제 쓰기는 막아 두었다. 고친 파일을 USB 로 보내는 것(`SendObjectInfo`·`SendObject`)은 X100VI 1.31 에서 확인했다고 한다
- **X-T5 파일 형식 단서**: 슬롯은 파일의 마지막 0x400 블록 일곱 개, 이름은 블록 +`0x1CF`, 검사 합계는 `0xE8` 의 아래 16비트(렌즈 구역 제외, 상수 `0xF936` 더함). 출처는 helios(KyleOndy/dotfiles `nix/pkgs/helios`, MIT)를 fujikit 이 옮겨 적은 것이다. 슬롯 안 값마다의 위치는 X-T5 로 정리된 것이 없다
- **X-T5 펌웨어 4.30 부터 블루투스가 보안 방식**(OS 페어링 + 6자리 번호 확인)으로 바뀌었다(fujikit, 후지 릴리스 노트 인용). 7a 를 하려면 이 방식의 페어링부터 구현해야 한다
- **USB 를 꽂은 채로는** 블루투스 백업이 "바쁨"으로 답한다는 관찰이 있다(X100VI, 원인은 가설)
- 다른 앱: Filmsim, Fuji Recipes 가 블루투스로 슬롯을 쓴다고 알린다(각 앱 소개 기준). [daveroz/Fuji_Remote](https://github.com/daveroz/Fuji_Remote)(Android, MIT, X100VI)는 블루투스 백업·복원은 하고, 슬롯 쓰기는 USB 로만 한다

그래서 7a(블루투스로 백업 읽기)는 관찰 기록 없이도 공개 절차로 시작할 수 있다. 7b(블루투스로 슬롯 쓰기)는 X-T5 슬롯 안 값의 위치가 필요하므로 여전히 실기기 관찰(백업 두 벌 비교)이 먼저다. 백업 두 벌은 USB(`GetObject(0)`)로도 받을 수 있어, 아래 HCI 기록 절차 대신 앱에 "USB 로 설정 파일 받기"를 먼저 넣는 길도 있다.

## 후지 카메라의 블루투스가 하는 일

| 기능 | 근거 |
|---|---|
| 페어링(구형·보안 방식) | furble `FujifilmSecure.cpp`, libfuji `lib/bluetooth.c` |
| 위치·시각 보내기 | furble 의 geotag 서비스, libfuji 의 time 특성 |
| 원격 셔터 | furble 의 shutter 서비스 |
| Wi-Fi SSID·비밀번호 받기 | libfuji 의 `CHR_UNKNOWN1_SSID`·`_PASSWORD` |
| 파일 읽기(백업 `backup.dat`, 장비 상태 JSON) | libfuji 의 `SVC_BACKUPS`(`af854c2e-…`). 파일 정보 예: 이름 `backup.dat`, 크기 `0x827c`(33,404 바이트). 읽기 절차는 libfuji 에 구현돼 있지 않다 |

설정 변경과 사진 전송은 Wi-Fi 의 PTP/IP(카메라 `192.168.0.1:55740`)로 한다(Fudge 개발 기록). Wi-Fi 로 슬롯 값을 쓸 수 있는지는 공개 자료에 없다. fujifilm-ptp-reference 는 Wi-Fi 와 블루투스를 다루지 않는다.

## 다른 앱이 블루투스로 슬롯을 쓰는 방식

- **FUJIFILM XApp**: 카메라 설정 백업·복원(전체 설정 한 벌)
- **Community for Fuji 1.9.10**: "블루투스로 레시피 설치(베타)". 번역 파일과 문자열로 본 동작:
  - 쓰기 전에 카메라 전체 설정을 휴대폰에 백업하고, 백업 파일의 슬롯 표를 고쳐 복원한다
  - 레시피 하나에 약 10초, 세트(키트)는 한 번에 보낸다
  - X-T50 만 검증됐고 X-T5 를 포함한 X-Trans V·IV 는 베타다
  - 기종별 슬롯 표를 다 알아내지 못한 기종은 읽기 전용으로 둔다
  - X-Pro3·X-T4 이전 기종과 구형 Camera Remote 전용 기종은 블루투스로 설정을 보낼 수 없다
  - 문자열에 백업 파일 형식 표식(`backup magic`, `verified backup code`)과 조각 단위 복원(`restore NOT accepted: chunk …`)이 있다

## 쓸 수 있는 길

| 길 | 가능성 | 필요한 것 | 위험 |
|---|---|---|---|
| A. 블루투스로 백업 읽기 → 슬롯 표 고치기 → 복원 | 있음(다른 앱이 한다) | 파일 서비스 읽기·쓰기 절차, X-T5 `backup.dat` 의 슬롯 위치와 검증 코드 | 잘못 고치면 카메라 전체 설정이 바뀐다. 복원 전 백업 필수 |
| B. Wi-Fi PTP/IP 로 지금 USB 와 같은 속성 쓰기 | 모름 | PTP/IP 연결(공개), 무선 모드에서 슬롯 속성이 열리는지 | 실기기로만 확인된다 |
| C. 지금처럼 USB | 됨 | — | — |

## 실기기 관찰 절차 (A 를 위해)

갤럭시 S26 울트라와 X-T5, FUJIFILM XApp 으로 한다. 관찰 기록에는 기기 주소가 들어 있으므로 저장소에 올리지 않는다.

1. 휴대폰 개발자 옵션에서 "블루투스 HCI 스누프 로그"를 켜고 블루투스를 껐다 켠다
2. XApp 에서 카메라 설정 **백업**을 한 번 한다
3. 카메라에서 C1 의 값 하나(예: 하이라이트 0 → +1)만 바꾸고, 다시 **백업**한다
4. XApp 에서 첫 백업을 **복원**한다
5. 휴대폰에서 버그 리포트를 만들어(`adb bugreport` 또는 개발자 옵션) `btsnoop_hci.log` 를 꺼낸다
6. XApp 이 백업 파일을 밖으로 내보내는지는 확인하지 못했다. 두 `backup.dat` 는 관찰 기록 안의 파일 전송 내용을 이어 붙여 다시 만든다. 다시 만들 수 없으면 7a 구현 뒤 이 앱의 "블루투스로 백업 읽기"로 두 벌을 받는다
7. 두 백업 파일의 차이로 C1 하이라이트 위치를, 관찰 기록으로 파일 읽기·복원 절차를 찾는다

## 출처

- [gkoh/furble](https://github.com/gkoh/furble) — 후지 블루투스 원격 셔터, 서비스·특성 UUID
- [petabyt/libfuji](https://github.com/petabyt/libfuji) — 후지 USB·Wi-Fi·블루투스 라이브러리, 파일 서비스 메모
- [Fudge 1년 기록](https://danielc.dev/blog/fudge1/) — Wi-Fi PTP/IP
- [zgrimz/fujifilm-ptp-reference](https://github.com/zgrimz/fujifilm-ptp-reference) — USB 슬롯 쓰기 참고서(무선은 범위 밖)
- `docs/analysis.md` — Community for Fuji 구조 분석
- [maam00/fujikit](https://github.com/maam00/fujikit) — 블루투스 백업·복원 절차, 설정 파일 형식, X-T5 단서(helios 인용)
- [daveroz/Fuji_Remote](https://github.com/daveroz/Fuji_Remote) — Android 블루투스 백업·복원(X100VI)
