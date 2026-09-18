#!/usr/bin/env bash
set -euo pipefail

# Discover candidate BigQuery dataset/location pairs for backup-provider health checks.
# The script tests dataset existence by probing INFORMATION_SCHEMA.TABLES and reports
# whether GA4 events tables are present.
#
# Heuristics (when --datasets is not provided):
# - analytics_<project_id_with_underscores>
# - analytics_<trimmed_project_id_with_underscores>
# - analytics_<project_number>
# - analytics_<firebase_analytics_property_id> (if Firebase analyticsDetails API is accessible)
#
# Example:
#   tool/ops/discover_backup_health_bq_source.sh \
#     --project life-app-prod-8b6e4 \
#     --locations US,asia-northeast3 \
#     --json docs/review/backup-health-bq-discovery.json

PROJECT_ID="${GOOGLE_CLOUD_PROJECT:-${GCP_PROJECT_ID:-}}"
PROJECT_NUMBER=""
LOCATIONS="US,asia-northeast3,asia-northeast1,EU"
DATASETS=""
JSON_OUT=""

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --project <id>         GCP project id (required if env not set)
  --project-number <n>   GCP project number (optional; auto-resolve via gcloud when possible)
  --locations <csv>      Candidate locations (default: ${LOCATIONS})
  --datasets <csv>       Candidate dataset ids (optional)
  --json <path>          Write discovery result JSON file
  -h, --help             Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project)
      PROJECT_ID="${2:-}"
      shift 2
      ;;
    --locations)
      LOCATIONS="${2:-}"
      shift 2
      ;;
    --project-number)
      PROJECT_NUMBER="${2:-}"
      shift 2
      ;;
    --datasets)
      DATASETS="${2:-}"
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

if [[ -z "${PROJECT_ID}" ]]; then
  echo "Missing project id. Use --project or set GOOGLE_CLOUD_PROJECT." >&2
  exit 1
fi

for cmd in bq jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

if [[ -z "${PROJECT_NUMBER}" ]] && command -v gcloud >/dev/null 2>&1; then
  PROJECT_NUMBER="$(gcloud projects describe "${PROJECT_ID}" --format='value(projectNumber)' 2>/dev/null || true)"
fi

project_underscore="${PROJECT_ID//-/_}"
project_trimmed="${PROJECT_ID%-*}"
project_trimmed_underscore="${project_trimmed//-/_}"

heuristic_datasets=(
  "analytics_${project_underscore}"
)

if [[ "${project_trimmed}" != "${PROJECT_ID}" ]]; then
  heuristic_datasets+=("analytics_${project_trimmed_underscore}")
fi

if [[ -n "${PROJECT_NUMBER}" ]]; then
  heuristic_datasets+=("analytics_${PROJECT_NUMBER}")
fi

# Try to enrich dataset candidates from Firebase analytics property id.
# This call is best-effort and can fail due permissions/scope/network.
if command -v gcloud >/dev/null 2>&1 &&
  command -v curl >/dev/null 2>&1; then
  set +e
  firebase_token="$(gcloud auth print-access-token 2>/dev/null)"
  token_exit=$?
  set -e
  if [[ "${token_exit}" -eq 0 && -n "${firebase_token}" ]]; then
    set +e
    analytics_details_json="$(curl -sS \
      -H "Authorization: Bearer ${firebase_token}" \
      -H "x-goog-user-project: ${PROJECT_ID}" \
      "https://firebase.googleapis.com/v1beta1/projects/${PROJECT_ID}/analyticsDetails")"
    details_exit=$?
    set -e
    if [[ "${details_exit}" -eq 0 && -n "${analytics_details_json}" ]]; then
      analytics_property_id="$(jq -r '.analyticsProperty.id // empty' <<< "${analytics_details_json}" 2>/dev/null || true)"
      if [[ -n "${analytics_property_id}" ]]; then
        heuristic_datasets+=("analytics_${analytics_property_id}")
      fi
    fi
  fi
fi

dataset_candidates=()

if [[ -n "${DATASETS}" ]]; then
  IFS=',' read -r -a provided_datasets <<< "${DATASETS}"
  for ds in "${provided_datasets[@]}"; do
    ds_trimmed="$(echo "${ds}" | xargs)"
    if [[ -n "${ds_trimmed}" ]]; then
      dataset_candidates+=("${ds_trimmed}")
    fi
  done
else
  set +e
  ls_json="$(bq ls --project_id="${PROJECT_ID}" --format=json 2>/dev/null)"
  ls_exit=$?
  set -e
  if [[ "${ls_exit}" -eq 0 && -n "${ls_json}" && "${ls_json}" != "[]" ]]; then
    while IFS= read -r ds; do
      dataset_candidates+=("${ds}")
    done < <(jq -r '.[].datasetReference.datasetId // empty' <<< "${ls_json}" | sort -u)
  fi
  dataset_candidates+=("${heuristic_datasets[@]}")
