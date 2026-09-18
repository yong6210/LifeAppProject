#!/usr/bin/env bash
set -euo pipefail

# Configure backup health workflow vars/secrets and trigger one manual run.
#
# Example:
#   tool/ops/run_backup_health_workflow_manual_gate.sh \
#     --repo yong6210/Flutter_Project_1 \
#     --project life-app-prod-8b6e4 \
#     --dataset analytics_life_app_prod_8b6e4 \
#     --dry-run true \
#     --gcp-key-file /path/to/key.json \
#     --wait
#
# GitHub auth can use either:
# - `gh auth login`
# - `GH_TOKEN` / `GITHUB_TOKEN` env vars (repo/workflow scopes)

REPO=""
PROJECT_ID=""
DATASET=""
BQ_LOCATION=""
DRY_RUN="true"
GCP_KEY_FILE=""
SLACK_WEBHOOK_URL=""
REF=""
WAIT_FOR_RUN="false"
AUTO_DISCOVER="true"
DISCOVER_LOCATIONS="US,asia-northeast3,asia-northeast1,EU"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DISCOVER_SCRIPT="${ROOT_DIR}/tool/ops/discover_backup_health_bq_source.sh"

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --repo <owner/name>        GitHub repository (required)
  --project <id>             GCP project id (required)
  --dataset <name>           BigQuery dataset (optional; if omitted, keep existing repo var or auto-discover)
  --location <region>        BigQuery location (optional)
  --dry-run <true|false>     Workflow dry-run flag (default: true)
  --gcp-key-file <path>      JSON key file for GCP_SERVICE_ACCOUNT_KEY secret (optional)
  --slack-webhook-url <url>  BACKUP_HEALTH_SLACK_WEBHOOK_URL secret (optional)
  --ref <branch>             Workflow ref branch (default: repo default branch)
  --auto-discover <bool>     Auto-discover dataset/location when missing (default: true)
  --discover-locations <csv> Candidate locations for auto-discovery (default: ${DISCOVER_LOCATIONS})
  --wait                     Wait/watch for workflow completion
  -h, --help                 Show help

Auth:
  - gh auth login
  - or GH_TOKEN/GITHUB_TOKEN env vars (repo/workflow scopes)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      REPO="${2:-}"
      shift 2
      ;;
    --project)
      PROJECT_ID="${2:-}"
      shift 2
      ;;
    --dataset)
      DATASET="${2:-}"
      shift 2
      ;;
    --location)
      BQ_LOCATION="${2:-}"
      shift 2
      ;;
    --dry-run)
      DRY_RUN="${2:-}"
      shift 2
      ;;
    --gcp-key-file)
      GCP_KEY_FILE="${2:-}"
      shift 2
      ;;
    --slack-webhook-url)
      SLACK_WEBHOOK_URL="${2:-}"
      shift 2
      ;;
    --ref)
      REF="${2:-}"
      shift 2
      ;;
    --auto-discover)
      AUTO_DISCOVER="${2:-}"
      shift 2
      ;;
    --discover-locations)
      DISCOVER_LOCATIONS="${2:-}"
      shift 2
      ;;
    --wait)
      WAIT_FOR_RUN="true"
      shift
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

if [[ -z "${REPO}" || -z "${PROJECT_ID}" ]]; then
  echo "--repo and --project are required." >&2
  exit 1
fi

if [[ "${DRY_RUN}" != "true" && "${DRY_RUN}" != "false" ]]; then
  echo "--dry-run must be true or false." >&2
  exit 1
fi

if [[ "${AUTO_DISCOVER}" != "true" && "${AUTO_DISCOVER}" != "false" ]]; then
  echo "--auto-discover must be true or false." >&2
  exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "gh CLI not found." >&2
  exit 1
fi

if [[ "${AUTO_DISCOVER}" == "true" ]] && ! command -v jq >/dev/null 2>&1; then
  echo "jq is required when --auto-discover=true." >&2
  exit 1
fi

if ! gh auth status >/dev/null 2>&1 &&
  [[ -z "${GH_TOKEN:-}" && -z "${GITHUB_TOKEN:-}" ]]; then
  echo "GitHub auth missing. Run: gh auth login" >&2
  echo "Or set GH_TOKEN/GITHUB_TOKEN (repo/workflow scopes)." >&2
  exit 1
fi

if [[ -z "${REF}" ]]; then
  REF="$(gh api "repos/${REPO}" -q '.default_branch' 2>/dev/null || true)"
  if [[ -z "${REF}" || "${REF}" == "null" ]]; then
    REF="main"
  fi
  echo "Using default branch ref: ${REF}"
