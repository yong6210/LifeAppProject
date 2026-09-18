#!/usr/bin/env bash
set -euo pipefail

# Bootstrap GitHub repo variables/secrets used by backup-provider health workflow.
# Example:
#   tool/ops/bootstrap_backup_health_repo_config.sh \
#     --project life-app-prod-8b6e4 \
#     --dataset analytics_life_app_prod_8b6e4 \
#     --location US \
#     --repo owner/repo \
#     --dry-run false \
#     --gcp-key-file ./gcp-service-account.json \
#     --slack-webhook-url https://hooks.slack.com/services/XXX/YYY/ZZZ
#
# Note:
# - For cross-project discovery, use:
#   tool/ops/discover_backup_health_bq_cross_project.sh --projects ...
# - GitHub auth can use either:
#   (1) `gh auth login`
#   (2) `GH_TOKEN` / `GITHUB_TOKEN` env vars (repo/workflow scopes)

REPO=""
PROJECT_ID=""
DATASET=""
BQ_LOCATION=""
WORKFLOW_DRY_RUN="false"
GCP_KEY_FILE=""
SLACK_WEBHOOK_URL=""
PRINT_ONLY="false"
AUTO_DISCOVER="false"
DISCOVER_LOCATIONS="US,asia-northeast3,asia-northeast1,EU"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DISCOVER_SCRIPT="${ROOT_DIR}/tool/ops/discover_backup_health_bq_source.sh"

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --repo <owner/name>        GitHub repository (default: current repo via gh)
  --project <id>             GCP project id (required)
  --dataset <name>           BigQuery dataset (optional; if omitted, keep existing repo var or auto-discover)
  --location <region>        BigQuery location (optional, e.g. US, asia-northeast3)
  --auto-discover            Auto-detect dataset/location using discovery script
  --discover-locations <csv> Locations for auto-discovery (default: ${DISCOVER_LOCATIONS})
  --dry-run <true|false>     Default workflow dry-run mode (default: false)
  --gcp-key-file <path>      Service account JSON file path (optional)
  --slack-webhook-url <url>  Slack webhook secret value (optional)
  --print-only               Print planned gh commands without applying
  -h, --help                 Show this help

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
    --auto-discover)
      AUTO_DISCOVER="true"
      shift
      ;;
    --discover-locations)
      DISCOVER_LOCATIONS="${2:-}"
      shift 2
      ;;
    --dry-run)
      WORKFLOW_DRY_RUN="${2:-}"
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
    --print-only)
      PRINT_ONLY="true"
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

if [[ -z "${PROJECT_ID}" ]]; then
  echo "Missing required --project." >&2
  exit 1
fi

if [[ "${WORKFLOW_DRY_RUN}" != "true" && "${WORKFLOW_DRY_RUN}" != "false" ]]; then
  echo "--dry-run must be true or false." >&2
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

  match_count="$(jq '[.[] | select(.status == "match")] | length' "${discovery_json}")"
  if [[ "${match_count}" -eq 1 ]]; then
    DATASET="$(jq -r '[.[] | select(.status == "match")][0].dataset' "${discovery_json}")"
    BQ_LOCATION="$(jq -r '[.[] | select(.status == "match")][0].location' "${discovery_json}")"
    echo "Auto-discovered dataset/location: ${DATASET} / ${BQ_LOCATION}"
  elif [[ "${match_count}" -gt 1 ]]; then
    echo "Auto-discovery found multiple matches. Specify --dataset/--location explicitly." >&2
    jq -r '.[] | select(.status == "match") | "- dataset=\(.dataset) location=\(.location)"' "${discovery_json}" >&2
    rm -f "${discovery_json}"
    exit 1
  else
    echo "Auto-discovery did not find a valid dataset/location." >&2
    echo "Discovery stdout:" >&2
    sed -n '1,80p' "${discovery_stdout_log}" >&2
    echo "Discovery stderr:" >&2
    sed -n '1,80p' "${discovery_stderr_log}" >&2
    if [[ "${discovery_exit}" -ne 0 ]]; then
      echo "Discovery exit code: ${discovery_exit}" >&2
    fi
    rm -f "${discovery_stdout_log}" "${discovery_stderr_log}"
    rm -f "${discovery_json}"
    exit 1
  fi
  rm -f "${discovery_stdout_log}" "${discovery_stderr_log}"
  rm -f "${discovery_json}"
