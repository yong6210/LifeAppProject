# 보상 원격 경로 롤아웃 가드레일 계획서 (2026-03-07)

Status: Draft (Waiting Approval)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/community_challenges.md`
- `lib/services/engagement/engagement_store.dart`
- `lib/services/engagement/reward_store.dart`
- `lib/services/remote_config/remote_config_service.dart`
- `lib/providers/remote_config_providers.dart`

## 목표
- 커뮤니티 보상 원격 호출 경로를 단계적으로 롤아웃할 수 있는 제어 장치를 추가한다.
- 운영 장애 시 로컬 fallback 허용 범위를 안전하게 제한한다.
- fallback 제거 시점을 코드/문서에 명시해 기술부채가 무기한 유지되지 않도록 한다.

## 범위
### 포함
- Remote Config 기반 보상 원격 경로 플래그 설계/연결
- 환경별 가드레일(운영/스테이징/개발) 정책 문서화
- fallback 제거 윈도우(마감일/삭제 기준) 문서화
- 관련 테스트/검증 케이스 추가

### 제외
- 보상 정책 수치 변경(+15, 45일, 7일)
- 신규 보상 아이템 추가
- Cloud Function 계약 변경

## 플래그 계약 (v1 확정)

### 1) 플래그 키
- `remote_config/app` 문서에 아래 키 추가:
  - `community_rewards_remote_enabled: bool`
    - 기본값: `true`
    - 의미: 커뮤니티 보상 원격 callable 경로 사용 허용
  - `community_rewards_local_fallback_enabled: bool`
    - 기본값: `false`
    - 의미: 원격 실패/비활성 시 로컬 fallback 허용
  - `community_rewards_fallback_until: string(ISO8601)` (선택)
    - 기본값: `null`
    - 의미: fallback 허용 만료 시각 (UTC 권장)

### 2) 런타임 판정 규칙
- 원격 경로 사용 조건:
  - 로그인 사용자
  - `community_rewards_remote_enabled == true`
- 로컬 fallback 허용 조건:
  - `community_rewards_local_fallback_enabled == true`
  - 그리고 `fallback_until`이 없거나 현재 시각이 만료 시각 이전
- 만료 시각 이후에는 fallback 강제 비활성화
- `fallback_until` 파싱 실패 시 fallback 비활성화(안전 기본값)
- Remote Config 미수신/필드 누락 시 기본값으로 판정

### 3) 적용 경로
- `engagement_store.dart`
  - `completeDailyQuest()`
  - `redeemMusicPack()`
  - `redeemRoutineBoostWeek()`
- `reward_store.dart`
  - 초기 원격 동기화/새로고침 경로의 fallback 정책 일치

### 4) 운영 안전장치
- 원격 경로 비활성 시 사용자 액션은 실패로 명확화(묵시적 로컬 성공 금지)
- fallback 허용 시에도 analytics로 `source=local` 유지
- 플래그 미수신 시 기본 정책은 안전한 값 사용

### 5) 운영 정책 고정
- 운영(prod): `remote_enabled=true`, `local_fallback_enabled=false` 유지
- 스테이징/개발: 롤아웃/장애 대응 목적의 임시 fallback 허용 가능
- fallback 허용 시에는 반드시 `fallback_until`을 함께 설정
- 만료 이후에는 fallback 재승인 없이는 재활성화하지 않는다

## 테스트 전략
- 단위 테스트:
  - 플래그 조합별 원격/로컬 판정 테스트
  - fallback 만료 시각 테스트
- 회귀 테스트:
  - 기존 engagement/reward 테스트가 깨지지 않는지 확인
  - analytics 이벤트의 `source` 일관성 확인

## 완료 기준(DoD)
- 플래그로 원격 경로 on/off 및 fallback 허용 기간 제어 가능
- fallback 종료 시 원격 미사용 경로가 자동 차단됨
- 테스트 통과 + 문서(`community_challenges.md`, review 로그) 최신화

## 승인 게이트
- 이 문서는 구현 전 설계 문서다.
- **승인 전에는 코드 수정/테스트 실행 단계로 진행하지 않는다.**
