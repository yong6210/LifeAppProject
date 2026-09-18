# Backup Health Unblock Preflight Summary

- Generated At (UTC): `2026-03-08T15:12:29Z`
- Overall Status: `blocked`
- Projects: `life-app-dev,life-app-ed218,life-app-prod-8b6e4`
- Locations: `US,asia-northeast3`
- Target Project: `life-app-prod-8b6e4`

## Readiness

- github_auth_status: `authenticated`
- diagnosis_status: `blocked`
- diagnosis_reason: No BigQuery source match found (region metadata permission denied)
- oauth_token_probe_status: `ok`
- oauth_token_scopes_csv: `https://www.googleapis.com/auth/analytics.readonly,https://www.googleapis.com/auth/cloud-platform`
- oauth_has_analytics_readonly: `true`
- oauth_has_analytics_edit: `false`
- ga4_bigquery_links_status: `not_linked_or_unavailable`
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

- `bq_region_metadata_permission_denied`
- `bq_transfer_configs_not_found`
- `bq_source_unresolved`

## Next Actions

- `grant_bigquery_metadata_permissions`
- `confirm_ga4_export_destination`
- `rerun_preflight_after_fixes`

## Artifacts

- measurement: `docs/review/2026-03-08_backup-provider-health_preflight_measurement-ids.md` / `docs/review/2026-03-08_backup-provider-health_preflight_measurement-ids.json`
- diagnosis: `docs/review/2026-03-08_backup-provider-health_preflight_env-diagnosis.md` / `docs/review/2026-03-08_backup-provider-health_preflight_env-diagnosis.json`
- cross dataset-candidate discovery: `docs/review/2026-03-08_backup-provider-health_preflight_bq-cross.dataset-candidates.json`
- summary json: `docs/review/2026-03-08_backup-provider-health_preflight_summary.json`
