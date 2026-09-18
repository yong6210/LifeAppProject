#!/usr/bin/env bash
set -euo pipefail

# Diagnose environment readiness for backup-provider health monitoring.
#
# Example:
#   tool/ops/diagnose_backup_health_environment.sh \
#     --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
#     --locations US,asia-northeast3 \
#     --markdown docs/review/backup-health-env-diagnosis.md \
#     --json docs/review/backup-health-env-diagnosis.json

PROJECTS="life-app-dev,life-app-ed218,life-app-prod-8b6e4"
LOCATIONS="US,asia-northeast3,asia-northeast1,EU"
TARGET_PROJECT="life-app-prod-8b6e4"
MARKDOWN_OUT=""
JSON_OUT=""

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CROSS_DISCOVER_SCRIPT="${ROOT_DIR}/tool/ops/discover_backup_health_bq_cross_project.sh"
ENUM_DISCOVER_SCRIPT="${ROOT_DIR}/tool/ops/discover_backup_health_bq_by_enumeration.sh"

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --projects <csv>      Projects to scan (default: ${PROJECTS})
  --locations <csv>     Candidate locations (default: ${LOCATIONS})
  --target-project <id> Project for enabled-service check (default: ${TARGET_PROJECT})
  --markdown <path>     Write markdown report
  --json <path>         Write JSON report
  -h, --help            Show this help
EOF
}

join_unique_csv() {
  if [[ $# -eq 0 ]]; then
    echo ""
    return 0
  fi
  printf '%s\n' "$@" | awk 'NF { if (!seen[$0]++) print $0 }' | paste -sd, -
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --projects)
      PROJECTS="${2:-}"
      shift 2
      ;;
    --locations)
      LOCATIONS="${2:-}"
      shift 2
      ;;
    --target-project)
      TARGET_PROJECT="${2:-}"
      shift 2
      ;;
    --markdown)
      MARKDOWN_OUT="${2:-}"
      shift 2
      ;;
    --json)
      JSON_OUT="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

for cmd in gcloud bq jq curl; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

gh_cli_status="missing"
gh_auth_status="unknown"
gh_auth_message=""
gh_token_present="false"

if [[ -n "${GH_TOKEN:-}" || -n "${GITHUB_TOKEN:-}" ]]; then
  gh_token_present="true"
fi

if command -v gh >/dev/null 2>&1; then
  gh_cli_status="installed"
  if gh auth status >/dev/null 2>&1; then
    gh_auth_status="authenticated"
    gh_auth_message="gh auth session is active"
  elif [[ "${gh_token_present}" == "true" ]]; then
    gh_auth_status="token_env_present"
    gh_auth_message="GH_TOKEN/GITHUB_TOKEN detected (requires repo/workflow scopes)"
  else
    gh_auth_status="missing"
    gh_auth_message="Run gh auth login or set GH_TOKEN/GITHUB_TOKEN"
  fi
else
  gh_auth_status="missing_cli"
  gh_auth_message="gh CLI not found"
fi

for script in "${CROSS_DISCOVER_SCRIPT}" "${ENUM_DISCOVER_SCRIPT}"; do
  if [[ ! -x "${script}" ]]; then
    echo "Missing script: ${script}" >&2
    exit 1
  fi
done

account="$(gcloud auth list --filter=status:ACTIVE --format='value(account)' | head -n 1)"
active_project="$(gcloud config list --format='value(core.project)' 2>/dev/null || true)"

services="$(gcloud services list \
  --project "${TARGET_PROJECT}" \
  --enabled \
  --format='value(config.name)' \
  2>/dev/null | rg 'analytics|bigquery|firebase|datatransfer' -S || true)"

cross_json_tmp="$(mktemp)"
cross_out_tmp="$(mktemp)"
cross_err_tmp="$(mktemp)"
set +e
"${CROSS_DISCOVER_SCRIPT}" \
  --projects "${PROJECTS}" \
  --locations "${LOCATIONS}" \
  --json "${cross_json_tmp}" >"${cross_out_tmp}" 2>"${cross_err_tmp}"
cross_exit=$?
set -e

cross_summary="$(jq '.summary' "${cross_json_tmp}")"
matched_projects="$(jq -r '.summary.matched_projects // 0' "${cross_json_tmp}")"

