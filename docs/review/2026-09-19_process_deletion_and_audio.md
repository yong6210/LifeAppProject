# 실행 중 삭제·프로세스 재시작 검사와 반복 오디오 수정

2026-09-19. 선행: [기기 기록 삭제](2026-09-19_local_data_deletion.md). 실기기 연결은 없었으며, 합성 자료를 넣은 전용 가상기기에서 검사했다. 사용자 자료·외부 계정·구독은 변경하지 않았다.

## 이번 검사에서 발견한 문제

소리를 켠 집중 타이머가 화면에서는 줄어들지만, 시작 함수가 끝나지 않았다. `TimerAudioService`가 `just_audio`의 `play()`를 await하고 있었다. 설치된 0.9.44 소스의 계약상 이 Future는 재생 종료·정지·일시정지 시 끝난다. 반복 재생에서는 타이머 시작 함수의 후속 알림 예약·전경 서비스·guard 등록이 계속 대기할 수 있었다. 수면 믹서도 첫 소리의 재생 종료를 기다려 다음 레이어를 시작하지 못하는 구조였다.

오디오 소스·반복 설정·음량 준비는 기다리되 재생 수명의 완료는 별도로 처리하도록 수정했다. 늦은 재생 오류를 처리해 미처리 비동기 오류로 남기지 않는다. 소리 재생 성공·가청성·수면 효과를 보장하는 변경은 아니다. 소스 로딩 오류와 실제 기기 오디오 세션 동작은 별도다.

iOS에서는 생성 WAV의 `data:` URL을 AVPlayer가 열지 못하는 `-11828` 오류도 재현했다. 생성 음원은 앱 캐시의 `timer_audio_cache` 안에 WAV 파일로 기록해 로컬 파일 URL로 재생하도록 바꿨다. 별도 HTTP 서버/프록시를 추가하지 않았고 이 캐시 폴더는 기기 기록 삭제 대상에 포함했다.

새 회귀 검사는 재생 Future가 계속 미완료인 플레이어를 사용한다. 집중음 시작이 반환되는지, 수면음 3개가 모두 시작되는지, 중단·늦은 재생 오류를 처리할 수 있는지 확인한다. 네이티브 Android 검사에서는 수정 전 요청 단계까지 도달하지 못했고, 수정 후 타이머가 실제로 줄고 전경 서비스가 실행된 상태에서 삭제 요청까지 진행됐다.

## 프로세스를 나눈 검사

`tool/local_deletion_process_qa_app.dart`는 일반 앱과 분리된 QA 진입점이다. 명시적 QA 플래그·dev 빌드를 요구하고, 기존 DB·설정·기기 백업 키가 있으면 합성 자료를 덮어쓰지 않는다. 일반 `lib/main.dart`에서 가져오지 않으며 사용자에게 배포하지 않는다.

1. 새 QA 설치에 집중 기록 60초 1건, 버디 경험치 42, 일기·내부 일정·가짜 녹음 파일을 만든다. v2 백업의 합성 자료용 복구 코드는 공개된 시험 상수다.
2. 실제 `app.main()`과 provider/plugin을 사용해 소리 켠 5분 타이머를 실행한다. 삭제 요청은 실제 `LocalDataLifecycle.requestDeletion`에 전달하고 타이머 중단 함수를 사용한다. **계정 화면의 체크박스를 누르는 자동 UI 검사는 아니다.**
3. 요청이 저장된 화면에서 DB/파일이 아직 있고 요청이 남아 있음을 확인한다. 호스트가 OS 프로세스를 끝내고 같은 QA 앱을 새 프로세스로 연다. PID가 달라야 통과한다.
4. 일반 앱 scope 생성 전 삭제 완료, DB/설정/기기 키/지정 파일 제거, 빈 예약 알림 목록을 확인한다. Android는 전경 서비스 종료도 확인한다.
5. 새 온보딩과 빈 DB를 확인한 뒤 보존한 v2 파일을 서비스 경로로 복구한다. 기록 1건·버디 42·현재 기기 ID 보존, 기존 기기 키 불필요, 제외된 일기·진행 중 타이머 미복구, 뒤늦은 중복 기록 없음이 조건이다.

