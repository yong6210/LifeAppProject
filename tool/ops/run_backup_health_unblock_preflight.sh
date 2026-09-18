#!/usr/bin/env bash
set -euo pipefail

# Run consolidated preflight for backup health workflow unblock.
#
# It orchestrates:
# 1) Firebase measurement ID / project number collection
# 2) Environment diagnosis (GitHub auth + BQ metadata probe)
# 3) Cross-project discovery using analytics_<projectNumber>/<propertyId> candidates
# 4) Consolidated summary output (JSON + Markdown)
#
# Example:
#   tool/ops/run_backup_health_unblock_preflight.sh \
#     --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
#     --locations US,asia-northeast3 \
#     --target-project life-app-prod-8b6e4 \
#     --prefix docs/review/2026-03-07_backup-provider-health_preflight

PROJECTS="life-app-dev,life-app-ed218,life-app-prod-8b6e4"
LOCATIONS="US,asia-northeast3,asia-northeast1,EU"
TARGET_PROJECT="life-app-prod-8b6e4"
CONFIRMED_DATASET=""
CONFIRMED_LOCATION=""
PREFIX=""

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
COLLECT_SCRIPT="${ROOT_DIR}/tool/ops/collect_firebase_measurement_ids.sh"
DIAGNOSE_SCRIPT="${ROOT_DIR}/tool/ops/diagnose_backup_health_environment.sh"
CROSS_SCRIPT="${ROOT_DIR}/tool/ops/discover_backup_health_bq_cross_project.sh"

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --projects <csv>           Projects to scan (default: ${PROJECTS})
  --locations <csv>          Candidate locations (default: ${LOCATIONS})
  --target-project <id>      Target project for diagnosis (default: ${TARGET_PROJECT})
  --confirmed-dataset <id>   Confirmed GA4 export dataset (optional)
  --confirmed-location <id>  Confirmed GA4 export location (optional)
  --prefix <path-prefix>     Output path prefix (default: docs/review/<date>_backup-provider-health_preflight)
  -h, --help                 Show this help
EOF
}

merge_unique_csv() {
  jq -rn --arg a "${1:-}" --arg b "${2:-}" '
    def split_csv($s):
      if ($s | length) == 0 then
        []
      else
        ($s | split(",") | map(gsub("^\\s+|\\s+$"; "") | select(length > 0)))
      end;
    (split_csv($a) + split_csv($b) | unique | join(","))
  '
}

append_csv_item() {
  local current="${1:-}"
  local item="${2:-}"
  if [[ -z "${item}" ]]; then
    echo "${current}"
    return 0
  fi
  if [[ -z "${current}" ]]; then
    echo "${item}"
  else
    echo "${current},${item}"
  fi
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
    --confirmed-dataset)
      CONFIRMED_DATASET="${2:-}"
      shift 2
      ;;
    --confirmed-location)
      CONFIRMED_LOCATION="${2:-}"
      shift 2
      ;;
    --prefix)
      PREFIX="${2:-}"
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

for cmd in jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

for script in "${COLLECT_SCRIPT}" "${DIAGNOSE_SCRIPT}" "${CROSS_SCRIPT}"; do
  if [[ ! -x "${script}" ]]; then
    echo "Missing script: ${script}" >&2
    exit 1
  fi
done

if [[ -z "${PREFIX}" ]]; then
  PREFIX="docs/review/$(date +%F)_backup-provider-health_preflight"
fi

MEASUREMENT_JSON="${PREFIX}_measurement-ids.json"
MEASUREMENT_MD="${PREFIX}_measurement-ids.md"
DIAGNOSIS_JSON="${PREFIX}_env-diagnosis.json"
DIAGNOSIS_MD="${PREFIX}_env-diagnosis.md"
CROSS_JSON="${PREFIX}_bq-cross.dataset-candidates.json"
SUMMARY_JSON="${PREFIX}_summary.json"
SUMMARY_MD="${PREFIX}_summary.md"

echo "[1/4] Collecting Firebase measurement IDs"
"${COLLECT_SCRIPT}" \
  --projects "${PROJECTS}" \
  --json "${MEASUREMENT_JSON}" \
  --markdown "${MEASUREMENT_MD}" >/dev/null

