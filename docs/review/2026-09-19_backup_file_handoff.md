# 로컬 백업 저장·시스템 파일 선택 수정

2026-09-19. 선행 [프로세스 삭제·오디오 검사](2026-09-19_process_deletion_and_audio.md)의 시스템 공유/파일 선택 미검증 항목을 확인했다. 새 서버·유료 API·플러그인을 도입하지 않았다.

## 발견과 수정

1. 설치된 file_picker 8.3.7의 Android 코드는 확장자를 시스템 MIME 목록으로 변환한다. `.lifeappbackup`은 변환되지 않아 선택창을 열기 전에 `Unsupported filter` 오류가 발생했다. 전용 Android API 34 가상기기에서 기존 호출을 실제 재현했다. 복구는 `FileType.any`로 파일을 선택한 뒤 기존 크기 제한·manifest·AES-GCM 검증을 통과하도록 변경했다. 확장자를 바꾸거나 일반 파일을 골라도 검증을 생략하지 않는다.
2. Android 기본 공유창에는 Nearby Share, Drive, Gmail만 있었고 로컬 저장 항목이 없었다. 기본 백업 버튼을 **파일로 백업 저장**으로 바꾸고 시스템 저장창을 사용한다. 모바일 플러그인에 암호화된 bytes를 전달하며 Android content URI를 일반 파일 경로처럼 다시 열지 않는다. 데스크톱은 선택한 경로에 직접 쓴다. **다른 앱으로 공유**는 별도 선택으로 유지한다.
3. 앱 임시 폴더에 파일을 만들자마자 마지막 백업 날짜·성공 내역·streak가 갱신되던 처리를 분리했다. 저장/공유 후 사용자가 목적지의 파일 보관을 확인해야 `recordConfirmedBackup`이 성공 기록을 남긴다. 취소·공유 실패·미확인은 날짜를 갱신하지 않는다. 공유 API의 `success`도 영구 저장 보장은 아니며 `unavailable`도 자동 성공으로 취급하지 않는다. 이 확인은 사용자 진술이며 앱이 외부 파일의 장기 보존을 검증했다는 뜻이 아니다.
4. share_plus 12.0.1이 요구하는 iPad popover 위치를 전달한다. 복구 코드 화면이 닫힌 뒤 현재 레이아웃에서 구하고 화면 안으로 제한한다. 화면이 사라졌거나 위치가 없으면 공유를 중단한다. iPad 시스템 팝오버 자체의 실행 검사는 이번에 하지 않았다.

기존 버전에서 생성한 성공 내역/날짜는 마이그레이션으로 지우거나 새 확인 기록으로 바꾸지 않았다. 과거 내역은 외부 보관의 증거가 아니며 필요한 백업은 다시 확인한다. 원래 백업 범위(DB 기록만, 일기·녹음·내부 일정·진행 중 타이머 제외)와 복구 코드 분실 시 복구 불가 조건은 유지한다.

## 검증

- 관련 테스트 **28 통과**: 로컬 저장/취소, 공유 결과 세 상태 × 보관 확인 여부, 공유 실패와 기존 날짜 보존, 화면 이탈, 선택기 필터, 암호화/복구 검증, 복구 코드 입력.
- 전체 단위/위젯 **355 통과, 기존 skip 1**. 분석 **지적 0**.
- 일반 Android APK·iOS 시뮬레이터 빌드 통과. 마지막 iOS 설정은 `lib/main.dart`이며 QA define이 없다. [검증 발췌](artifacts/2026-09-19-backup-handoff/verification.txt). iPhone 실기기 설치/서명 검사는 아니다.
- Android 실제 시스템 창: 기존 필터 오류 재현 → 공유창 표시/취소 → Downloads에 파일 저장 → 방금 저장한 파일을 시스템 선택창으로 선택 → 실제 암호화 해제 후 합성 bytes 복원 **통과**.
- Downloads의 결과 파일 260 bytes와 앱이 만든 암호화 원본이 바이트 단위로 같음을 별도 확인했다. 호스트가 미리 넣은 별도 fixture를 복구 대상으로 선택한 것이 아니다.
- 원자료: [Android 결과](artifacts/2026-09-19-backup-handoff/android/verification.json), [저장](artifacts/2026-09-19-backup-handoff/android/save.json), [복구](artifacts/2026-09-19-backup-handoff/android/restore.json), [기존 오류](artifacts/2026-09-19-backup-handoff/android/legacy-filter.json). 시스템 창 이미지·UI XML도 같은 폴더에 있다.

이번 네이티브 probe는 `tool/backup_handoff_qa_app.dart`다. 실 서비스/controller/plugin을 호출하되 **DB 경계는 메모리의 합성 bytes**다. 복구 코드와 보관 확인 답변은 시험 실행기가 공급했다. 일반 앱의 코드 수동 입력·저장 확인 팝업·실제 Isar 덮어쓰기까지 이어진 사람의 전체 여정으로 계산하지 않는다. 실제 DB 복구는 선행 검사 결과와 구분한다. 외부 사람/이메일/클라우드로 파일을 전송하지 않았다.

