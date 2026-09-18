# Backup Health Environment Diagnosis

- Status: `blocked`
- Reason: No BigQuery source match found (BigQuery link exists but export dataset not yet visible)
- Account: `yong6gi@gmail.com`
- Active Project: `life-app-dev`
- Target Project: `life-app-prod-8b6e4`
- Projects Scanned: `life-app-dev,life-app-ed218,life-app-prod-8b6e4`
- Locations: `asia-northeast3,US,asia-northeast1,EU`
- Cross Discovery Matched Projects: `0`
- Enumeration Projects With events_* Tables: `0`
- OAuth Token Probe: `ok`
- OAuth Token Message: token scopes resolved
- OAuth Token Source: `application_default`
- OAuth Token Scopes: `https://www.googleapis.com/auth/analytics.readonly,https://www.googleapis.com/auth/cloud-platform`
- OAuth Scope analytics.readonly: `true`
- OAuth Scope analytics.edit: `false`
- OAuth Scope cloud-platform: `true`
- OAuth Scope bigquery: `false`
- Analytics Admin Probe: `ok`
- Analytics Admin Message: accountSummaries call succeeded
- Firebase Analytics Details: `ok`
- Firebase Analytics Property ID: `507768467`
- Firebase Analytics Account ID: `370630755`
- Firebase Dataset Candidate: `analytics_507768467`
- Firebase Analytics Message: analyticsDetails resolved
- GA4 BigQuery Links Probe: `ok`
- GA4 BigQuery Links Count: `1`
- GA4 BigQuery Link Projects: `projects/345179516231`
- GA4 BigQuery Link Names: `properties/507768467/bigQueryLinks/gG6MZ8K-T_CmOZ_rS-ZjRw`
- GA4 BigQuery Links Message: bigQueryLinks resolved
- BQ Transfer Config Probe: `empty`
- BQ Transfer Config Total: `0`
- BQ Transfer Config Locations: ``
- BQ Transfer Config Sources: ``
- BQ Transfer Config Datasets: ``
- BQ Transfer Config Message: no transfer configs in candidate locations
- BQ Region Metadata Probe: `ok` (`asia-northeast3`)
- BQ Region Metadata Message: project metadata query succeeded
- GitHub Auth: `authenticated`
- GitHub Auth Message: gh auth session is active

## Enabled Services (Filtered)

```
analyticsadmin.googleapis.com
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
