#!/usr/bin/env bash
set -euo pipefail

# Cross-project discovery for backup health-check BigQuery source.
# It runs discover_backup_health_bq_source.sh per project and aggregates results.
#
# Example:
#   tool/ops/discover_backup_health_bq_cross_project.sh \
#     --projects life-app-prod-8b6e4,life-app-dev,life-app-ed218 \
#     --locations US,asia-northeast3 \
#     --json docs/review/backup-health-cross-project-discovery.json

PROJECTS=""
LOCATIONS="US,asia-northeast3,asia-northeast1,EU"
DATASETS=""
JSON_OUT=""
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DISCOVER_SCRIPT="${ROOT_DIR}/tool/ops/discover_backup_health_bq_source.sh"

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --projects <csv>      Project ids (optional; default: gcloud projects list)
  --locations <csv>     Candidate locations (default: ${LOCATIONS})
  --datasets <csv>      Candidate dataset ids passed to per-project discovery
  --json <path>         Write aggregate JSON report
  -h, --help            Show this help
EOF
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

if [[ ! -x "${DISCOVER_SCRIPT}" ]]; then
  echo "Discovery script not found or not executable: ${DISCOVER_SCRIPT}" >&2
  exit 1
fi

for cmd in jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

project_list=""
if [[ -n "${PROJECTS}" ]]; then
  IFS=',' read -r -a provided_projects <<< "${PROJECTS}"
  for p in "${provided_projects[@]}"; do
    p_trimmed="$(echo "${p}" | xargs)"
    if [[ -n "${p_trimmed}" ]]; then
      project_list="${project_list}${p_trimmed}"$'\n'
    fi
  done
else
  if ! command -v gcloud >/dev/null 2>&1; then
    echo "gcloud is required when --projects is omitted." >&2
    exit 1
  fi
  project_list="$(gcloud projects list --format='value(projectId)' 2>/dev/null || true)"
fi

if [[ -z "${project_list}" ]]; then
  echo "No projects provided/found." >&2
  exit 1
fi

aggregate='[]'
total_projects=0
matched_projects=0

while IFS= read -r project_id; do
  if [[ -z "${project_id}" ]]; then
    continue
  fi
  total_projects=$((total_projects + 1))

  per_project_json="$(mktemp)"
  per_stdout="$(mktemp)"
  per_stderr="$(mktemp)"

  set +e
  discover_args=(
    --project "${project_id}"
    --locations "${LOCATIONS}"
    --json "${per_project_json}"
  )
  if [[ -n "${DATASETS}" ]]; then
    discover_args+=(--datasets "${DATASETS}")
  fi
  "${DISCOVER_SCRIPT}" "${discover_args[@]}" >"${per_stdout}" 2>"${per_stderr}"
  per_exit=$?
  set -e

  match_count="$(jq '[.[] | select(.status == "match")] | length' "${per_project_json}")"
  if [[ "${match_count}" -gt 0 ]]; then
    matched_projects=$((matched_projects + 1))
    echo "MATCH project=${project_id} count=${match_count}"
  else
    echo "NO_MATCH project=${project_id}"
  fi

  stderr_preview="$(sed -n '1,4p' "${per_stderr}" | tr '\n' ' ' | sed 's/[[:space:]]\+/ /g')"
  if [[ -z "${stderr_preview}" ]]; then
    stderr_preview="(no stderr)"
  fi

  aggregate="$(jq \
    --arg project_id "${project_id}" \
    --argjson exit_code "${per_exit}" \
    --argjson match_count "${match_count}" \
    --arg stderr_preview "${stderr_preview}" \
    --slurpfile rows "${per_project_json}" \
    '. + [{project_id: $project_id, exit_code: $exit_code, match_count: $match_count, stderr_preview: $stderr_preview, rows: $rows[0]}]' <<< "${aggregate}")"

  rm -f "${per_project_json}" "${per_stdout}" "${per_stderr}"
done <<< "${project_list}"

report="$(jq -n \
  --argjson total_projects "${total_projects}" \
  --argjson matched_projects "${matched_projects}" \
  --arg datasets "${DATASETS}" \
  --argjson projects "${aggregate}" \
  '{summary: {total_projects: $total_projects, matched_projects: $matched_projects, datasets: $datasets}, projects: $projects}')"

if [[ -n "${JSON_OUT}" ]]; then
  mkdir -p "$(dirname "${JSON_OUT}")"
  jq '.' <<< "${report}" > "${JSON_OUT}"
  echo "Wrote cross-project discovery JSON: ${JSON_OUT}"
fi

if [[ "${matched_projects}" -eq 0 ]]; then
  echo "No matching project/dataset/location found in scanned projects." >&2
  exit 1
fi

echo "Found matches in ${matched_projects}/${total_projects} project(s)."
