# Backup Health Repo State Snapshot

- Generated At (UTC): `2026-03-08T14:58:36Z`
- Repo: `yong6210/LifeAppProject`
- Workflow: `backup-provider-config-health.yml`

## Required Checks

- Variable BACKUP_HEALTH_GCP_PROJECT: `true`
- Variable BACKUP_HEALTH_BQ_DATASET: `false`
- Variable BACKUP_HEALTH_BQ_LOCATION: `false`
- Variable BACKUP_HEALTH_DRY_RUN: `true`
- Secret GCP_SERVICE_ACCOUNT_KEY: `true`
- Secret BACKUP_HEALTH_SLACK_WEBHOOK_URL: `false`

## Recent Runs

- id=\(.databaseId) status=\(.status) conclusion=\(.conclusion // "") event=\(.event) branch=\(.headBranch // "") url=\(.url)