enum_json_tmp="$(mktemp)"
enum_out_tmp="$(mktemp)"
enum_err_tmp="$(mktemp)"
set +e
"${ENUM_DISCOVER_SCRIPT}" \
  --projects "${PROJECTS}" \
  --json "${enum_json_tmp}" >"${enum_out_tmp}" 2>"${enum_err_tmp}"
enum_exit=$?
set -e

enum_summary="$(jq '.summary' "${enum_json_tmp}")"
enum_projects_with_events="$(jq -r '.summary.projects_with_events_tables // 0' "${enum_json_tmp}")"

token=""
oauth_token_source="none"
token="$(gcloud auth application-default print-access-token 2>/dev/null || true)"
if [[ -n "${token}" ]]; then
  oauth_token_source="application_default"
else
  token="$(gcloud auth print-access-token 2>/dev/null || true)"
  if [[ -n "${token}" ]]; then
    oauth_token_source="gcloud_auth"
  fi
fi
oauth_token_probe_status="skipped_no_token"
oauth_token_probe_message=""
oauth_token_scopes_csv=""
oauth_has_analytics_readonly="false"
oauth_has_analytics_edit="false"
oauth_has_cloud_platform="false"
oauth_has_bigquery="false"

if [[ -n "${token}" ]]; then
  tokeninfo_probe="$(curl -sS "https://oauth2.googleapis.com/tokeninfo?access_token=${token}" || true)"
  tokeninfo_error="$(jq -r '.error_description // .error // ""' <<< "${tokeninfo_probe}" 2>/dev/null || true)"
  if [[ -n "${tokeninfo_error}" ]]; then
    oauth_token_probe_status="error"
    oauth_token_probe_message="${tokeninfo_error}"
  else
    raw_scope_string="$(jq -r '.scope // ""' <<< "${tokeninfo_probe}" 2>/dev/null || true)"
    if [[ -n "${raw_scope_string}" ]]; then
      oauth_token_scopes_csv="$(tr ' ' '\n' <<< "${raw_scope_string}" | sed '/^$/d' | paste -sd, -)"
      oauth_token_probe_status="ok"
      oauth_token_probe_message="token scopes resolved"
      if [[ " ${raw_scope_string} " == *" https://www.googleapis.com/auth/analytics.readonly "* ]]; then
        oauth_has_analytics_readonly="true"
      fi
      if [[ " ${raw_scope_string} " == *" https://www.googleapis.com/auth/analytics.edit "* ]]; then
        oauth_has_analytics_edit="true"
      fi
      if [[ " ${raw_scope_string} " == *" https://www.googleapis.com/auth/cloud-platform "* ]]; then
        oauth_has_cloud_platform="true"
      fi
      if [[ " ${raw_scope_string} " == *" https://www.googleapis.com/auth/bigquery "* ]]; then
        oauth_has_bigquery="true"
      fi
    else
      oauth_token_probe_status="no_scope"
      oauth_token_probe_message="tokeninfo returned empty scope"
    fi
  fi
fi

analytics_scope_status="skipped_no_token"
analytics_scope_message=""
if [[ -n "${token}" ]]; then
  analytics_probe="$(curl -sS \
    -H "Authorization: Bearer ${token}" \
    -H "x-goog-user-project: ${TARGET_PROJECT}" \
    "https://analyticsadmin.googleapis.com/v1beta/accountSummaries?pageSize=1" || true)"
  analytics_error="$(jq -r '.error.message // ""' <<< "${analytics_probe}")"
  if [[ -n "${analytics_error}" ]]; then
    analytics_scope_status="error"
    analytics_scope_message="${analytics_error}"
  else
    analytics_scope_status="ok"
    analytics_scope_message="accountSummaries call succeeded"
  fi
fi

