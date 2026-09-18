# Backup Health Auth Prerequisite Check

- Generated At (UTC): `2026-03-08T15:09:56Z`
- Overall Status: `blocked`
- Target Project: `life-app-prod-8b6e4`
- Active Account: `yong6gi@gmail.com`
- Active Project: `life-app-dev`

## Signals

- github_auth_status: `authenticated`
- oauth_token_probe_status: `ok`
- oauth_token_source: `application_default`
- oauth_has_analytics_readonly: `true`
- oauth_has_analytics_edit: `false`
- bq_region_metadata_probe_status: `permission_denied`

## Blockers

- `bq_region_metadata_permission_denied`

## Next Actions

- `grant_bigquery_metadata_permissions`
- `run_full_preflight`