fi

if [[ "${PRINT_ONLY}" != "true" ]]; then
  if ! command -v gh >/dev/null 2>&1; then
    echo "gh CLI not found. Install GitHub CLI first." >&2
    exit 1
  fi
  if ! gh auth status >/dev/null 2>&1 &&
    [[ -z "${GH_TOKEN:-}" && -z "${GITHUB_TOKEN:-}" ]]; then
    echo "GitHub auth missing. Run: gh auth login" >&2
    echo "Or set GH_TOKEN/GITHUB_TOKEN (repo/workflow scopes)." >&2
    exit 1
  fi
fi

if [[ -z "${REPO}" ]]; then
  if [[ "${PRINT_ONLY}" == "true" ]]; then
    echo "Missing --repo in --print-only mode." >&2
    exit 1
  fi
  REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
fi

if [[ -n "${GCP_KEY_FILE}" && ! -f "${GCP_KEY_FILE}" ]]; then
  echo "GCP key file not found: ${GCP_KEY_FILE}" >&2
  exit 1
fi

commands=(
  "gh variable set BACKUP_HEALTH_GCP_PROJECT --repo ${REPO} --body ${PROJECT_ID}"
  "gh variable set BACKUP_HEALTH_DRY_RUN --repo ${REPO} --body ${WORKFLOW_DRY_RUN}"
)

if [[ -n "${DATASET}" ]]; then
  commands+=("gh variable set BACKUP_HEALTH_BQ_DATASET --repo ${REPO} --body ${DATASET}")
fi

if [[ -n "${BQ_LOCATION}" ]]; then
  commands+=("gh variable set BACKUP_HEALTH_BQ_LOCATION --repo ${REPO} --body ${BQ_LOCATION}")
fi

if [[ -n "${GCP_KEY_FILE}" ]]; then
  commands+=("gh secret set GCP_SERVICE_ACCOUNT_KEY --repo ${REPO} < ${GCP_KEY_FILE}")
else
  commands+=("gh secret list --repo ${REPO}  # verify GCP_SERVICE_ACCOUNT_KEY exists")
fi

if [[ -n "${SLACK_WEBHOOK_URL}" ]]; then
  commands+=("gh secret set BACKUP_HEALTH_SLACK_WEBHOOK_URL --repo ${REPO} --body <redacted>")
fi

echo "Planned actions for repo ${REPO}:"
for cmd in "${commands[@]}"; do
  echo "  - ${cmd}"
done

if [[ -z "${DATASET}" ]]; then
  echo "  - note: BACKUP_HEALTH_BQ_DATASET is not updated in this run (dataset unset)"
fi

if [[ "${PRINT_ONLY}" == "true" ]]; then
  echo "print-only mode: no changes applied."
  exit 0
fi

gh variable set BACKUP_HEALTH_GCP_PROJECT --repo "${REPO}" --body "${PROJECT_ID}"
gh variable set BACKUP_HEALTH_DRY_RUN --repo "${REPO}" --body "${WORKFLOW_DRY_RUN}"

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

if [[ -n "${GCP_KEY_FILE}" ]]; then
  gh secret set GCP_SERVICE_ACCOUNT_KEY --repo "${REPO}" < "${GCP_KEY_FILE}"
else
  existing_gcp_secret="$(gh secret list --repo "${REPO}" --json name -q '.[] | select(.name==\"GCP_SERVICE_ACCOUNT_KEY\") | .name' 2>/dev/null || true)"
  if [[ -z "${existing_gcp_secret}" ]]; then
    echo "Warning: GCP_SERVICE_ACCOUNT_KEY is not configured on repo ${REPO}." >&2
    echo "Set --gcp-key-file <path> in this command or configure repo secret manually." >&2
  else
    echo "Confirmed existing repo secret: GCP_SERVICE_ACCOUNT_KEY"
  fi
fi

if [[ -n "${SLACK_WEBHOOK_URL}" ]]; then
  gh secret set BACKUP_HEALTH_SLACK_WEBHOOK_URL --repo "${REPO}" --body "${SLACK_WEBHOOK_URL}"
fi

echo "Repository backup health workflow config applied."
