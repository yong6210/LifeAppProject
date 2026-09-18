# Backup Provider Options Remote Config Snapshot Report (2026-03-07)

Status: Historical Snapshot (Reference Only)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `tool/ops/fetch_backup_provider_options_snapshot.sh`
- `tool/ops/run_backup_provider_snapshot_validation_matrix.sh`
- `tool/ops/validate_backup_provider_options_contract.sh`
- `tool/ops/apply_backup_provider_options_remote_config.sh`
- `docs/review/2026-03-07_backup-provider-options_remote-config_contract.md`
- `docs/review/2026-03-07_backup-provider-options_release-gate_snapshot-validation-summary.md`

## 읽기 순서 (중요)

- 이 문서는 2026-03-07 시점의 **이력 스냅샷**이다.
- Release Readiness gate 판정은 아래 문서를 우선한다.
  - `docs/review/2026-03-07_backup-provider-options_release-gate_snapshot-validation-summary.md`
  - `docs/review/2026-03-07_backup-provider-options_release-gate_contract-validation.*`

## 목적

- 환경별(`dev/staging/prod`) `remote_config/app.backup_provider_options` 실값을 조회한다.
- 조회 결과를 계약 검증 스크립트로 즉시 평가해 payload/rollback 상태를 분류한다.

## 실행 명령

일괄 실행(권장):

```bash
tool/ops/run_backup_provider_snapshot_validation_matrix.sh \
  --prefix 2026-03-07_backup-provider-options
```

개별 실행:

```bash
# dev
tool/ops/fetch_backup_provider_options_snapshot.sh \
  --project life-app-dev \
  --output docs/review/2026-03-07_backup-provider-options_snapshot.life-app-dev.json \
  --validator-input docs/review/2026-03-07_backup-provider-options_validator-input.life-app-dev.json

# staging
tool/ops/fetch_backup_provider_options_snapshot.sh \
  --project life-app-ed218 \
  --output docs/review/2026-03-07_backup-provider-options_snapshot.life-app-ed218.json \
  --validator-input docs/review/2026-03-07_backup-provider-options_validator-input.life-app-ed218.json

# prod
tool/ops/fetch_backup_provider_options_snapshot.sh \
  --project life-app-prod-8b6e4 \
  --output docs/review/2026-03-07_backup-provider-options_snapshot.life-app-prod-8b6e4.json \
  --validator-input docs/review/2026-03-07_backup-provider-options_validator-input.life-app-prod-8b6e4.json
```

검증(dev/staging/prod):

```bash
tool/ops/validate_backup_provider_options_contract.sh \
  --payload-file docs/review/2026-03-07_backup-provider-options_validator-input.life-app-dev.json \
  --mode payload

tool/ops/validate_backup_provider_options_contract.sh \
  --payload-file docs/review/2026-03-07_backup-provider-options_validator-input.life-app-ed218.json \
  --mode payload

tool/ops/validate_backup_provider_options_contract.sh \
  --payload-file docs/review/2026-03-07_backup-provider-options_validator-input.life-app-prod-8b6e4.json \
  --mode payload
```

## 결과 요약

| Project | Snapshot Status | HTTP | Recommended Mode | Contract Validation |
|---|---|---|---|---|
| `life-app-dev` | `found` | `200` | `payload` | `pass` |
| `life-app-ed218` | `found` | `200` | `payload` | `pass` |
| `life-app-prod-8b6e4` | `found` | `200` | `payload` | `pass` |

## 증적 파일

- dev
  - `docs/review/2026-03-07_backup-provider-options_apply.life-app-dev.payload.json`
  - `docs/review/2026-03-07_backup-provider-options_snapshot.life-app-dev.json`
  - `docs/review/2026-03-07_backup-provider-options_validator-input.life-app-dev.json`
  - `docs/review/2026-03-07_backup-provider-options_contract-validation.life-app-dev.json`
  - `docs/review/2026-03-07_backup-provider-options_contract-validation.life-app-dev.md`
- staging
  - `docs/review/2026-03-07_backup-provider-options_apply.life-app-ed218.payload.json`
  - `docs/review/2026-03-07_backup-provider-options_snapshot.life-app-ed218.json`
  - `docs/review/2026-03-07_backup-provider-options_validator-input.life-app-ed218.json`
  - `docs/review/2026-03-07_backup-provider-options_contract-validation.life-app-ed218.json`
  - `docs/review/2026-03-07_backup-provider-options_contract-validation.life-app-ed218.md`
- prod
  - `docs/review/2026-03-07_backup-provider-options_apply.life-app-prod-8b6e4.payload.json`
  - `docs/review/2026-03-07_backup-provider-options_snapshot.life-app-prod-8b6e4.json`
  - `docs/review/2026-03-07_backup-provider-options_validator-input.life-app-prod-8b6e4.json`
  - `docs/review/2026-03-07_backup-provider-options_contract-validation.life-app-prod-8b6e4.json`
  - `docs/review/2026-03-07_backup-provider-options_contract-validation.life-app-prod-8b6e4.md`
- summary
  - `docs/review/2026-03-07_backup-provider-options_snapshot-validation-summary.json`
  - `docs/review/2026-03-07_backup-provider-options_snapshot-validation-summary.md`

## 관찰 결과

- `gcloud services list --enabled --project life-app-prod-8b6e4 --filter='NAME:firestore.googleapis.com'` 결과 `firestore.googleapis.com` 활성 상태 확인.
- dev/staging/prod 모두 `backup_provider_options` payload가 주입되어 `payload` 모드 검증이 통과했다.

## 다음 액션

1. 운영 변경 시 `tool/ops/run_backup_provider_snapshot_validation_matrix.sh` 재실행으로 mode/validation 상태 재확인
2. 릴리즈 전 health-check workflow(BigQuery/Slack) 증적을 handoff 템플릿에 반영