fi

# Unique dataset candidates while preserving order.
unique_datasets=()
unique_count=0
for ds in "${dataset_candidates[@]-}"; do
  if [[ -z "${ds}" ]]; then
    continue
  fi
  skip="false"
  for seen in "${unique_datasets[@]-}"; do
    if [[ "${seen}" == "${ds}" ]]; then
      skip="true"
      break
    fi
  done
  if [[ "${skip}" == "false" ]]; then
    unique_datasets+=("${ds}")
    unique_count=$((unique_count + 1))
  fi
done

IFS=',' read -r -a location_candidates <<< "${LOCATIONS}"

if [[ "${unique_count}" -eq 0 ]]; then
  echo "No dataset candidates found."
  exit 1
fi

results_json='[]'
match_count=0

for loc in "${location_candidates[@]}"; do
  location="$(echo "${loc}" | xargs)"
  if [[ -z "${location}" ]]; then
    continue
  fi

  for dataset in "${unique_datasets[@]-}"; do
    if [[ -z "${dataset}" ]]; then
      continue
    fi
    probe_query="SELECT COUNT(1) AS events_table_count
FROM \`${PROJECT_ID}.${dataset}.INFORMATION_SCHEMA.TABLES\`
WHERE table_name LIKE 'events_%'"

    probe_err_file="$(mktemp)"
    set +e
    probe_json="$(bq query \
      --project_id="${PROJECT_ID}" \
      --location="${location}" \
      --use_legacy_sql=false \
      --format=json \
      --quiet \
      "${probe_query}" 2>"${probe_err_file}")"
    probe_exit=$?
    set -e

    if [[ "${probe_exit}" -ne 0 ]]; then
      error_preview="$(tr '\r' '\n' < "${probe_err_file}" \
        | sed 's/[[:space:]]\+/ /g' \
        | sed '/^$/d' \
        | sed -n '1,2p' \
        | tr '\n' ' ')"
      if [[ -z "${error_preview}" ]]; then
        error_preview="$(echo "${probe_json}" | sed 's/[[:space:]]\+/ /g' | sed -n '1,2p' | tr '\n' ' ')"
      fi
      if [[ -z "${error_preview}" ]]; then
        set +e
        debug_out="$(bq query \
          --project_id="${PROJECT_ID}" \
          --location="${location}" \
          --use_legacy_sql=false \
          "${probe_query}" 2>&1)"
        set -e
        error_preview="$(echo "${debug_out}" \
          | tr '\r' '\n' \
          | sed 's/[[:space:]]\+/ /g' \
          | sed '/^$/d' \
          | sed -n '1,2p' \
          | tr '\n' ' ')"
      fi
      if [[ -z "${error_preview}" ]]; then
        error_preview="query failed (no error text captured)"
      fi
      results_json="$(jq \
        --arg dataset "${dataset}" \
        --arg location "${location}" \
        --arg status "error" \
        --arg error "${error_preview}" \
        '. + [{dataset: $dataset, location: $location, status: $status, error: $error}]' <<< "${results_json}")"
      rm -f "${probe_err_file}"
      continue
    fi
    rm -f "${probe_err_file}"

    events_table_count="$(jq -r '.[0].events_table_count // 0' <<< "${probe_json}")"
    if [[ "${events_table_count}" -gt 0 ]]; then
      match_count=$((match_count + 1))
      echo "MATCH dataset=${dataset} location=${location} events_tables=${events_table_count}"
      results_json="$(jq \
        --arg dataset "${dataset}" \
        --arg location "${location}" \
        --arg status "match" \
        --argjson events_tables "${events_table_count}" \
        '. + [{dataset: $dataset, location: $location, status: $status, events_tables: $events_tables}]' <<< "${results_json}")"
    else
      results_json="$(jq \
        --arg dataset "${dataset}" \
        --arg location "${location}" \
        --arg status "no_events_tables" \
        '. + [{dataset: $dataset, location: $location, status: $status}]' <<< "${results_json}")"
    fi
  done
done

if [[ -n "${JSON_OUT}" ]]; then
  mkdir -p "$(dirname "${JSON_OUT}")"
  jq '.' <<< "${results_json}" > "${JSON_OUT}"
  echo "Wrote discovery JSON: ${JSON_OUT}"
fi

if [[ "${match_count}" -eq 0 ]]; then
  echo "No matching dataset/location found." >&2
  echo "Tip: pass explicit --datasets and --locations from your GA4 export settings." >&2
  exit 1
fi

echo "Found ${match_count} matching candidate(s)."
