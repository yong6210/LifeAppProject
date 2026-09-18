#!/usr/bin/env bash
set -euo pipefail

# Run backup health manual gate and capture GitHub repo state snapshots
# before/after execution.

REPO=""
PROJECT_ID=""
DATASET=""
BQ_LOCATION=""
DRY_RUN="true"
REF=""
GCP_KEY_FILE=""
SLACK_WEBHOOK_URL=""
WAIT_FLAG="true"
PREFIX=""
WORKFLOW_NAME="backup-provider-config-health.yml"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MANUAL_GATE_SCRIPT="${ROOT_DIR}/tool/ops/run_backup_health_workflow_manual_gate.sh"
SNAPSHOT_SCRIPT="${ROOT_DIR}/tool/ops/capture_backup_health_repo_state.sh"

usage() {
  cat <<USAGE
Usage: $0 [options]

Options:
  --repo <owner/name>        GitHub repository (required)
  --project <id>             GCP project id (required)
  --dataset <name>           BigQuery dataset (optional)
  --location <region>        BigQuery location (optional)
  --dry-run <true|false>     Workflow dry-run flag (default: true)
  --ref <branch>             Workflow ref branch (default: repo default branch)
  --gcp-key-file <path>      GCP service account key file (optional)
  --slack-webhook-url <url>  Slack webhook secret value (optional)
  --wait <true|false>        Wait for workflow completion (default: true)
  --prefix <path-prefix>     Snapshot artifact path prefix
                             (default: docs/review/<date>_backup-provider-health_manual-gate)
  -h, --help                 Show help
USAGE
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
    --ref)
      REF="${2:-}"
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
    --wait)
      WAIT_FLAG="${2:-}"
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

if [[ -z "${REPO}" || -z "${PROJECT_ID}" ]]; then
  echo "--repo and --project are required." >&2
  exit 1
fi

if [[ "${DRY_RUN}" != "true" && "${DRY_RUN}" != "false" ]]; then
  echo "--dry-run must be true or false." >&2
  exit 1
fi

if [[ "${WAIT_FLAG}" != "true" && "${WAIT_FLAG}" != "false" ]]; then
  echo "--wait must be true or false." >&2
  exit 1
fi

for cmd in gh jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

for script in "${MANUAL_GATE_SCRIPT}" "${SNAPSHOT_SCRIPT}"; do
  if [[ ! -x "${script}" ]]; then
    echo "Missing script: ${script}" >&2
    exit 1
  fi
done

if [[ -z "${PREFIX}" ]]; then
  PREFIX="docs/review/$(date +%F)_backup-provider-health_manual-gate"
fi

if ! gh auth status >/dev/null 2>&1 &&
  [[ -z "${GH_TOKEN:-}" && -z "${GITHUB_TOKEN:-}" ]]; then
  echo "GitHub auth missing. Run: gh auth login" >&2
  echo "Or set GH_TOKEN/GITHUB_TOKEN (repo/workflow scopes)." >&2
  exit 1
fi

before_json="${PREFIX}_repo-state.before.json"
before_md="${PREFIX}_repo-state.before.md"
after_json="${PREFIX}_repo-state.after.json"
after_md="${PREFIX}_repo-state.after.md"
manual_log="${PREFIX}_manual-gate.log"

mkdir -p "$(dirname "${PREFIX}")"

echo "[1/3] Capturing repo state (before)"
"${SNAPSHOT_SCRIPT}" \
  --repo "${REPO}" \
  --workflow "${WORKFLOW_NAME}" \
  --json "${before_json}" \
  --markdown "${before_md}" >/dev/null

manual_args=(
  --repo "${REPO}"
  --project "${PROJECT_ID}"
  --dry-run "${DRY_RUN}"
)
if [[ -n "${REF}" ]]; then
  manual_args+=(--ref "${REF}")
fi

if [[ -n "${DATASET}" ]]; then
  manual_args+=(--dataset "${DATASET}")
fi
if [[ -n "${BQ_LOCATION}" ]]; then
  manual_args+=(--location "${BQ_LOCATION}")
fi
if [[ -n "${GCP_KEY_FILE}" ]]; then
  manual_args+=(--gcp-key-file "${GCP_KEY_FILE}")
fi
if [[ -n "${SLACK_WEBHOOK_URL}" ]]; then
  manual_args+=(--slack-webhook-url "${SLACK_WEBHOOK_URL}")
fi
if [[ "${WAIT_FLAG}" == "true" ]]; then
  manual_args+=(--wait)
fi

echo "[2/3] Running manual gate"
set +e
"${MANUAL_GATE_SCRIPT}" "${manual_args[@]}" 2>&1 | tee "${manual_log}"
manual_rc=${PIPESTATUS[0]}
set -e

echo "[3/3] Capturing repo state (after)"
"${SNAPSHOT_SCRIPT}" \
  --repo "${REPO}" \
  --workflow "${WORKFLOW_NAME}" \
  --json "${after_json}" \
  --markdown "${after_md}" >/dev/null

echo "Artifacts:"
echo "  - ${before_md}"
echo "  - ${before_json}"
echo "  - ${manual_log}"
echo "  - ${after_md}"
echo "  - ${after_json}"

exit "${manual_rc}"