firebase_analytics_status="skipped_no_token"
firebase_analytics_property_id=""
firebase_analytics_account_id=""
firebase_analytics_dataset_candidate=""
firebase_analytics_message=""
if [[ -n "${token}" ]]; then
  firebase_probe="$(curl -sS \
    -H "Authorization: Bearer ${token}" \
    -H "x-goog-user-project: ${TARGET_PROJECT}" \
    "https://firebase.googleapis.com/v1beta1/projects/${TARGET_PROJECT}/analyticsDetails" || true)"
  firebase_error="$(jq -r '.error.message // ""' <<< "${firebase_probe}" 2>/dev/null || true)"
  if [[ -n "${firebase_error}" ]]; then
    firebase_analytics_status="error"
    firebase_analytics_message="${firebase_error}"
  else
    firebase_analytics_property_id="$(jq -r '.analyticsProperty.id // ""' <<< "${firebase_probe}" 2>/dev/null || true)"
    firebase_analytics_account_id="$(jq -r '.analyticsProperty.analyticsAccountId // ""' <<< "${firebase_probe}" 2>/dev/null || true)"
    if [[ -n "${firebase_analytics_property_id}" ]]; then
      firebase_analytics_status="ok"
      firebase_analytics_dataset_candidate="analytics_${firebase_analytics_property_id}"
      firebase_analytics_message="analyticsDetails resolved"
    else
      firebase_analytics_status="not_linked_or_unavailable"
      firebase_analytics_message="analyticsDetails returned without analyticsProperty.id"
    fi
  fi
fi

ga4_bigquery_links_status="skipped_no_token"
ga4_bigquery_links_message=""
ga4_bigquery_links_count=0
ga4_bigquery_link_projects_csv=""
ga4_bigquery_link_names_csv=""
if [[ -n "${token}" ]]; then
  if [[ -n "${firebase_analytics_property_id}" ]]; then
    ga4_bq_probe="$(curl -sS \
      -H "Authorization: Bearer ${token}" \
      -H "x-goog-user-project: ${TARGET_PROJECT}" \
      "https://analyticsadmin.googleapis.com/v1alpha/properties/${firebase_analytics_property_id}/bigQueryLinks" || true)"
    ga4_bq_error="$(jq -r '.error.message // ""' <<< "${ga4_bq_probe}" 2>/dev/null || true)"
    if [[ -n "${ga4_bq_error}" ]]; then
      ga4_bigquery_links_status="error"
      ga4_bigquery_links_message="${ga4_bq_error}"
    else
      ga4_bigquery_links_count="$(jq -r '(.bigqueryLinks // .bigQueryLinks // []) | length' <<< "${ga4_bq_probe}" 2>/dev/null || echo "0")"
      ga4_bigquery_link_projects_csv="$(jq -r '[(.bigqueryLinks // .bigQueryLinks // [])[]? | .project | select(length > 0)] | unique | join(",")' <<< "${ga4_bq_probe}" 2>/dev/null || true)"
      ga4_bigquery_link_names_csv="$(jq -r '[(.bigqueryLinks // .bigQueryLinks // [])[]? | .name | select(length > 0)] | unique | join(",")' <<< "${ga4_bq_probe}" 2>/dev/null || true)"
      if [[ "${ga4_bigquery_links_count}" -gt 0 ]]; then
        ga4_bigquery_links_status="ok"
        ga4_bigquery_links_message="bigQueryLinks resolved"
      else
        ga4_bigquery_links_status="not_linked_or_unavailable"
        ga4_bigquery_links_message="bigQueryLinks returned empty"
      fi
    fi
  else
    ga4_bigquery_links_status="skipped_no_property_id"
    ga4_bigquery_links_message="firebase analytics property id missing"
  fi
fi

IFS=',' read -r -a location_candidates <<< "${LOCATIONS}"

