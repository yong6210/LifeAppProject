# Backup Provider Options Remote Config 계약 (2026-03-07)

Status: Active
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `lib/services/remote_config/remote_config_service.dart`
- `lib/services/backup/backup_provider_catalog.dart`
- `lib/providers/backup_providers.dart`
- `docs/review/2026-03-07_backup-provider-options_observability.md`
- `docs/review/2026-03-07_backup-provider-options_dashboard-runbook.md`
- `tool/ops/validate_backup_provider_options_contract.sh`
- `tool/ops/fetch_backup_provider_options_snapshot.sh`
- `tool/ops/run_backup_provider_snapshot_validation_matrix.sh`
- `tool/ops/apply_backup_provider_options_remote_config.sh`
- `docs/review/2026-03-07_backup-provider-options_rollback-template.json`

## 목적

- 백업 저장소 선택 옵션을 코드 하드코딩에서 분리하고, 원격 설정으로 안전하게 제어한다.
- 운영 중 파싱 실패/잘못된 데이터가 들어와도 기본 옵션으로 즉시 복구되도록 계약을 고정한다.

## 대상 키

- 문서 경로: `remote_config/app`
- 필드 키: `backup_provider_options`

## 허용 포맷

`remote_config_service`는 아래 두 포맷을 모두 허용한다.

1. JSON 문자열
2. Firestore 배열(List<Map>) 직접 입력

서비스 레이어에서 문자열이 아닌 값은 `jsonEncode` 후 동일 파서로 처리한다.

## 스키마

배열 원소는 아래 구조를 따른다.

```json
{
  "value": "auto",
  "label_key": "backup_provider_auto",
  "description_key": "backup_provider_auto_description"
}
```

필수 항목
- `value` (String, 공백 불가)
- `label_key` 또는 `labelKey` (String, 공백 불가)

선택 항목
- `description_key` 또는 `descriptionKey` (String)

## 값 규칙

- `value`는 로케일 텍스트가 아니라 저장용 canonical 문자열을 사용한다.
- 레거시 별칭(`Auto`, `자동`, `Dropbox`, `OneDrive`, `Device-only export`)은 앱에서 정규화한다.
- 동일 `value`가 중복되면 첫 항목만 유지한다.

## 오류/롤백 규칙

- 필드가 비어 있거나 파싱 실패하면 기본 옵션(`defaultBackupProviderOptions`)으로 폴백한다.
- 배열 내 일부 행이 잘못돼도 유효 행만 반영한다.
- 유효 행이 0개면 기본 옵션으로 폴백한다.

즉시 롤백 방법
1. `backup_provider_options` 값을 삭제하거나 `null`로 설정
2. 앱 재실행/재조회 시 기본 옵션 자동 적용

## 관측 지표(Analytics)

- 이벤트 이름: `backup_provider_config_resolved`
- 발생 시점: `backupProviderOptionsProvider`가 원격 설정 payload를 파싱할 때
- 파라미터:
  - `status`: `missing` | `invalid_json` | `invalid_shape` | `no_valid_rows` | `parsed` | `parsed_with_drops`
  - `used_default`: 기본 옵션 폴백 사용 여부
  - `raw_count`: 원본 배열 원소 수
  - `applied_count`: 최종 적용 옵션 수
  - `invalid_count`: 스키마 불일치/파싱 실패 행 수
  - `duplicate_count`: 중복 value 제거 행 수

## 배포 체크리스트

- [ ] 새 `label_key`/`description_key`가 `intl_en.arb`/`intl_ko.arb`에 모두 존재하는지 확인
- [ ] `value`가 저장 스키마(`Settings.backupPreferredProvider`)와 충돌하지 않는지 확인
- [ ] 스테이징에서 `backupProviderOptionsFromJson` 파싱 로그/표시 확인
- [ ] 롤백 시나리오(키 삭제)에서 기본 옵션 복귀 확인

## 자동 검증 명령

payload 계약 검증:

```bash
tool/ops/validate_backup_provider_options_contract.sh \
  --payload-file docs/review/2026-03-07_backup-provider-options_staging-template.json \
  --mode payload
```

rollback 계약 검증:

```bash
tool/ops/validate_backup_provider_options_contract.sh \
  --payload-file docs/review/2026-03-07_backup-provider-options_rollback-template.json \
  --mode rollback
```

실환경 snapshot 기반 검증(권장):

```bash
tool/ops/fetch_backup_provider_options_snapshot.sh \
  --project life-app-prod-8b6e4 \
  --output docs/review/<date>_backup-provider-options_snapshot.prod.json \
  --validator-input docs/review/<date>_backup-provider-options_validator-input.prod.json

MODE="$(jq -r '.validator_mode_recommended' docs/review/<date>_backup-provider-options_snapshot.prod.json)"
tool/ops/validate_backup_provider_options_contract.sh \
  --payload-file docs/review/<date>_backup-provider-options_validator-input.prod.json \
  --mode "${MODE}"
```

payload 적용(주의):

```bash
tool/ops/apply_backup_provider_options_remote_config.sh \
  --project <gcp-project-id> \
  --mode payload \
  --payload-file docs/review/2026-03-07_backup-provider-options_staging-template.json \
  --response-json docs/review/<date>_backup-provider-options_apply.<project>.json
```

검증 규칙:
- `payload` 모드는 필수 필드 누락/중복 value/비정규(canonical 아님) value/ARB 키 누락 시 실패한다.
- `rollback` 모드는 `null` 또는 필드 삭제 상태만 통과한다.

## 예시 페이로드

- 스테이징 적용 템플릿:
  `docs/review/2026-03-07_backup-provider-options_staging-template.json`

```json
[
  {
    "value": "auto",
    "label_key": "backup_provider_auto",
    "description_key": "backup_provider_auto_description"
  },
  {
    "value": "Google Drive",
    "label_key": "backup_provider_google_drive"
  },
  {
    "value": "other",
    "label_key": "backup_provider_other",
    "description_key": "backup_provider_other_description"
  }
]
```