dataset_candidates_csv="$(jq -r '
  if (.dataset_candidates // [] | length) > 0 then
    (.dataset_candidates | join(","))
  else
    ([.projects[].web_apps[]? | .project_number | select(length > 0) | "analytics_\(.)"] | unique | join(","))
  end
' "${MEASUREMENT_JSON}")"

echo "[2/4] Running environment diagnosis"
set +e
"${DIAGNOSE_SCRIPT}" \
  --projects "${PROJECTS}" \
  --locations "${LOCATIONS}" \
  --target-project "${TARGET_PROJECT}" \
  --markdown "${DIAGNOSIS_MD}" \
  --json "${DIAGNOSIS_JSON}" >/dev/null
diagnosis_exit=$?
set -e

transfer_probe_datasets_csv="$(jq -r '.bq_transfer_config_probe.datasets_csv // ""' "${DIAGNOSIS_JSON}")"
dataset_candidates_csv="$(merge_unique_csv "${dataset_candidates_csv}" "${transfer_probe_datasets_csv}")"

echo "[3/4] Running dataset candidate cross discovery"
cross_exit=0
if [[ -n "${dataset_candidates_csv}" ]]; then
  set +e
  "${CROSS_SCRIPT}" \
    --projects "${PROJECTS}" \
    --locations "${LOCATIONS}" \
    --datasets "${dataset_candidates_csv}" \
    --json "${CROSS_JSON}" >/dev/null
  cross_exit=$?
  set -e
else
  jq -n \
    --arg projects "${PROJECTS}" \
    '{summary:{total_projects:0,matched_projects:0,datasets:""},projects:[],note:"no dataset candidates"}' \
    > "${CROSS_JSON}"
fi

github_auth_status="$(jq -r '.github_auth.status // "unknown"' "${DIAGNOSIS_JSON}")"
bq_probe_status="$(jq -r '.bq_region_metadata_probe.status // "unknown"' "${DIAGNOSIS_JSON}")"
diagnosis_status="$(jq -r '.status // "unknown"' "${DIAGNOSIS_JSON}")"
diagnosis_reason="$(jq -r '.reason // ""' "${DIAGNOSIS_JSON}")"
oauth_token_probe_status="$(jq -r '.oauth_token_probe.status // "unknown"' "${DIAGNOSIS_JSON}")"
oauth_token_scopes_csv="$(jq -r '.oauth_token_probe.scopes_csv // ""' "${DIAGNOSIS_JSON}")"
oauth_has_analytics_readonly="$(jq -r '.oauth_token_probe.has_analytics_readonly // false' "${DIAGNOSIS_JSON}")"
oauth_has_analytics_edit="$(jq -r '.oauth_token_probe.has_analytics_edit // false' "${DIAGNOSIS_JSON}")"
ga4_bq_links_status="$(jq -r '.ga4_bigquery_links_probe.status // "unknown"' "${DIAGNOSIS_JSON}")"
ga4_bq_links_count="$(jq -r '.ga4_bigquery_links_probe.count // 0' "${DIAGNOSIS_JSON}")"
ga4_bq_link_projects_csv="$(jq -r '.ga4_bigquery_links_probe.projects_csv // ""' "${DIAGNOSIS_JSON}")"
transfer_probe_status="$(jq -r '.bq_transfer_config_probe.status // "unknown"' "${DIAGNOSIS_JSON}")"
transfer_probe_total="$(jq -r '.bq_transfer_config_probe.total // 0' "${DIAGNOSIS_JSON}")"
transfer_probe_datasets_csv="$(jq -r '.bq_transfer_config_probe.datasets_csv // ""' "${DIAGNOSIS_JSON}")"
cross_matched_projects="$(jq -r '.summary.matched_projects // 0' "${CROSS_JSON}")"

confirmed_source="false"
if [[ -n "${CONFIRMED_DATASET}" && -n "${CONFIRMED_LOCATION}" ]]; then
  confirmed_source="true"
fi

github_ready="false"
if [[ "${github_auth_status}" == "authenticated" || "${github_auth_status}" == "token_env_present" ]]; then
  github_ready="true"
fi

source_ready="false"
if [[ "${confirmed_source}" == "true" || "${cross_matched_projects}" -gt 0 ]]; then
  source_ready="true"
fi

overall_status="blocked"
if [[ "${github_ready}" == "true" && "${source_ready}" == "true" ]]; then
  overall_status="ready_for_manual_gate"
fi

blockers_csv=""
next_actions_csv=""

if [[ "${github_ready}" != "true" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "github_auth_missing")"
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "configure_github_auth")"
fi

if [[ "${oauth_has_analytics_readonly}" != "true" && "${oauth_has_analytics_edit}" != "true" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "analytics_scope_missing")"
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "reauth_with_analytics_scope")"
fi

if [[ "${bq_probe_status}" == "permission_denied" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "bq_region_metadata_permission_denied")"
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "grant_bigquery_metadata_permissions")"
fi

if [[ "${ga4_bq_links_status}" == "error" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "ga4_bigquery_links_probe_error")"
fi

if [[ "${ga4_bq_links_status}" == "not_linked_or_unavailable" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "ga4_bigquery_export_not_linked")"
fi

if [[ "${source_ready}" != "true" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "bq_source_unresolved")"
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "confirm_ga4_export_destination")"
fi

if [[ "${overall_status}" != "ready_for_manual_gate" ]]; then
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "rerun_preflight_after_fixes")"
fi

summary="$(jq -n \
  --arg generated_at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --arg projects "${PROJECTS}" \
  --arg locations "${LOCATIONS}" \
  --arg target_project "${TARGET_PROJECT}" \
  --arg dataset_candidates_csv "${dataset_candidates_csv}" \
  --arg confirmed_dataset "${CONFIRMED_DATASET}" \
  --arg confirmed_location "${CONFIRMED_LOCATION}" \
  --argjson diagnosis_exit "${diagnosis_exit}" \
  --arg diagnosis_status "${diagnosis_status}" \
  --arg diagnosis_reason "${diagnosis_reason}" \
  --arg oauth_token_probe_status "${oauth_token_probe_status}" \
  --arg oauth_token_scopes_csv "${oauth_token_scopes_csv}" \
  --arg oauth_has_analytics_readonly "${oauth_has_analytics_readonly}" \
  --arg oauth_has_analytics_edit "${oauth_has_analytics_edit}" \
  --arg ga4_bq_links_status "${ga4_bq_links_status}" \
  --argjson ga4_bq_links_count "${ga4_bq_links_count}" \
  --arg ga4_bq_link_projects_csv "${ga4_bq_link_projects_csv}" \
  --arg transfer_probe_status "${transfer_probe_status}" \
  --argjson transfer_probe_total "${transfer_probe_total}" \
  --arg transfer_probe_datasets_csv "${transfer_probe_datasets_csv}" \
  --arg github_auth_status "${github_auth_status}" \
  --arg bq_probe_status "${bq_probe_status}" \
  --argjson cross_exit "${cross_exit}" \
  --argjson cross_matched_projects "${cross_matched_projects}" \
  --arg blockers_csv "${blockers_csv}" \
  --arg next_actions_csv "${next_actions_csv}" \
  --arg overall_status "${overall_status}" \
  --arg measurement_json "${MEASUREMENT_JSON}" \
  --arg measurement_md "${MEASUREMENT_MD}" \
  --arg diagnosis_json "${DIAGNOSIS_JSON}" \
  --arg diagnosis_md "${DIAGNOSIS_MD}" \
  --arg cross_json "${CROSS_JSON}" \
  --arg summary_md "${SUMMARY_MD}" \
  '{
    generated_at: $generated_at,
    projects: $projects,
    locations: $locations,
    target_project: $target_project,
    overall_status: $overall_status,
    blockers: (
      if ($blockers_csv | length) == 0 then
        []
      else
        ($blockers_csv | split(",") | map(select(length > 0)))
      end
    ),
    next_actions: (
      if ($next_actions_csv | length) == 0 then
        []
      else
        ($next_actions_csv | split(",") | map(select(length > 0)))
      end
    ),
    readiness: {
      github_auth_status: $github_auth_status,
      bq_region_metadata_probe_status: $bq_probe_status,
      diagnosis_status: $diagnosis_status,
      diagnosis_reason: $diagnosis_reason,
      oauth_token_probe_status: $oauth_token_probe_status,
      oauth_token_scopes_csv: $oauth_token_scopes_csv,
      oauth_has_analytics_readonly: ($oauth_has_analytics_readonly == "true"),
      oauth_has_analytics_edit: ($oauth_has_analytics_edit == "true"),
      ga4_bigquery_links_status: $ga4_bq_links_status,
      ga4_bigquery_links_count: $ga4_bq_links_count,
      ga4_bigquery_link_projects_csv: $ga4_bq_link_projects_csv,
      bq_transfer_config_probe_status: $transfer_probe_status,
      bq_transfer_config_probe_total: $transfer_probe_total,
      bq_transfer_config_probe_datasets_csv: $transfer_probe_datasets_csv,
      cross_matched_projects: $cross_matched_projects,
      confirmed_dataset: $confirmed_dataset,
      confirmed_location: $confirmed_location
    },
    dataset_candidates_csv: $dataset_candidates_csv,
    command_exit_codes: {
      diagnose: $diagnosis_exit,
      cross_discovery_dataset_candidates: $cross_exit
    },
    artifacts: {
      measurement_json: $measurement_json,
      measurement_markdown: $measurement_md,
      diagnosis_json: $diagnosis_json,
      diagnosis_markdown: $diagnosis_md,
      cross_dataset_candidates_json: $cross_json,
      summary_markdown: $summary_md
    }
  }')"

mkdir -p "$(dirname "${SUMMARY_JSON}")"
jq '.' <<< "${summary}" > "${SUMMARY_JSON}"

{
  echo "# Backup Health Unblock Preflight Summary"
  echo
  echo "- Generated At (UTC): \`$(jq -r '.generated_at' <<< "${summary}")\`"
  echo "- Overall Status: \`$(jq -r '.overall_status' <<< "${summary}")\`"
  echo "- Projects: \`${PROJECTS}\`"
  echo "- Locations: \`${LOCATIONS}\`"
  echo "- Target Project: \`${TARGET_PROJECT}\`"
  echo
  echo "## Readiness"
  echo
  echo "- github_auth_status: \`${github_auth_status}\`"
  echo "- diagnosis_status: \`${diagnosis_status}\`"
  echo "- diagnosis_reason: ${diagnosis_reason}"
  echo "- oauth_token_probe_status: \`${oauth_token_probe_status}\`"
  echo "- oauth_token_scopes_csv: \`${oauth_token_scopes_csv}\`"
  echo "- oauth_has_analytics_readonly: \`${oauth_has_analytics_readonly}\`"
  echo "- oauth_has_analytics_edit: \`${oauth_has_analytics_edit}\`"
  echo "- ga4_bigquery_links_status: \`${ga4_bq_links_status}\`"
  echo "- ga4_bigquery_links_count: \`${ga4_bq_links_count}\`"
  echo "- ga4_bigquery_link_projects_csv: \`${ga4_bq_link_projects_csv}\`"
  echo "- bq_transfer_config_probe_status: \`${transfer_probe_status}\`"
  echo "- bq_transfer_config_probe_total: \`${transfer_probe_total}\`"
  echo "- bq_transfer_config_probe_datasets_csv: \`${transfer_probe_datasets_csv}\`"
  echo "- bq_region_metadata_probe_status: \`${bq_probe_status}\`"
  echo "- cross_matched_projects(dataset candidates): \`${cross_matched_projects}\`"
  echo "- confirmed_dataset: \`${CONFIRMED_DATASET}\`"
  echo "- confirmed_location: \`${CONFIRMED_LOCATION}\`"
  echo "- dataset_candidates_csv: \`${dataset_candidates_csv}\`"
  echo
  if [[ -n "${blockers_csv}" ]]; then
    echo "## Blockers"
    echo
    IFS=',' read -r -a blockers_arr <<< "${blockers_csv}"
    for blocker in "${blockers_arr[@]}"; do
      [[ -n "${blocker}" ]] && echo "- \`${blocker}\`"
    done
    echo
  fi
  if [[ -n "${next_actions_csv}" ]]; then
    echo "## Next Actions"
    echo
    IFS=',' read -r -a actions_arr <<< "${next_actions_csv}"
    for action in "${actions_arr[@]}"; do
      [[ -n "${action}" ]] && echo "- \`${action}\`"
    done
    echo
  fi
  echo "## Artifacts"
  echo
  echo "- measurement: \`${MEASUREMENT_MD}\` / \`${MEASUREMENT_JSON}\`"
  echo "- diagnosis: \`${DIAGNOSIS_MD}\` / \`${DIAGNOSIS_JSON}\`"
  echo "- cross dataset-candidate discovery: \`${CROSS_JSON}\`"
  echo "- summary json: \`${SUMMARY_JSON}\`"
} > "${SUMMARY_MD}"

echo "[4/4] Wrote summary artifacts"
echo "  - ${SUMMARY_MD}"
echo "  - ${SUMMARY_JSON}"

if [[ "${overall_status}" != "ready_for_manual_gate" ]]; then
  exit 1
fi