transfer_probe_status="skipped"
transfer_probe_message=""
transfer_probe_total=0
transfer_probe_locations_csv=""
transfer_probe_sources_csv=""
transfer_probe_datasets_csv=""
transfer_probe_first_error=""
transfer_locations=()
transfer_sources=()
transfer_datasets=()
for raw_loc in "${location_candidates[@]}"; do
  loc="$(echo "${raw_loc}" | xargs)"
  [[ -z "${loc}" ]] && continue
  tf_json="$(mktemp)"
  tf_err="$(mktemp)"
  set +e
  bq ls \
    --project_id="${TARGET_PROJECT}" \
    --transfer_config \
    --transfer_location="${loc}" \
    --format=json >"${tf_json}" 2>"${tf_err}"
  tf_rc=$?
  set -e

  tf_err_msg="$(tr '\n' ' ' < "${tf_err}" | sed 's/[[:space:]]\+/ /g' | xargs || true)"
  if [[ "${tf_rc}" -ne 0 ]]; then
    if [[ -z "${transfer_probe_first_error}" ]]; then
      transfer_probe_first_error="${loc}: ${tf_err_msg:-transfer config probe failed}"
    fi
    rm -f "${tf_json}" "${tf_err}"
    continue
  fi

  tf_count="$(jq -r 'length // 0' "${tf_json}" 2>/dev/null || echo "0")"
  if [[ "${tf_count}" =~ ^[0-9]+$ ]] && [[ "${tf_count}" -gt 0 ]]; then
    transfer_probe_total=$((transfer_probe_total + tf_count))
    transfer_locations+=("${loc}")
    while IFS= read -r source_id; do
      [[ -n "${source_id}" ]] && transfer_sources+=("${source_id}")
    done < <(jq -r '.[].dataSourceId // empty' "${tf_json}" 2>/dev/null || true)
    while IFS= read -r dataset_id; do
      [[ -n "${dataset_id}" ]] && transfer_datasets+=("${dataset_id}")
    done < <(jq -r '.[].destinationDatasetId // empty' "${tf_json}" 2>/dev/null || true)
  fi

  rm -f "${tf_json}" "${tf_err}"
done

if [[ "${transfer_probe_total}" -gt 0 ]]; then
  transfer_probe_status="ok"
  transfer_probe_locations_csv="$(join_unique_csv "${transfer_locations[@]}")"
  transfer_probe_sources_csv="$(join_unique_csv "${transfer_sources[@]}")"
  transfer_probe_datasets_csv="$(join_unique_csv "${transfer_datasets[@]}")"
  transfer_probe_message="transfer configs discovered"
elif [[ -n "${transfer_probe_first_error}" ]]; then
  transfer_probe_status="error"
  transfer_probe_message="${transfer_probe_first_error}"
  if [[ "${transfer_probe_first_error}" == *"Access Denied"* ]]; then
    transfer_probe_status="permission_denied"
  fi
else
  transfer_probe_status="empty"
  transfer_probe_message="no transfer configs in candidate locations"
fi

metadata_probe_status="skipped"
metadata_probe_location=""
metadata_probe_message=""
for raw_loc in "${location_candidates[@]}"; do
  loc="$(echo "${raw_loc}" | xargs)"
  [[ -z "${loc}" ]] && continue
  probe_query="SELECT schema_name FROM \`${TARGET_PROJECT}\`.INFORMATION_SCHEMA.SCHEMATA LIMIT 1"
  probe_err_file="$(mktemp)"
  set +e
  probe_out="$(bq query \
    --project_id="${TARGET_PROJECT}" \
    --location="${loc}" \
    --use_legacy_sql=false \
    --format=json \
    --quiet \
    "${probe_query}" 2>"${probe_err_file}")"
  probe_rc=$?
  set -e

  probe_err="$(tr '\n' ' ' < "${probe_err_file}" | sed 's/[[:space:]]\+/ /g' | xargs || true)"
  rm -f "${probe_err_file}"

  if [[ "${probe_rc}" -eq 0 ]]; then
    metadata_probe_status="ok"
    metadata_probe_location="${loc}"
    metadata_probe_message="project metadata query succeeded"
    break
  fi

  if [[ -z "${probe_err}" ]]; then
    probe_err="$(echo "${probe_out}" | tr '\n' ' ' | sed 's/[[:space:]]\+/ /g' | xargs || true)"
  fi

  metadata_probe_status="error"
  metadata_probe_location="${loc}"
  metadata_probe_message="${probe_err:-metadata probe failed}"
  if [[ "${metadata_probe_message}" == *"Access Denied"* ]]; then
    metadata_probe_status="permission_denied"
    break
  fi
done

diagnosis_status="blocked"
diagnosis_reason="No BigQuery source match found"
if [[ "${matched_projects}" -gt 0 ]]; then
  diagnosis_status="partial_ready"
  diagnosis_reason="Cross-project candidate dataset/location found"
elif [[ "${enum_projects_with_events}" -gt 0 ]]; then
  diagnosis_status="partial_ready"
  diagnosis_reason="Enumerated datasets with events_* tables found"
elif [[ "${transfer_probe_status}" == "ok" && "${transfer_probe_total}" -gt 0 ]]; then
  diagnosis_status="partial_ready"
  diagnosis_reason="BigQuery transfer config candidates found"