## 재현 및 배포 구분

```sh
tool/flutterw build apk --debug --flavor dev --dart-define=FLAVOR=dev --dart-define=LIFEAPP_HANDOFF_QA=true --target tool/backup_handoff_qa_app.dart --no-pub
```

전용 가상기기에서만 설치한다. 실행기는 일반 DB를 열지 않지만 앱 문서/캐시에 합성 시험 파일을 기록한다. 공개 시험 코드로 만든 파일이므로 개인 자료에 사용하지 않는다. 화면의 `Save file locally`로 Downloads에 저장한 다음 `Restore through real picker`에서 해당 파일을 선택한다. `Probe old extension filter`는 기존 오류 재현용이다. `Open real share sheet`에서는 취소만 검사한다.

QA APK: `build/qa/backup-handoff-dev.apk`. 참여자에게 주지 않는다. 일반 관찰용 APK는 `build/observation/lifeapp-observation-dev-20260919-backup.apk`, 진입점은 `lib/main.dart`이며 QA 플래그가 없다. [식별 manifest](artifacts/2026-09-19-backup-handoff/observation_apk_manifest.json)를 기준으로 한다. 이전 관찰 APK는 덮어쓰지 않았다.

## 남은 항목과 다음 순서

- iPhone/iPad 실제 저장·공유·선택창 조작, 이름 변경, 저장 공간 부족, 파일 제공자 오류, 프로세스 종료 후 재시도.
- 실기기에서 사람이 복구 코드를 별도 보관하고 재입력하는 전체 여정. 파일은 이 앱의 자체 폴더 밖에 보관해야 앱 제거에도 남는다. 같은 휴대폰에만 보관한 파일은 기기 분실에 대비한 백업이 아니다.
- [첫 관찰 실행 카드](../strategy/2026-09_lifebuddy_first_observation_runbook.md)의 D1~D4 실기기 확인 뒤 H1/H2 사용자 관찰. 이번 수정으로 제품 수요·재사용·유료화가 검증됐다고 표시하지 않는다.

새 분야 기능을 늘리기보다 남은 기기 신뢰성과 실제 공부 구성 선택의 수고를 확인한다. 실기기/참여자 자료가 없는 부분은 합성 응답으로 채우지 않는다.

사용한 Android 전용 가상기기는 종료했다. 새 커밋·푸시·배포·모집 연락은 하지 않았다.

## 후속: 저장 이름 변경·오류 재시도

파일 저장창에서 이름을 바꿔도 완료 확인 안내에는 최초 생성 이름을 표시하던 문제를 수정했다. 로컬 저장 후에는 플러그인이 반환한 파일 이름만 사용한다. 설치된 Android file_picker 8.3.7은 반환값의 상위 경로를 Downloads로 조합하므로 그 전체 경로를 실제 저장 위치라고 안내하지 않는다. iOS 8.3.7 구현은 선택 결과 URL의 path를 반환한다. 공유 대상 앱 안에서 다시 이름을 바꾸는 경우에는 그 이름으로 확인하도록 안내한다.

확인한 범위:

- 관련 단위/위젯 **30 통과**, 분석 **지적 0**. 앞 절의 전체 355개 실행 이후 추가한 저장/복구 실패 재시도 검사는 이번 관련 테스트에 포함됐다. 이번 후속에서 전체 모음은 재실행하지 않았다.
- 한글·공백·%가 들어간 변경 이름이 확인 콜백에 전달되고 전체 경로는 노출되지 않는지 검사했다.
- 네이티브 저장 호출의 오류를 대역으로 주었을 때 이전 백업 날짜 유지, 확인 콜백 미호출, 실패 내역 보존, 다음 시도 성공을 검사했다. 실제 저장 공간을 소진시킨 검사는 아니다.
- 파일 제공자 오류와 일반 텍스트 파일 선택 시 현재 기록 유지, 복구 동의 화면 미진입, 유효한 파일로 재시도 시 복구를 검사했다.

iPhone/iPad 시스템 UI 조작을 위한 Computer Use 호출은 두 번 모두 macOS 접근성·화면 기록 권한 대기로 끝났다. 화면 조작·저장·선택·공유 완료를 수행하지 않았으며, 앞 절의 iOS 미검증 항목은 그대로 남는다. 권한 대기를 플랫폼 동작 실패로 집계하지 않는다. 이번 후속에서는 가상기기를 새로 생성하거나 초기화하지 않았다.

후속을 반영한 일반 Android APK: `build/observation/lifeapp-observation-dev-20260919-backup-fix.apk`. [최신 식별 기록](artifacts/2026-09-19-backup-handoff/followup/observation_apk_manifest.json), SHA-256 `fb7b4914eb45c4f4596f98357291ad7365037cab02c3bb7d84154d30b1f343e3`. 앞 절의 기존 APK는 보존했다.

후속 Android 일반 앱과 iOS 시뮬레이터 빌드도 통과했다. 마지막 iOS 설정은 일반 진입점이며 QA 플래그가 없다. [후속 검증 기록](artifacts/2026-09-19-backup-handoff/followup/verification.txt).