fi

if ! gh api "repos/${REPO}/git/ref/heads/${REF}" >/dev/null 2>&1; then
  echo "Workflow ref branch not found: ${REF}" >&2
  echo "Use --ref with an existing branch on ${REPO}." >&2
  exit 1
fi

if [[ "${AUTO_DISCOVER}" == "true" && ( -z "${DATASET}" || -z "${BQ_LOCATION}" ) ]]; then
  if [[ ! -x "${DISCOVER_SCRIPT}" ]]; then
    echo "Discovery script not found or not executable: ${DISCOVER_SCRIPT}" >&2
    exit 1
  fi

  discover_locations="${DISCOVER_LOCATIONS}"
  if [[ -n "${BQ_LOCATION}" ]]; then
    discover_locations="${BQ_LOCATION}"
  fi

  discover_args=(
    --project "${PROJECT_ID}"
    --locations "${discover_locations}"
  )
  if [[ -n "${DATASET}" ]]; then
    discover_args+=(--datasets "${DATASET}")
  fi

  discovery_json="$(mktemp)"
  discovery_stdout_log="$(mktemp)"
  discovery_stderr_log="$(mktemp)"
  set +e
  "${DISCOVER_SCRIPT}" \
    "${discover_args[@]}" \
    --json "${discovery_json}" >"${discovery_stdout_log}" 2>"${discovery_stderr_log}"
  discovery_exit=$?
  set -e

  match_count=0
  if [[ -s "${discovery_json}" ]]; then
    match_count="$(jq '[.[] | select(.status == "match")] | length' "${discovery_json}" 2>/dev/null || echo "0")"
  fi
  if [[ "${match_count}" -eq 1 ]]; then
    discovered_dataset="$(jq -r '[.[] | select(.status == "match")][0].dataset' "${discovery_json}")"
    discovered_location="$(jq -r '[.[] | select(.status == "match")][0].location' "${discovery_json}")"
    if [[ -z "${DATASET}" ]]; then
      DATASET="${discovered_dataset}"
    fi
    if [[ -z "${BQ_LOCATION}" ]]; then
      BQ_LOCATION="${discovered_location}"
    fi
    echo "Auto-discovered dataset/location: ${discovered_dataset} / ${discovered_location}"
  elif [[ "${match_count}" -gt 1 ]]; then
    echo "Auto-discovery found multiple matches. Specify --dataset/--location explicitly." >&2
    jq -r '.[] | select(.status == "match") | "- dataset=\(.dataset) location=\(.location)"' "${discovery_json}" >&2
    rm -f "${discovery_json}" "${discovery_stdout_log}" "${discovery_stderr_log}"
    exit 1
  else
    echo "Auto-discovery did not find a valid dataset/location; continuing without auto-populated values." >&2
    if [[ "${discovery_exit}" -ne 0 ]]; then
      echo "Discovery exit code: ${discovery_exit}" >&2
    fi
    sed -n '1,40p' "${discovery_stderr_log}" >&2 || true
  fi
  rm -f "${discovery_json}" "${discovery_stdout_log}" "${discovery_stderr_log}"
fi

if [[ -n "${GCP_KEY_FILE}" && ! -f "${GCP_KEY_FILE}" ]]; then
  echo "GCP key file not found: ${GCP_KEY_FILE}" >&2
  exit 1
fi

echo "[1/4] Setting repository variables"
gh variable set BACKUP_HEALTH_GCP_PROJECT --repo "${REPO}" --body "${PROJECT_ID}"
gh variable set BACKUP_HEALTH_DRY_RUN --repo "${REPO}" --body "${DRY_RUN}"
if [[ -n "${DATASET}" ]]; then
  gh variable set BACKUP_HEALTH_BQ_DATASET --repo "${REPO}" --body "${DATASET}"
else
  echo "Skipping BACKUP_HEALTH_BQ_DATASET update (dataset unset)."
fi
if [[ -n "${BQ_LOCATION}" ]]; then
  gh variable set BACKUP_HEALTH_BQ_LOCATION --repo "${REPO}" --body "${BQ_LOCATION}"
fi

if [[ -z "${DATASET}" ]]; then
  existing_dataset="$(gh variable get BACKUP_HEALTH_BQ_DATASET --repo "${REPO}" 2>/dev/null || true)"
  if [[ -z "${existing_dataset}" ]]; then
    echo "Warning: dataset is unset and BACKUP_HEALTH_BQ_DATASET is missing on repo." >&2
    echo "Workflow may fallback to default analytics_<project> and fail if GA4 export dataset differs." >&2
  else
    echo "Using existing repo dataset variable: ${existing_dataset}"
  fi