보존 파일은 QA 전용 앱 지원 디렉터리에 둔 복사본이다. 별도 보관한 파일을 모사한 것이며 실제 시스템 공유 화면·파일 선택기·클라우드 전송 검사가 아니다. 가짜 녹음 파일 정리를 확인했고 실제 마이크 녹음은 하지 않았다.

호스트 실행기 `tool/run_local_deletion_process_qa.py`는 지정 이름의 Android 에뮬레이터/iOS 시뮬레이터만 허용하고 기존 앱 설치가 있으면 중단한다. 데이터 초기화·자동 재설치 기능은 없다. 설치부터 요청·종료·재실행·결과 저장까지 재현하며 실패 후에도 시험 타이머 프로세스를 중단한다. 사람이 최근 앱 화면에서 제거하는 동작과 CLI 강제 종료는 구분한다.

## 검증 근거

| 최종 검사 | 결과 |
|---|---|
| 전체 단위/위젯 | **345 통과, 기존 skip 1** |
| 분석 | **지적 0** |
| Android API 34, WAV 파일 방식 | **통과**. 실제 PID 5356 → 5610, 요청 전 타이머 298초·전경 서비스 실행 확인 |
| iOS 18.6 / iPhone 16 Pro 시뮬레이터, WAV 파일 방식 | **통과**. 실제 PID 11443 → 11475, 요청 전 타이머 298초 |
| 삭제 후 v2 복구 | 양쪽에서 기록 1건·버디 경험치 42·현재 기기 ID 보존, 기기 백업 키 없이 복구 |
| 예약 알림 | 양쪽의 요청 전 예약 수 **0**. 실제 전달/기존 예약 취소를 검증한 실행으로 세지 않음 |

최종 원기록은 [Android](artifacts/2026-09-19-process-delete/android-file-audio/verified.json)와 [iOS](artifacts/2026-09-19-process-delete/ios-clean/verified.json)다. 요청 저장/새 온보딩 화면도 각 폴더에 남겼다. 초기 Android 통과 기록은 WAV 파일 방식 전 단계로, 최종 근거와 구분한다.

결과 JSON과 실제 화면은 [검증 폴더](artifacts/2026-09-19-process-delete/)에 보관한다. 플랫폼별 PID·예약 알림 수·백업 복구 결과를 별도로 기록한다. 예약 알림이 원래 0개인 실행은 기존 예약 취소나 잠금 화면 실제 전달의 증거로 세지 않는다.

## 사용자 관찰 준비의 수정

[첫 관찰 실행 카드](../strategy/2026-09_lifebuddy_first_observation_runbook.md)에서 매 빌드마다 덮어써지는 APK 링크를 제거하고 일반 앱의 고정 경로·해시·실제 버전으로 식별하게 했다. 계정·구매·원격 기능 설명도 현재 기본값으로 바꿨다. 실기기 삭제·백업 카드 D8/D9를 추가했으며 가상기기 결과로 ‘실기기 통과’를 채우지 않는다.

실제 고객 문제는 아직 미검증이다. 지금 H1의 최근 경험 인터뷰는 가능하고, D1~D4를 통과한 실기기에서 H2를 진행한다. 처음 보는 참여자에게 삭제·복구까지 시켜 관찰을 복잡하게 만들지 않는다. D8/D9는 개발자가 합성 자료로 먼저 수행할 신뢰성 점검이다. 외부 앱 알림만 불편하다는 기존 답변을 시간 구성 추천의 수요로 바꾸어 세지 않는다.

## 남은 조건

- Android/iPhone 실기기, 사람이 최근 앱 목록에서 닫기, 실행 중 실제 녹음·오디오 세션 종료, 잠금 화면 알림 전달·취소.
- 시스템 공유·파일 선택·복구 코드 보관/재입력, 저장 공간 부족과 삭제 중 강제 종료.
- 실제 참여자 인터뷰·조작·재사용. 이번 작업에서 모집 연락을 보내거나 사용자 응답을 생성하지 않았다.
- iPhone에 설치할 서명·배포 채널 및 장기 베타 조건. 시뮬레이터 앱을 iPhone 설치 파일로 안내하지 않는다.

