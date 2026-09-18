#!/usr/bin/env bash
set -euo pipefail

PROJECTS=""
JSON_OUT=""
MAX_DATASETS=200

usage() {
  cat <<USAGE
Usage: $0 [options]

Options:
  --projects <csv>       Comma-separated project ids (default: all from gcloud projects list)
  --json <path>          Write JSON report
  --max-datasets <n>     Max datasets to scan per project (default: 200)
  -h, --help             Show help
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --projects)
      PROJECTS="${2:-}"
      shift 2
      ;;
    --json)
      JSON_OUT="${2:-}"
      shift 2
      ;;
    --max-datasets)
      MAX_DATASETS="${2:-}"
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

for cmd in bq jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

if [[ -z "${PROJECTS}" ]]; then
  if ! command -v gcloud >/dev/null 2>&1; then
    echo "gcloud not found; pass --projects explicitly." >&2
    exit 1
  fi
  PROJECTS="$(gcloud projects list --format='value(projectId)' | paste -sd ',' -)"
fi

if [[ -z "${PROJECTS}" ]]; then
  echo "No projects to scan." >&2
  exit 1
fi

IFS=',' read -r -a PROJECT_LIST <<< "${PROJECTS}"
TMP_ALL="$(mktemp)"

for project in "${PROJECT_LIST[@]}"; do
  project="$(echo "${project}" | awk '{gsub(/^ +| +$/, ""); print}')"
  [[ -z "${project}" ]] && continue

  echo "SCAN project=${project}" >&2

  set +e
  DATASETS_JSON="$(bq ls --project_id="${project}" --format=json --max_results="${MAX_DATASETS}" 2>/tmp/bq_enum_${project}.err)"
  ls_rc=$?
  set -e

  if [[ "${ls_rc}" -ne 0 ]]; then
    err_preview="$(tr '\n' ' ' < /tmp/bq_enum_${project}.err | cut -c1-300)"
    jq -nc --arg project_id "${project}" --arg error "${err_preview}" '
      {
        project_id: $project_id,
        status: "bq_ls_error",
        error: $error,
        scanned_datasets: 0,
        event_datasets: []
      }
    ' >> "${TMP_ALL}"
    continue
  fi

  if [[ "$(jq 'length' <<<"${DATASETS_JSON}")" -eq 0 ]]; then
    jq -nc --arg project_id "${project}" '
      {
        project_id: $project_id,
        status: "no_datasets",
        scanned_datasets: 0,
        event_datasets: []
      }
    ' >> "${TMP_ALL}"
    continue
  fi

  TMP_PROJECT="$(mktemp)"
  scanned=0
  while IFS=$'\t' read -r dataset location; do
    [[ -z "${dataset}" ]] && continue
    scanned=$((scanned + 1))
    loc="${location:-US}"

    query="SELECT COUNT(1) AS cnt FROM \\`${project}.${dataset}.INFORMATION_SCHEMA.TABLES\\` WHERE table_name LIKE 'events_%'"
    set +e
    cnt_json="$(bq query --project_id="${project}" --location="${loc}" --use_legacy_sql=false --format=json --quiet "${query}" 2>/tmp/bq_enum_query_${project}_${dataset}.err)"
    q_rc=$?
    set -e

    if [[ "${q_rc}" -ne 0 ]]; then
      err_preview="$(tr '\n' ' ' < /tmp/bq_enum_query_${project}_${dataset}.err | cut -c1-200)"
      jq -nc --arg dataset "${dataset}" --arg location "${loc}" --arg error "${err_preview}" '
        {
          dataset: $dataset,
          location: $location,
          events_table_count: null,
          status: "query_error",
          error: $error
        }
      ' >> "${TMP_PROJECT}"
      continue
    fi

    cnt="$(jq -r '.[0].cnt // 0' <<<"${cnt_json}")"
    if [[ "${cnt}" =~ ^[0-9]+$ ]] && [[ "${cnt}" -gt 0 ]]; then
      jq -nc --arg dataset "${dataset}" --arg location "${loc}" --argjson cnt "${cnt}" '
        {
          dataset: $dataset,
          location: $location,
          events_table_count: $cnt,
          status: "events_found"
        }
      ' >> "${TMP_PROJECT}"
    fi
  done < <(jq -r '.[] | [.datasetReference.datasetId, (.location // "US")] | @tsv' <<<"${DATASETS_JSON}")

  event_rows='[]'
  if [[ -s "${TMP_PROJECT}" ]]; then
    event_rows="$(jq -s '.' "${TMP_PROJECT}")"
  fi

  status="no_events_tables"
  if [[ "$(jq 'length' <<<"${event_rows}")" -gt 0 ]]; then
    status="events_tables_found"
  fi

  jq -nc \
    --arg project_id "${project}" \
    --arg status "${status}" \
    --argjson scanned "${scanned}" \
    --argjson event_rows "${event_rows}" '
    {
      project_id: $project_id,
      status: $status,
      scanned_datasets: $scanned,
      event_datasets: $event_rows
    }
  ' >> "${TMP_ALL}"

done

REPORT="$(jq -s '
  {
    summary: {
      total_projects: length,
      projects_with_events_tables: ([.[] | select(.status=="events_tables_found")] | length)
    },
    projects: .
  }
' "${TMP_ALL}")"

if [[ -n "${JSON_OUT}" ]]; then
  mkdir -p "$(dirname "${JSON_OUT}")"
  jq '.' <<<"${REPORT}" > "${JSON_OUT}"
  echo "Wrote enumeration discovery JSON: ${JSON_OUT}"
fi

jq -r '.projects[] | "project=\(.project_id) status=\(.status) scanned=\(.scanned_datasets) events_datasets=\(.event_datasets|length)"' <<<"${REPORT}"

if [[ "$(jq '.summary.projects_with_events_tables' <<<"${REPORT}")" -eq 0 ]]; then
  echo "No datasets with events_* tables were found across scanned projects." >&2
  rm -f "${TMP_ALL}"
  exit 1
fi

rm -f "${TMP_ALL}"
exit 0
