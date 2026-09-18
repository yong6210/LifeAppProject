# Backup Provider Options 관측/알람 기준 (2026-03-07)

Status: Active
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/review/2026-03-07_backup-provider-options_remote-config_contract.md`
- `docs/review/2026-03-07_backup-provider-options_dashboard-runbook.md`
- `lib/services/analytics/backup_provider_config_analytics.dart`
- `lib/providers/backup_providers.dart`

## 목적

- `backup_provider_options` 원격 설정 품질을 운영에서 수치로 추적한다.
- 파싱 실패/기본값 폴백 급증을 조기에 탐지하고 롤백 기준을 고정한다.

## 이벤트 계약

- 이벤트: `backup_provider_config_resolved`
- 주요 파라미터:
  - `status`: `missing` | `invalid_json` | `invalid_shape` | `no_valid_rows` | `parsed` | `parsed_with_drops`
  - `used_default`: `true|false`
  - `raw_count`, `applied_count`, `invalid_count`, `duplicate_count`

## 대시보드 지표

기본 집계 단위: `24h rolling`, 보조 집계: `1h rolling`

1. Parse Success Rate
- 정의: `status in (parsed, parsed_with_drops)` 비율
- 목표: `>= 99.0%` (24h)

2. Default Fallback Rate
- 정의: `used_default=true` 비율
- 목표: `< 1.0%` (24h)

3. Hard Failure Rate
- 정의: `status in (invalid_json, invalid_shape, no_valid_rows)` 비율
- 목표: `< 0.3%` (24h)

4. Row Drop Rate
- 정의: `sum(invalid_count + duplicate_count) / sum(max(raw_count, 1))`
- 목표: `< 2.0%` (24h)

5. Empty Payload Incidence
- 정의: `status=missing` 비율
- 목표: 운영 정책에 따라 고정(초기 rollout 기간에는 허용)

## 알람 임계치

표본 수 조건을 두어 저트래픽 오탐을 줄인다.

Critical (즉시 롤백 검토)
- 조건:
  - 최근 30분 `hard failure` 이벤트 `>= 5건`, 그리고
  - 최근 30분 총 이벤트 `>= 25건` 대비 `hard failure rate >= 20%`
- 조치:
  1) `remote_config/app.backup_provider_options` 즉시 `null` 롤백
  2) 15분 내 재확인, 정상화 전 재배포 금지

Warning (운영자 확인)
- 조건:
  - 최근 24시간 `default fallback rate >= 5%` (총 이벤트 `>= 100`)
  - 또는 최근 24시간 `row drop rate >= 10%` (총 이벤트 `>= 100`)
- 조치:
  1) payload 스키마(`label_key`, `description_key`, 중복 value) 점검
  2) 스테이징에서 동일 payload 재검증 후 재적용

Info (추세 모니터링)
- 조건:
  - 최근 24시간 `parsed_with_drops` 비율 `>= 2%` (총 이벤트 `>= 100`)
- 조치:
  1) 중복/무효 row 원인 분석
  2) 다음 운영 반영 전 payload 정리

## 대응 런북

1. 현상 확인
- 대시보드에서 `status` 분포와 `used_default` 비율을 먼저 확인
- `invalid_json/invalid_shape/no_valid_rows` 중 우세 상태를 식별

2. 즉시 완화
- 계약 문서의 롤백 절차 수행:
  - `backup_provider_options = null`
  - 앱 재조회 후 기본 옵션 복귀 확인

3. 원인 분석
- 최근 변경된 payload 원문 확인
- 스키마 누락/타입 오류/중복 value 여부 점검
- ARB 키 존재 여부(`intl_en.arb`, `intl_ko.arb`) 확인

4. 재적용
- `docs/review/2026-03-07_backup-provider-options_staging-template.json` 기준으로 스테이징 검증
- 24시간 모니터링 후 프로덕션 재적용

## 운영 메모

- 초기 rollout에서는 `status=missing` 비율이 높을 수 있으므로, 정책상 허용 구간을 명시하고 해석한다.
- 알람은 절대 수치와 비율을 함께 사용한다(저볼륨 환경 오탐 방지).