새 운영 서버·유료 API는 추가하지 않았다. 온라인 삭제·구독 해지·기존 클라우드 청구 해제를 검증한 작업도 아니다.

## 재현 방법

Flutter 3.35.3과 JDK 17의 프로젝트 래퍼를 사용한다. 일반 APK와 QA 실행기의 출력 경로를 구분한다. 기존 앱이 없는 전용 가상기기에서만 실행하며, 호스트 실행기는 기존 설치를 자동으로 지우지 않는다.

```sh
tool/flutterw build apk --debug --flavor dev --dart-define=FLAVOR=dev --dart-define=LIFEAPP_PROCESS_DELETE_QA=true --target tool/local_deletion_process_qa_app.dart --no-pub
python3 tool/run_local_deletion_process_qa.py android --device emulator-5580 --artifact build/app/outputs/flutter-apk/app-dev-debug.apk --output /tmp/new-process-delete-android

tool/flutterw build ios --simulator --debug --flavor dev --dart-define=FLAVOR=dev --dart-define=LIFEAPP_PROCESS_DELETE_QA=true --target tool/local_deletion_process_qa_app.dart --no-pub
python3 tool/run_local_deletion_process_qa.py ios --device <LifeApp-simulator-UUID> --artifact build/ios/iphonesimulator/Runner.app --output /tmp/new-process-delete-ios
```

전체 위젯 테스트와 Flutter 네이티브 빌드는 공용 산출물 경로를 쓰므로 동시에 실행하지 않는다. 이미 설치된 QA 바이너리를 실행하는 호스트 검사에는 재빌드가 없다.

중간 실패도 남긴다. 최초 Android 시도는 반복 오디오 완료 대기 때문에 요청 단계에서 멈췄다. 최초 iOS `--no-codesign` 빌드는 보안 저장소 권한 오류 `-34018`로 중단됐다. 서명을 끄지 않은 시뮬레이터 빌드에서는 보안 저장소 단계를 통과했으나 이어 생성 음원 URL의 `-11828` 오류가 나왔다. WAV 파일 재생으로 수정한 뒤 다시 검사하며 키나 오디오를 건너뛰어 통과시키지 않는다. 전체 테스트 한 차례는 백업 테스트 teardown 때 실제 Isar 파일이 생기는 경합으로 실패했고, fake 백업 서비스와 함께 settings provider도 격리하도록 테스트 구성을 수정했다. 실패를 삭제하거나 성공 인원으로 세지 않는다.

## 일반 관찰용 산출물

- Android: `build/observation/lifeapp-observation-dev-20260919.apk`
- SHA-256: `de4051867f6921356118257dfc4345fe478142d49f23c4df3a9be53c0f833a07`
- 실제 버전·패키지·크기: [manifest](artifacts/2026-09-19-process-delete/observation_apk_manifest.json).
- Android QA 전용 바이너리는 `build/qa/local-deletion-process-dev.apk`이며 SHA-256은 `36686bab90075975b7f313cc25d78ed8e1787db8aadce44420c5f164e434928c`다. 위 일반 앱과 다르며 배포하지 않는다.
- 일반 `lib/main.dart`의 Android APK와 iOS 시뮬레이터 앱 빌드도 통과했다. 마지막 iOS 빌드 설정에서 QA 플래그가 없고 일반 진입점으로 돌아왔음을 확인했다. 실기기 서명·스토어 배포 완료를 의미하지 않는다.
- 검증 발췌: [verification.txt](artifacts/2026-09-19-process-delete/verification.txt).
- iOS 앱 재설치만으로는 시험 키가 사라지지 않아 기존 키 감지 조건에서 한 번 더 중단됐다. 이번에 생성한 전용 QA 시뮬레이터만 초기화하고 최종 검사를 실행했다. 사용자 기기는 초기화하지 않았다.
- 사용한 QA 가상기기는 종료했다. 커밋·푸시·스토어 배포·참여자 연락·새 유료 서비스 도입은 하지 않았다.
