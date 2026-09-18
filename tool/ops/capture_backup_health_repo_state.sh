#!/usr/bin/env bash
set -euo pipefail

# Capture backup-provider health workflow repo state (variables/secrets/runs)
# into JSON/Markdown evidence artifacts.

REPO=""
WORKFLOW="backup-provider-config-health.yml"
LIMIT=20
JSON_OUT=""
MARKDOWN_OUT=""

usage() {
  cat <<USAGE
Usage: $0 [options]

Options:
  --repo <owner/name>     GitHub repository (required)
  --workflow <name>       Workflow name/file (default: ${WORKFLOW})
  --limit <n>             Number of recent runs to capture (default: ${LIMIT})
  --json <path>           Write JSON evidence
  --markdown <path>       Write Markdown evidence
  -h, --help              Show help
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      REPO="${2:-}"
      shift 2
      ;;
    --workflow)
      WORKFLOW="${2:-}"
      shift 2
      ;;
    --limit)
      LIMIT="${2:-}"
      shift 2
      ;;
    --json)
      JSON_OUT="${2:-}"
      shift 2
      ;;
    --markdown)
      MARKDOWN_OUT="${2:-}"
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

if [[ -z "${REPO}" ]]; then
  echo "--repo is required." >&2
  exit 1
fi

if ! [[ "${LIMIT}" =~ ^[0-9]+$ ]] || [[ "${LIMIT}" -le 0 ]]; then
  echo "--limit must be a positive integer." >&2
  exit 1
fi

for cmd in gh jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

if ! gh auth status >/dev/null 2>&1 &&
  [[ -z "${GH_TOKEN:-}" && -z "${GITHUB_TOKEN:-}" ]]; then
  echo "GitHub auth missing. Run: gh auth login" >&2
  echo "Or set GH_TOKEN/GITHUB_TOKEN (repo/workflow scopes)." >&2
  exit 1
fi

vars_tmp="$(mktemp)"
secrets_tmp="$(mktemp)"
runs_tmp="$(mktemp)"
vars_err="$(mktemp)"
secrets_err="$(mktemp)"
runs_err="$(mktemp)"

# Capture variables
set +e
gh variable list \
  --repo "${REPO}" \
  --json name,value,createdAt,updatedAt,visibility >"${vars_tmp}" 2>"${vars_err}"
vars_rc=$?
set -e
if [[ "${vars_rc}" -ne 0 ]]; then
  echo '[]' > "${vars_tmp}"
fi

# Capture secrets
set +e
gh secret list \
  --repo "${REPO}" \
  --json name,updatedAt,visibility >"${secrets_tmp}" 2>"${secrets_err}"
secrets_rc=$?
set -e
if [[ "${secrets_rc}" -ne 0 ]]; then
  echo '[]' > "${secrets_tmp}"
fi

# Capture recent runs for workflow
set +e
gh run list \
  --repo "${REPO}" \
  --workflow "${WORKFLOW}" \
  --limit "${LIMIT}" \
  --json databaseId,status,conclusion,event,createdAt,updatedAt,url,headBranch,displayTitle,workflowName >"${runs_tmp}" 2>"${runs_err}"
runs_rc=$?
set -e
if [[ "${runs_rc}" -ne 0 ]]; then
  echo '[]' > "${runs_tmp}"
fi

