# 개발 도구 연결 상태 — 2026-09-19

## 결정

Flutter 개발·Firebase 진단 도구를 먼저 연결하고, 다음 검증 단계에서 클라우드 실기기를 활용한다. 생활 동반자 제품 방향, 캐릭터, 사용자 반응 검증 후 유료화 순서는 유지한다. MCP 설치를 고객 가치 검증의 증거로 취급하지 않는다.

## 완료한 로컬 설정

- `.codex/config.toml`에 `life_app_dart`, `life_app_firebase` 서버를 등록했다. 이 컴퓨터의 절대 경로가 들어 있으므로 `.git/info/exclude`에서 해당 파일만 제외했다. 공용 Codex 설정은 변경하지 않았다.
- Dart는 기존 Flutter 3.35.3 SDK를 사용한다. Firebase는 기존 Firebase CLI 14.19.1을 Node 22.17.1로 실행한다. 추가 패키지 설치나 SDK 업그레이드는 하지 않았다.
- Firebase MCP는 Firestore·Crashlytics 기능 그룹과 기본 기능을 로드하며, Codex 설정에서는 서버가 읽기 전용으로 표시한 21개 도구만 허용한다. 이는 Codex의 도구 노출 제한이며 계정의 IAM 권한 자체를 변경한 것은 아니다.
- `.firebaserc`에 기존 설정과 일치하는 dev/staging/prod 별칭을 추가했다. 기본 CLI 대상은 `life-app-dev`다. 이 파일은 이후 Firebase CLI 명령의 기본 대상에도 영향을 준다. 앱의 flavor 설정을 바꾸지는 않는다.

## 검증 결과와 한계

| 대상 | 확인 결과 |
|---|---|
| Dart MCP | 별도 MCP 클라이언트로 초기 연결 및 도구 19개 조회 성공 |
| Firebase MCP | 초기 연결 및 도구 32개 조회 성공; Codex 허용 목록은 이 중 21개 |
| Firebase 인증/대상 | 기존 로그인으로 개발 프로젝트 접근 확인; MCP `firebase_get_project`가 `life-app-dev`, `ACTIVE` 반환 |
| 설정 구문 | Python `tomllib`로 프로젝트 MCP 설정 파싱 성공 |
| Figma | 플러그인 설치·활성화 확인. 현재 대화 도구 목록에 Figma 작업 도구가 없어 계정/파일 읽기는 미확인 |
| Codex 런타임 반영 | 설정 파일 작성과 별도 클라이언트 검증 완료. 현재 대화에서 새 MCP 도구 호출은 미확인; 앱의 MCP 서버 목록에서 재시작·연결 상태 확인 필요 |

로컬 `codex mcp --help`는 종료 코드 137로 끝나 CLI 등록 대신 공식 문서가 지원하는 프로젝트 설정 파일 방식을 사용했다. CLI 자체의 종료 원인은 이번 범위에서 확정하지 않았다. Firebase CLI의 `mcp --help` 미지원과 MCP 서버 연결 성공은 별개다.

이번 변경에는 앱 기능 수정이 없어 앱 테스트를 반복하지 않았다. Firestore 접근 오류 해결, Crashlytics 수집 성공, Figma 디자인 생성, 클라우드 기기 테스트 완료를 뜻하지 않는다. 배포·원격 데이터 변경·결제 설정 변경은 하지 않았다.

## 다음 실행 순서

1. Codex MCP 서버를 다시 로드하고 Dart의 프로젝트 roots를 이 저장소에 연결한다. 실행 중인 Flutter 앱 관찰은 해당 실행 세션의 Dart Tooling Daemon 연결도 필요하다.
2. 개발 프로젝트의 실제 규칙·앱 설정·실패 경로를 읽어 기존 Firestore permission-denied 원인을 조사한다. 관리자 조회 성공만으로 앱 사용자 권한이 정상이라고 결론 내리지 않는다.
3. 기존 Flutter integration test를 Test Lab용 Android instrumentation / iOS XCTest 패키지로 구성한다. 실제 실행 전 프로젝트 권한·할당량·비용 조건을 확인한다.
4. 클라우드에서 자동화 가능한 검증을 진행하되, 야간 알람·실제 음량·재부팅·배터리 관찰은 별도 실기기 체크리스트에 남긴다.
5. Figma 도구가 노출되면 기존 디자인 자료와 연결해 화면·컴포넌트를 관리한다. 설치 확인만으로 새 파일을 만들거나 기존 파일을 변경하지 않는다.

## 근거

- [OpenAI 공식 MCP 설정](https://developers.openai.com/codex/mcp)
- [Dart/Flutter AI 개발 도구](https://docs.flutter.dev/ai/get-started)
- [Firebase MCP](https://firebase.google.com/docs/ai-assistance/mcp-server)
- [Flutter Test Lab 통합 테스트](https://firebase.google.com/docs/test-lab/flutter/integration-testing-with-flutter)
- [Android Device Streaming](https://developer.android.com/studio/run/android-device-streaming)
- [기존 관찰 진행표](../strategy/2026-09_lifebuddy_first_observation_runbook.md)
