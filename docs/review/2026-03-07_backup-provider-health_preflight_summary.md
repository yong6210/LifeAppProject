# Backup Health Unblock Preflight Summary

- Generated At (UTC): `2026-03-08T13:42:45Z`
- Overall Status: `blocked`
- Projects: `life-app-dev,life-app-ed218,life-app-prod-8b6e4`
- Locations: `US,asia-northeast3`
- Target Project: `life-app-prod-8b6e4`

## Readiness

- github_auth_status: `missing`
- diagnosis_status: `blocked`
- diagnosis_reason: No BigQuery source match found (analytics scope missing + region metadata permission denied)
- oauth_token_probe_status: `ok`
- oauth_token_scopes_csv: `https://www.googleapis.com/auth/accounts.reauth,https://www.googleapis.com/auth/appengine.admin,https://www.googleapis.com/auth/cloud-platform,https://www.googleapis.com/auth/compute,https://www.googleapis.com/auth/sqlservice.login,https://www.googleapis.com/auth/userinfo.email,openid`
- oauth_has_analytics_readonly: `false`
- oauth_has_analytics_edit: `false`
- ga4_bigquery_links_status: `error`
- ga4_bigquery_links_count: `0`
- ga4_bigquery_link_projects_csv: ``
- bq_transfer_config_probe_status: `empty`
- bq_transfer_config_probe_total: `0`
- bq_transfer_config_probe_datasets_csv: ``
- bq_region_metadata_probe_status: `permission_denied`
- cross_matched_projects(dataset candidates): `0`
- confirmed_dataset: ``
- confirmed_location: ``
- dataset_candidates_csv: `analytics_233339081421,analytics_345179516231,analytics_403475731321,analytics_507730865,analytics_507768467,analytics_507824767`

## Blockers

- `github_auth_missing`
- `analytics_scope_missing`
- `bq_region_metadata_permission_denied`
- `ga4_bigquery_links_probe_error`
- `bq_transfer_configs_not_found`
- `bq_source_unresolved`

## Next Actions

- `configure_github_auth`
- `reauth_with_analytics_scope`
- `grant_bigquery_metadata_permissions`
- `confirm_ga4_export_destination`
- `rerun_preflight_after_fixes`

## Artifacts

- measurement: `docs/review/2026-03-07_backup-provider-health_preflight_measurement-ids.md` / `docs/review/2026-03-07_backup-provider-health_preflight_measurement-ids.json`
- diagnosis: `docs/review/2026-03-07_backup-provider-health_preflight_env-diagnosis.md` / `docs/review/2026-03-07_backup-provider-health_preflight_env-diagnosis.json`
- cross dataset-candidate discovery: `docs/review/2026-03-07_backup-provider-health_preflight_bq-cross.dataset-candidates.json`
- summary json: `docs/review/2026-03-07_backup-provider-health_preflight_summary.json`