report_json="$(jq -n \
  --arg generated_at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --arg repo "${REPO}" \
  --arg workflow "${WORKFLOW}" \
  --argjson limit "${LIMIT}" \
  --argjson variables_exit "${vars_rc}" \
  --argjson secrets_exit "${secrets_rc}" \
  --argjson runs_exit "${runs_rc}" \
  --arg variables_error "$(tr '\n' ' ' < "${vars_err}" | sed 's/[[:space:]]\+/ /g' | xargs || true)" \
  --arg secrets_error "$(tr '\n' ' ' < "${secrets_err}" | sed 's/[[:space:]]\+/ /g' | xargs || true)" \
  --arg runs_error "$(tr '\n' ' ' < "${runs_err}" | sed 's/[[:space:]]\+/ /g' | xargs || true)" \
  --slurpfile variables "${vars_tmp}" \
  --slurpfile secrets "${secrets_tmp}" \
  --slurpfile runs "${runs_tmp}" \
  '{
    generated_at: $generated_at,
    repo: $repo,
    workflow: $workflow,
    limit: $limit,
    command_exit_codes: {
      variables: $variables_exit,
      secrets: $secrets_exit,
      runs: $runs_exit
    },
    command_errors: {
      variables: $variables_error,
      secrets: $secrets_error,
      runs: $runs_error
    },
    required_checks: {
      variables: {
        BACKUP_HEALTH_GCP_PROJECT: (([$variables[0][]?.name] | index("BACKUP_HEALTH_GCP_PROJECT")) != null),
        BACKUP_HEALTH_BQ_DATASET: (([$variables[0][]?.name] | index("BACKUP_HEALTH_BQ_DATASET")) != null),
        BACKUP_HEALTH_BQ_LOCATION: (([$variables[0][]?.name] | index("BACKUP_HEALTH_BQ_LOCATION")) != null),
        BACKUP_HEALTH_DRY_RUN: (([$variables[0][]?.name] | index("BACKUP_HEALTH_DRY_RUN")) != null)
      },
      secrets: {
        GCP_SERVICE_ACCOUNT_KEY: (([$secrets[0][]?.name] | index("GCP_SERVICE_ACCOUNT_KEY")) != null),
        BACKUP_HEALTH_SLACK_WEBHOOK_URL: (([$secrets[0][]?.name] | index("BACKUP_HEALTH_SLACK_WEBHOOK_URL")) != null)
      }
    },
    variables: $variables[0],
    secrets: $secrets[0],
    runs: $runs[0]
  }')"

if [[ -n "${JSON_OUT}" ]]; then
  mkdir -p "$(dirname "${JSON_OUT}")"
  jq '.' <<< "${report_json}" > "${JSON_OUT}"
  echo "Wrote JSON evidence: ${JSON_OUT}"
fi

if [[ -n "${MARKDOWN_OUT}" ]]; then
  mkdir -p "$(dirname "${MARKDOWN_OUT}")"
  {
    echo "# Backup Health Repo State Snapshot"
    echo
    echo "- Generated At (UTC): \`$(jq -r '.generated_at' <<< "${report_json}")\`"
    echo "- Repo: \`$(jq -r '.repo' <<< "${report_json}")\`"
    echo "- Workflow: \`$(jq -r '.workflow' <<< "${report_json}")\`"
    echo
    echo "## Required Checks"
    echo
    echo "- Variable BACKUP_HEALTH_GCP_PROJECT: \`$(jq -r '.required_checks.variables.BACKUP_HEALTH_GCP_PROJECT' <<< "${report_json}")\`"
    echo "- Variable BACKUP_HEALTH_BQ_DATASET: \`$(jq -r '.required_checks.variables.BACKUP_HEALTH_BQ_DATASET' <<< "${report_json}")\`"
    echo "- Variable BACKUP_HEALTH_BQ_LOCATION: \`$(jq -r '.required_checks.variables.BACKUP_HEALTH_BQ_LOCATION' <<< "${report_json}")\`"
    echo "- Variable BACKUP_HEALTH_DRY_RUN: \`$(jq -r '.required_checks.variables.BACKUP_HEALTH_DRY_RUN' <<< "${report_json}")\`"
    echo "- Secret GCP_SERVICE_ACCOUNT_KEY: \`$(jq -r '.required_checks.secrets.GCP_SERVICE_ACCOUNT_KEY' <<< "${report_json}")\`"
    echo "- Secret BACKUP_HEALTH_SLACK_WEBHOOK_URL: \`$(jq -r '.required_checks.secrets.BACKUP_HEALTH_SLACK_WEBHOOK_URL' <<< "${report_json}")\`"
    echo
    echo "## Recent Runs"
    echo
    if [[ "$(jq '(.runs // []) | length' <<< "${report_json}")" -eq 0 ]]; then
      echo "- (none)"
    else
      jq -r '
        .[] | "- id=\(.databaseId) status=\(.status) conclusion=\(.conclusion // "") event=\(.event) branch=\(.headBranch // "") url=\(.url)"
      ' <<< "$(jq '.runs[:10]' <<< "${report_json}")"
    fi
  } > "${MARKDOWN_OUT}"
  echo "Wrote Markdown evidence: ${MARKDOWN_OUT}"
fi

rm -f "${vars_tmp}" "${secrets_tmp}" "${runs_tmp}" "${vars_err}" "${secrets_err}" "${runs_err}"