elif [[ "${ga4_bigquery_links_status}" == "ok" ]]; then
  diagnosis_reason="No BigQuery source match found (BigQuery link exists but export dataset not yet visible)"
elif [[ "${ga4_bigquery_links_status}" == "not_linked_or_unavailable" ]]; then
  diagnosis_reason="No BigQuery source match found (GA4 BigQuery export not linked)"
elif [[ "${metadata_probe_status}" == "permission_denied" ]]; then
  diagnosis_reason="No BigQuery source match found (region metadata permission denied)"
fi

if [[ "${diagnosis_status}" != "partial_ready" ]] &&
  [[ "${ga4_bigquery_links_status}" == "error" ]] &&
  [[ "${ga4_bigquery_links_message}" == *"insufficient authentication scopes"* ]]; then
  if [[ "${diagnosis_reason}" == *"region metadata permission denied"* ]]; then
    diagnosis_reason="No BigQuery source match found (analytics scope insufficient + region metadata permission denied)"
  else
    diagnosis_reason="No BigQuery source match found (analytics scope insufficient)"
  fi
fi

if [[ "${diagnosis_status}" != "partial_ready" ]] &&
  [[ "${oauth_token_probe_status}" == "ok" ]] &&
  [[ "${oauth_has_analytics_readonly}" != "true" ]] &&
  [[ "${oauth_has_analytics_edit}" != "true" ]]; then
  if [[ "${diagnosis_reason}" == *"region metadata permission denied"* ]]; then
    diagnosis_reason="No BigQuery source match found (analytics scope missing + region metadata permission denied)"
  else
    diagnosis_reason="No BigQuery source match found (analytics scope missing)"
  fi
fi

