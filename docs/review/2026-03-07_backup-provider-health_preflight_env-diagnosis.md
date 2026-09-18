# Backup Health Environment Diagnosis

- Status: `blocked`
- Reason: No BigQuery source match found (analytics scope missing + region metadata permission denied)
- Account: `yong6gi@gmail.com`
- Active Project: `life-app-dev`
- Target Project: `life-app-prod-8b6e4`
- Projects Scanned: `life-app-dev,life-app-ed218,life-app-prod-8b6e4`
- Locations: `US,asia-northeast3`
- Cross Discovery Matched Projects: `0`
- Enumeration Projects With events_* Tables: `0`
- OAuth Token Probe: `ok`
- OAuth Token Message: token scopes resolved
- OAuth Token Scopes: `https://www.googleapis.com/auth/accounts.reauth,https://www.googleapis.com/auth/appengine.admin,https://www.googleapis.com/auth/cloud-platform,https://www.googleapis.com/auth/compute,https://www.googleapis.com/auth/sqlservice.login,https://www.googleapis.com/auth/userinfo.email,openid`
- OAuth Scope analytics.readonly: `false`
- OAuth Scope analytics.edit: `false`
- OAuth Scope cloud-platform: `true`
- OAuth Scope bigquery: `false`
- Analytics Admin Probe: `error`
- Analytics Admin Message: Request had insufficient authentication scopes.
- Firebase Analytics Details: `ok`
- Firebase Analytics Property ID: `507768467`
- Firebase Analytics Account ID: `370630755`
- Firebase Dataset Candidate: `analytics_507768467`
- Firebase Analytics Message: analyticsDetails resolved
- GA4 BigQuery Links Probe: `error`
- GA4 BigQuery Links Count: `0`
- GA4 BigQuery Link Projects: ``
- GA4 BigQuery Link Names: ``
- GA4 BigQuery Links Message: Request had insufficient authentication scopes.
- BQ Transfer Config Probe: `empty`
- BQ Transfer Config Total: `0`
- BQ Transfer Config Locations: ``
- BQ Transfer Config Sources: ``
- BQ Transfer Config Datasets: ``
- BQ Transfer Config Message: no transfer configs in candidate locations
- BQ Region Metadata Probe: `permission_denied` (`US`)
- BQ Region Metadata Message: BigQuery error in query operation: Error processing job life-app- prod-8b6e4:bqjob_r593f96c8a155b394_0000019ccdae996a_1: Access Denied: Table life-app-prod-8b6e4:region-us.INFORMATION_SCHEMA.TABLES: User does not have permission to query table life-app-prod-8b6e4:region- us.INFORMATION_SCHEMA.TABLES, or perhaps it does not exist.
- GitHub Auth: `missing`
- GitHub Auth Message: Run gh auth login or set GH_TOKEN/GITHUB_TOKEN

## Enabled Services (Filtered)

```
analyticshub.googleapis.com
bigquery.googleapis.com
bigqueryconnection.googleapis.com
bigquerydatapolicy.googleapis.com
bigquerydatatransfer.googleapis.com
bigquerymigration.googleapis.com
bigqueryreservation.googleapis.com
bigquerystorage.googleapis.com
firebase.googleapis.com
firebaseappdistribution.googleapis.com
firebaseextensions.googleapis.com
firebasehosting.googleapis.com
firebaseinstallations.googleapis.com
firebaseremoteconfig.googleapis.com
firebaseremoteconfigrealtime.googleapis.com
firebaserules.googleapis.com
```

## Next Action

1. Verify GA4 -> BigQuery export link and destination project in console.
2. Ensure dataset metadata is visible to this account.
3. Re-auth for Analytics Admin scopes (`analytics.readonly` or `analytics.edit`) and re-check `ga4_bigquery_links_probe`.
4. Configure GitHub auth (`gh auth login` or `GH_TOKEN/GITHUB_TOKEN`) before manual gate.
5. Re-run discovery and health-check scripts after export visibility is confirmed.
