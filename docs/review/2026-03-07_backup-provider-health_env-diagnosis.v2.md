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

## Enabled Services (Filtered)

```
1:analyticshub.googleapis.com
4:bigquery.googleapis.com
5:bigqueryconnection.googleapis.com
6:bigquerydatapolicy.googleapis.com
7:bigquerydatatransfer.googleapis.com
8:bigquerymigration.googleapis.com
9:bigqueryreservation.googleapis.com
10:bigquerystorage.googleapis.com
25:firebase.googleapis.com
26:firebaseappdistribution.googleapis.com
27:firebaseextensions.googleapis.com
28:firebasehosting.googleapis.com
29:firebaseinstallations.googleapis.com
30:firebaseremoteconfig.googleapis.com
31:firebaseremoteconfigrealtime.googleapis.com
32:firebaserules.googleapis.com
```

## Next Action

1. Verify GA4 -> BigQuery export link and destination project in console.
2. Ensure dataset metadata is visible to this account.
3. Re-run discovery and health-check scripts after export visibility is confirmed.