report_json="$(jq -n \
  --arg status "${diagnosis_status}" \
  --arg reason "${diagnosis_reason}" \
  --arg account "${account}" \
  --arg active_project "${active_project}" \
  --arg target_project "${TARGET_PROJECT}" \
  --arg projects "${PROJECTS}" \
  --arg locations "${LOCATIONS}" \
  --arg services "${services}" \
  --argjson cross_exit "${cross_exit}" \
  --argjson cross_summary "${cross_summary}" \
  --argjson enum_exit "${enum_exit}" \
  --argjson enum_summary "${enum_summary}" \
  --arg analytics_scope_status "${analytics_scope_status}" \
  --arg analytics_scope_message "${analytics_scope_message}" \
  --arg oauth_token_probe_status "${oauth_token_probe_status}" \
  --arg oauth_token_probe_message "${oauth_token_probe_message}" \
  --arg oauth_token_source "${oauth_token_source}" \
  --arg oauth_token_scopes_csv "${oauth_token_scopes_csv}" \
  --arg oauth_has_analytics_readonly "${oauth_has_analytics_readonly}" \
  --arg oauth_has_analytics_edit "${oauth_has_analytics_edit}" \
  --arg oauth_has_cloud_platform "${oauth_has_cloud_platform}" \
  --arg oauth_has_bigquery "${oauth_has_bigquery}" \
  --arg firebase_analytics_status "${firebase_analytics_status}" \
  --arg firebase_analytics_property_id "${firebase_analytics_property_id}" \
  --arg firebase_analytics_account_id "${firebase_analytics_account_id}" \
  --arg firebase_analytics_dataset_candidate "${firebase_analytics_dataset_candidate}" \
  --arg firebase_analytics_message "${firebase_analytics_message}" \
  --arg ga4_bigquery_links_status "${ga4_bigquery_links_status}" \
  --arg ga4_bigquery_links_message "${ga4_bigquery_links_message}" \
  --arg ga4_bigquery_link_projects_csv "${ga4_bigquery_link_projects_csv}" \
  --arg ga4_bigquery_link_names_csv "${ga4_bigquery_link_names_csv}" \
  --argjson ga4_bigquery_links_count "${ga4_bigquery_links_count}" \
  --arg transfer_probe_status "${transfer_probe_status}" \
  --arg transfer_probe_message "${transfer_probe_message}" \
  --arg transfer_probe_locations_csv "${transfer_probe_locations_csv}" \
  --arg transfer_probe_sources_csv "${transfer_probe_sources_csv}" \
  --arg transfer_probe_datasets_csv "${transfer_probe_datasets_csv}" \
  --argjson transfer_probe_total "${transfer_probe_total}" \
  --arg metadata_probe_status "${metadata_probe_status}" \
  --arg metadata_probe_location "${metadata_probe_location}" \
  --arg metadata_probe_message "${metadata_probe_message}" \
  --arg gh_cli_status "${gh_cli_status}" \
  --arg gh_auth_status "${gh_auth_status}" \
  --arg gh_auth_message "${gh_auth_message}" \
  --arg gh_token_present "${gh_token_present}" \
  --slurpfile cross_report "${cross_json_tmp}" \
  --slurpfile enum_report "${enum_json_tmp}" \
  '{
    status: $status,
    reason: $reason,
    account: $account,
    active_project: $active_project,
    target_project: $target_project,
    projects: $projects,
    locations: $locations,
    enabled_services_filtered: $services,
    cross_discovery: {
      exit_code: $cross_exit,
      summary: $cross_summary,
      report: $cross_report[0]
    },
    enumeration_discovery: {
      exit_code: $enum_exit,
      summary: $enum_summary,
      report: $enum_report[0]
    },
    analytics_admin_probe: {
      status: $analytics_scope_status,
      message: $analytics_scope_message
    },
    oauth_token_probe: {
      status: $oauth_token_probe_status,
      message: $oauth_token_probe_message,
      token_source: $oauth_token_source,
      scopes_csv: $oauth_token_scopes_csv,
      has_analytics_readonly: ($oauth_has_analytics_readonly == "true"),
      has_analytics_edit: ($oauth_has_analytics_edit == "true"),
      has_cloud_platform: ($oauth_has_cloud_platform == "true"),
      has_bigquery: ($oauth_has_bigquery == "true")
    },
    firebase_analytics_details: {
      status: $firebase_analytics_status,
      property_id: $firebase_analytics_property_id,
      account_id: $firebase_analytics_account_id,
      dataset_candidate: $firebase_analytics_dataset_candidate,
      message: $firebase_analytics_message
    },
    ga4_bigquery_links_probe: {
      status: $ga4_bigquery_links_status,
      count: $ga4_bigquery_links_count,
      projects_csv: $ga4_bigquery_link_projects_csv,
      link_names_csv: $ga4_bigquery_link_names_csv,
      message: $ga4_bigquery_links_message
    },
    bq_transfer_config_probe: {
      status: $transfer_probe_status,
      total: $transfer_probe_total,
      locations_csv: $transfer_probe_locations_csv,
      sources_csv: $transfer_probe_sources_csv,
      datasets_csv: $transfer_probe_datasets_csv,
      message: $transfer_probe_message
    },
    bq_region_metadata_probe: {
      status: $metadata_probe_status,
      location: $metadata_probe_location,
      message: $metadata_probe_message
    },
    github_auth: {
      gh_cli: $gh_cli_status,
      status: $gh_auth_status,
      token_env_present: ($gh_token_present == "true"),
      message: $gh_auth_message
    }
  }')"

echo "backup-health env diagnosis [${diagnosis_status}] ${diagnosis_reason}"
echo "account=${account:-unknown} active_project=${active_project:-unknown}"
echo "cross_discovery.matched_projects=${matched_projects}"
echo "enumeration_discovery.projects_with_events_tables=${enum_projects_with_events}"
echo "oauth_token_probe=${oauth_token_probe_status}: scopes=${oauth_token_scopes_csv:-none}"
echo "analytics_admin_probe=${analytics_scope_status}: ${analytics_scope_message}"
echo "firebase_analytics_details=${firebase_analytics_status}: property_id=${firebase_analytics_property_id:-none} candidate=${firebase_analytics_dataset_candidate:-none}"
echo "ga4_bigquery_links_probe=${ga4_bigquery_links_status}: count=${ga4_bigquery_links_count} projects=${ga4_bigquery_link_projects_csv:-none} message=${ga4_bigquery_links_message}"
echo "bq_transfer_config_probe=${transfer_probe_status}: total=${transfer_probe_total} locations=${transfer_probe_locations_csv:-none} datasets=${transfer_probe_datasets_csv:-none} message=${transfer_probe_message}"
echo "bq_region_metadata_probe=${metadata_probe_status}(${metadata_probe_location}): ${metadata_probe_message}"
echo "github_auth=${gh_auth_status}: ${gh_auth_message}"

