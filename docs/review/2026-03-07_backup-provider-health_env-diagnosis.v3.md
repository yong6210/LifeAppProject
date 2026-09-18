# Backup Health Environment Diagnosis

- Status: `blocked`
- Reason: No BigQuery source match found
- Account: `yong6gi@gmail.com`
- Active Project: `life-app-dev`
- Target Project: `life-app-prod-8b6e4`
- Projects Scanned: `life-app-dev,life-app-ed218,life-app-prod-8b6e4`
- Locations: `US,asia-northeast3`
- Cross Discovery Matched Projects: `0`
- Enumeration Projects With events_* Tables: `0`
- Analytics Admin Probe: `error`
- Analytics Admin Message: Request had insufficient authentication scopes.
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
3. Re-run discovery and health-check scripts after export visibility is confirmed.