fi

echo "[2/4] Setting repository secrets (if provided)"
if [[ -n "${GCP_KEY_FILE}" ]]; then
  gh secret set GCP_SERVICE_ACCOUNT_KEY --repo "${REPO}" < "${GCP_KEY_FILE}"
fi
if [[ -n "${SLACK_WEBHOOK_URL}" ]]; then
  gh secret set BACKUP_HEALTH_SLACK_WEBHOOK_URL --repo "${REPO}" --body "${SLACK_WEBHOOK_URL}"
fi

existing_gcp_secret="$(gh secret list --repo "${REPO}" --json name -q '.[] | select(.name=="GCP_SERVICE_ACCOUNT_KEY") | .name' 2>/dev/null || true)"
if [[ -z "${existing_gcp_secret}" ]]; then
  echo "Missing required repo secret: GCP_SERVICE_ACCOUNT_KEY" >&2
  echo "Provide --gcp-key-file <path> or configure the secret on repo ${REPO} first." >&2
  exit 1
fi

echo "[3/4] Triggering workflow_dispatch run"
workflow_path=".github/workflows/backup-provider-config-health.yml"
workflow_registered="$(gh workflow list \
  --repo "${REPO}" \
  --all \
  --json path \
  -q ".[] | select(.path==\"${workflow_path}\") | .path" 2>/dev/null || true)"
if [[ -z "${workflow_registered}" ]]; then
  workflow_exists_on_ref="false"
  if gh api "repos/${REPO}/contents/${workflow_path}?ref=${REF}" >/dev/null 2>&1; then
    workflow_exists_on_ref="true"
  fi
  if [[ "${workflow_exists_on_ref}" == "true" ]]; then
    echo "Workflow file exists on ref '${REF}' but is not registered on repo default branch." >&2
    echo "Publish/merge ${workflow_path} to default branch, then re-run manual gate." >&2
  else
    echo "Workflow file not found on repo (${workflow_path}) for ref '${REF}'." >&2
    echo "Add/push the workflow file first, then re-run manual gate." >&2
  fi
  exit 1
fi

run_args=(
  --repo "${REPO}"
  --ref "${REF}"
  -f "project_id=${PROJECT_ID}"
  -f "dry_run=${DRY_RUN}"
)
if [[ -n "${DATASET}" ]]; then
  run_args+=(-f "dataset=${DATASET}")
fi
if [[ -n "${BQ_LOCATION}" ]]; then
  run_args+=(-f "bq_location=${BQ_LOCATION}")
fi
dispatch_started_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
set +e
run_output="$(gh workflow run backup-provider-config-health.yml "${run_args[@]}" 2>&1)"
run_rc=$?
set -e
printf '%s\n' "${run_output}"
if [[ "${run_rc}" -ne 0 ]]; then
  exit "${run_rc}"
fi

run_url="$(printf '%s\n' "${run_output}" | grep -Eo 'https://github.com/[^[:space:]]+/actions/runs/[0-9]+' | tail -n 1 || true)"

echo "[4/4] Fetching latest workflow run"
latest_run_id=""
if [[ -n "${run_url}" ]]; then
  latest_run_id="${run_url##*/}"
fi

for attempt in {1..10}; do
  if [[ -n "${latest_run_id}" && "${latest_run_id}" != "null" ]]; then
    break
  fi
  latest_run_id="$(gh run list \
    --repo "${REPO}" \
    --workflow backup-provider-config-health.yml \
    --event workflow_dispatch \
    --json databaseId,createdAt \
    -q "[.[] | select(.createdAt >= \"${dispatch_started_at}\")][0].databaseId" 2>/dev/null || true)"
  if [[ -n "${latest_run_id}" && "${latest_run_id}" != "null" ]]; then
    break
  fi
  sleep 3
done

if [[ -z "${latest_run_id}" || "${latest_run_id}" == "null" ]]; then
  echo "No workflow run id found after retries. Check run list manually." >&2
  exit 1
fi

echo "Run started: ${latest_run_id}"
gh run view "${latest_run_id}" --repo "${REPO}"

if [[ "${WAIT_FOR_RUN}" == "true" ]]; then
  gh run watch "${latest_run_id}" --repo "${REPO}"
  gh run view "${latest_run_id}" --repo "${REPO}" --json status,conclusion,url
fi