if [[ -n "${JSON_OUT}" ]]; then
  mkdir -p "$(dirname "${JSON_OUT}")"
  jq '.' <<< "${report_json}" > "${JSON_OUT}"
  echo "Wrote JSON report: ${JSON_OUT}"
fi

if [[ -n "${MARKDOWN_OUT}" ]]; then
  mkdir -p "$(dirname "${MARKDOWN_OUT}")"
  cat > "${MARKDOWN_OUT}" <<EOF
# Backup Health Environment Diagnosis

- Status: \`${diagnosis_status}\`
- Reason: ${diagnosis_reason}
- Account: \`${account}\`
- Active Project: \`${active_project}\`
- Target Project: \`${TARGET_PROJECT}\`
- Projects Scanned: \`${PROJECTS}\`
- Locations: \`${LOCATIONS}\`
- Cross Discovery Matched Projects: \`${matched_projects}\`
- Enumeration Projects With events_* Tables: \`${enum_projects_with_events}\`
- OAuth Token Probe: \`${oauth_token_probe_status}\`
- OAuth Token Message: ${oauth_token_probe_message}
- OAuth Token Source: \`${oauth_token_source}\`
- OAuth Token Scopes: \`${oauth_token_scopes_csv}\`
- OAuth Scope analytics.readonly: \`${oauth_has_analytics_readonly}\`
- OAuth Scope analytics.edit: \`${oauth_has_analytics_edit}\`
- OAuth Scope cloud-platform: \`${oauth_has_cloud_platform}\`
- OAuth Scope bigquery: \`${oauth_has_bigquery}\`
- Analytics Admin Probe: \`${analytics_scope_status}\`
- Analytics Admin Message: ${analytics_scope_message}
- Firebase Analytics Details: \`${firebase_analytics_status}\`
- Firebase Analytics Property ID: \`${firebase_analytics_property_id}\`
- Firebase Analytics Account ID: \`${firebase_analytics_account_id}\`
- Firebase Dataset Candidate: \`${firebase_analytics_dataset_candidate}\`
- Firebase Analytics Message: ${firebase_analytics_message}
- GA4 BigQuery Links Probe: \`${ga4_bigquery_links_status}\`
- GA4 BigQuery Links Count: \`${ga4_bigquery_links_count}\`
- GA4 BigQuery Link Projects: \`${ga4_bigquery_link_projects_csv}\`
- GA4 BigQuery Link Names: \`${ga4_bigquery_link_names_csv}\`
- GA4 BigQuery Links Message: ${ga4_bigquery_links_message}
- BQ Transfer Config Probe: \`${transfer_probe_status}\`
- BQ Transfer Config Total: \`${transfer_probe_total}\`
- BQ Transfer Config Locations: \`${transfer_probe_locations_csv}\`
- BQ Transfer Config Sources: \`${transfer_probe_sources_csv}\`
- BQ Transfer Config Datasets: \`${transfer_probe_datasets_csv}\`
- BQ Transfer Config Message: ${transfer_probe_message}
- BQ Region Metadata Probe: \`${metadata_probe_status}\` (\`${metadata_probe_location}\`)
- BQ Region Metadata Message: ${metadata_probe_message}
- GitHub Auth: \`${gh_auth_status}\`
- GitHub Auth Message: ${gh_auth_message}

## Enabled Services (Filtered)

\`\`\`
${services}
\`\`\`

## Next Action

1. Verify GA4 -> BigQuery export link and destination project in console.
2. Ensure dataset metadata is visible to this account.
3. Re-auth for Analytics Admin scopes (\`analytics.readonly\` or \`analytics.edit\`) and re-check \`ga4_bigquery_links_probe\`.
4. Configure GitHub auth (\`gh auth login\` or \`GH_TOKEN/GITHUB_TOKEN\`) before manual gate.
5. Re-run discovery and health-check scripts after export visibility is confirmed.
EOF
  echo "Wrote Markdown report: ${MARKDOWN_OUT}"
fi

rm -f "${cross_json_tmp}" "${cross_out_tmp}" "${cross_err_tmp}" "${enum_json_tmp}" "${enum_out_tmp}" "${enum_err_tmp}"

if [[ "${diagnosis_status}" != "partial_ready" ]]; then
  exit 1
fi
