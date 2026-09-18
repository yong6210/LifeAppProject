#!/usr/bin/env bash
set -euo pipefail

# Run one full backup-health unblock iteration:
# 1) auth prerequisite check
# 2) preflight
# 3) action-items generation from latest preflight summary
# 4) iteration summary report
#
# Example:
#   tool/ops/run_backup_health_unblock_iteration.sh \
#     --repo yong6210/Flutter_Project_1 \
#     --target-project life-app-prod-8b6e4 \
#     --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
#     --locations US,asia-northeast3 \
#     --date-tag 2026-03-08

REPO="yong6210/Flutter_Project_1"
TARGET_PROJECT="life-app-prod-8b6e4"
PROJECTS="life-app-dev,life-app-ed218,life-app-prod-8b6e4"
LOCATIONS="US,asia-northeast3"
DATE_TAG="$(date +%F)"
REVIEW_DIR="docs/review"
ATTEMPT_MANUAL_GATE_IF_READY="false"
MANUAL_GATE_DRY_RUN="true"
MANUAL_GATE_WAIT="true"
MANUAL_GATE_PREFIX=""
MANUAL_GATE_DATASET=""
MANUAL_GATE_LOCATION=""
MANUAL_GATE_GCP_KEY_FILE=""
MANUAL_GATE_SLACK_WEBHOOK_URL=""

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
AUTH_CHECK_SCRIPT="${ROOT_DIR}/tool/ops/check_backup_health_auth_prerequisites.sh"
PREFLIGHT_SCRIPT="${ROOT_DIR}/tool/ops/run_backup_health_unblock_preflight.sh"
ACTION_ITEMS_SCRIPT="${ROOT_DIR}/tool/ops/generate_backup_health_unblock_action_items.sh"
MANUAL_GATE_WRAPPER_SCRIPT="${ROOT_DIR}/tool/ops/run_backup_health_manual_gate_with_snapshots.sh"

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --repo <owner/name>        GitHub repository (default: ${REPO})
  --target-project <id>      Target GCP project (default: ${TARGET_PROJECT})
  --projects <csv>           Projects for discovery/diagnosis (default: ${PROJECTS})
  --locations <csv>          Candidate locations (default: ${LOCATIONS})
  --date-tag <YYYY-MM-DD>    Artifact date tag (default: today)
  --review-dir <path>        Review output directory (default: ${REVIEW_DIR})
  --attempt-manual-gate-if-ready <true|false>
                             Run manual-gate wrapper when preflight is ready (default: ${ATTEMPT_MANUAL_GATE_IF_READY})
  --manual-gate-dry-run <true|false>
                             Dry-run flag for manual-gate wrapper (default: ${MANUAL_GATE_DRY_RUN})
  --manual-gate-wait <true|false>
                             Wait flag for manual-gate wrapper (default: ${MANUAL_GATE_WAIT})
  --manual-gate-prefix <path-prefix>
                             Prefix for manual-gate artifacts (optional)
  --manual-gate-dataset <name>
                             Dataset input for manual-gate wrapper (optional)
  --manual-gate-location <region>
                             Location input for manual-gate wrapper (optional)
  --manual-gate-gcp-key-file <path>
                             Service account key file for manual-gate wrapper (optional)
  --manual-gate-slack-webhook-url <url>
                             Slack webhook input for manual-gate wrapper (optional)
  -h, --help                 Show help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      REPO="${2:-}"
      shift 2
      ;;
    --target-project)
      TARGET_PROJECT="${2:-}"
      shift 2
      ;;
    --projects)
      PROJECTS="${2:-}"
      shift 2
      ;;
    --locations)
      LOCATIONS="${2:-}"
      shift 2
      ;;
    --date-tag)
      DATE_TAG="${2:-}"
      shift 2
      ;;
    --review-dir)
      REVIEW_DIR="${2:-}"
      shift 2
      ;;
    --attempt-manual-gate-if-ready)
      ATTEMPT_MANUAL_GATE_IF_READY="${2:-}"
      shift 2
      ;;
    --manual-gate-dry-run)
      MANUAL_GATE_DRY_RUN="${2:-}"
      shift 2
      ;;
    --manual-gate-wait)
      MANUAL_GATE_WAIT="${2:-}"
      shift 2
      ;;
    --manual-gate-prefix)
      MANUAL_GATE_PREFIX="${2:-}"
      shift 2
      ;;
    --manual-gate-dataset)
      MANUAL_GATE_DATASET="${2:-}"
      shift 2
      ;;
    --manual-gate-location)
      MANUAL_GATE_LOCATION="${2:-}"
      shift 2
      ;;
    --manual-gate-gcp-key-file)
      MANUAL_GATE_GCP_KEY_FILE="${2:-}"
      shift 2
      ;;
    --manual-gate-slack-webhook-url)
      MANUAL_GATE_SLACK_WEBHOOK_URL="${2:-}"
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

for flag in "${ATTEMPT_MANUAL_GATE_IF_READY}" "${MANUAL_GATE_DRY_RUN}" "${MANUAL_GATE_WAIT}"; do
  if [[ "${flag}" != "true" && "${flag}" != "false" ]]; then
    echo "Boolean options must be true or false." >&2
    exit 1
  fi
done

for cmd in jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

for script in "${AUTH_CHECK_SCRIPT}" "${PREFLIGHT_SCRIPT}" "${ACTION_ITEMS_SCRIPT}"; do
  if [[ ! -x "${script}" ]]; then
    echo "Required script missing or not executable: ${script}" >&2
    exit 1
  fi
done

if [[ "${ATTEMPT_MANUAL_GATE_IF_READY}" == "true" && ! -x "${MANUAL_GATE_WRAPPER_SCRIPT}" ]]; then
  echo "Required script missing or not executable: ${MANUAL_GATE_WRAPPER_SCRIPT}" >&2
  exit 1
fi

mkdir -p "${REVIEW_DIR}"

auth_prefix="${REVIEW_DIR}/${DATE_TAG}_backup-provider-health_auth-prereq-check"
preflight_prefix="${REVIEW_DIR}/${DATE_TAG}_backup-provider-health_preflight"
action_items_md="${REVIEW_DIR}/${DATE_TAG}_backup-provider-health_unblock_action-items.md"
iteration_json="${REVIEW_DIR}/${DATE_TAG}_backup-provider-health_unblock-iteration_summary.json"
iteration_md="${REVIEW_DIR}/${DATE_TAG}_backup-provider-health_unblock-iteration_summary.md"
recommended_rerun_command="bash tool/ops/run_backup_health_unblock_iteration.sh --repo ${REPO} --target-project ${TARGET_PROJECT} --projects ${PROJECTS} --locations ${LOCATIONS} --date-tag ${DATE_TAG} --attempt-manual-gate-if-ready true"

echo "[1/4] Running auth prerequisite check"
set +e
"${AUTH_CHECK_SCRIPT}" \
  --target-project "${TARGET_PROJECT}" \
  --json "${auth_prefix}.json" \
  --markdown "${auth_prefix}.md"
auth_exit=$?
set -e

echo "[2/4] Running full preflight"
set +e
"${PREFLIGHT_SCRIPT}" \
  --projects "${PROJECTS}" \
  --locations "${LOCATIONS}" \
  --target-project "${TARGET_PROJECT}" \
  --prefix "${preflight_prefix}"
preflight_exit=$?
set -e

preflight_summary_json="${preflight_prefix}_summary.json"
if [[ ! -f "${preflight_summary_json}" ]]; then
  echo "Missing preflight summary json: ${preflight_summary_json}" >&2
  exit 1
fi

echo "[3/4] Generating operator action items"
"${ACTION_ITEMS_SCRIPT}" \
  --summary-json "${preflight_summary_json}" \
  --markdown "${action_items_md}" \
  --repo "${REPO}" \
  --target-project "${TARGET_PROJECT}" \
  --projects "${PROJECTS}" \
  --locations "${LOCATIONS}" \
  --preflight-prefix "${preflight_prefix}"

auth_overall_status="unknown"
auth_blockers_csv=""
if [[ -f "${auth_prefix}.json" ]]; then
  auth_overall_status="$(jq -r '.overall_status // "unknown"' "${auth_prefix}.json")"
  auth_blockers_csv="$(jq -r '(.blockers // [] | join(","))' "${auth_prefix}.json")"
fi

preflight_overall_status="$(jq -r '.overall_status // "unknown"' "${preflight_summary_json}")"
preflight_blockers_csv="$(jq -r '(.blockers // [] | join(","))' "${preflight_summary_json}")"
preflight_actions_csv="$(jq -r '(.next_actions // [] | join(","))' "${preflight_summary_json}")"

iteration_status="blocked"
if [[ "${preflight_overall_status}" == "ready_for_manual_gate" ]]; then
  iteration_status="ready_for_manual_gate"
fi

manual_gate_attempted="false"
manual_gate_exit=0
manual_gate_status="skipped"
manual_gate_reason="attempt disabled"
manual_gate_prefix_effective="${MANUAL_GATE_PREFIX}"

if [[ "${preflight_overall_status}" == "ready_for_manual_gate" ]]; then
  if [[ "${ATTEMPT_MANUAL_GATE_IF_READY}" == "true" ]]; then
    manual_gate_attempted="true"
    manual_gate_status="running"
    manual_gate_reason=""
    if [[ -z "${manual_gate_prefix_effective}" ]]; then
      manual_gate_prefix_effective="${REVIEW_DIR}/${DATE_TAG}_backup-provider-health_manual-gate"
    fi

    echo "[4/5] Running manual gate wrapper (ready_for_manual_gate)"
    manual_gate_args=(
      --repo "${REPO}"
      --project "${TARGET_PROJECT}"
      --dry-run "${MANUAL_GATE_DRY_RUN}"
      --wait "${MANUAL_GATE_WAIT}"
      --prefix "${manual_gate_prefix_effective}"
    )
    if [[ -n "${MANUAL_GATE_DATASET}" ]]; then
      manual_gate_args+=(--dataset "${MANUAL_GATE_DATASET}")
    fi
    if [[ -n "${MANUAL_GATE_LOCATION}" ]]; then
      manual_gate_args+=(--location "${MANUAL_GATE_LOCATION}")
    fi
    if [[ -n "${MANUAL_GATE_GCP_KEY_FILE}" ]]; then
      manual_gate_args+=(--gcp-key-file "${MANUAL_GATE_GCP_KEY_FILE}")
    fi
    if [[ -n "${MANUAL_GATE_SLACK_WEBHOOK_URL}" ]]; then
      manual_gate_args+=(--slack-webhook-url "${MANUAL_GATE_SLACK_WEBHOOK_URL}")
    fi

    set +e
    "${MANUAL_GATE_WRAPPER_SCRIPT}" "${manual_gate_args[@]}"
    manual_gate_exit=$?
    set -e

    if [[ "${manual_gate_exit}" -eq 0 ]]; then
      manual_gate_status="success"
      iteration_status="manual_gate_completed"
    else
      manual_gate_status="failed"
      manual_gate_reason="manual gate wrapper exited with code ${manual_gate_exit}"
      iteration_status="manual_gate_failed"
    fi
  else
    manual_gate_reason="ready_for_manual_gate but attempt disabled"
    echo "[4/5] Skipping manual gate wrapper (attempt disabled)"
  fi
else
  manual_gate_reason="preflight not ready_for_manual_gate"
  echo "[4/5] Skipping manual gate wrapper (preflight blocked)"
fi

iteration_report="$(jq -n \
  --arg generated_at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --arg date_tag "${DATE_TAG}" \
  --arg repo "${REPO}" \
  --arg target_project "${TARGET_PROJECT}" \
  --arg projects "${PROJECTS}" \
  --arg locations "${LOCATIONS}" \
  --arg iteration_status "${iteration_status}" \
  --arg auth_status "${auth_overall_status}" \
  --arg auth_blockers_csv "${auth_blockers_csv}" \
  --arg preflight_status "${preflight_overall_status}" \
  --arg preflight_blockers_csv "${preflight_blockers_csv}" \
  --arg preflight_actions_csv "${preflight_actions_csv}" \
  --arg manual_gate_status "${manual_gate_status}" \
  --arg manual_gate_reason "${manual_gate_reason}" \
  --arg manual_gate_prefix "${manual_gate_prefix_effective}" \
  --arg manual_gate_attempted "${manual_gate_attempted}" \
  --argjson auth_exit "${auth_exit}" \
  --argjson preflight_exit "${preflight_exit}" \
  --argjson manual_gate_exit "${manual_gate_exit}" \
  --arg auth_json "${auth_prefix}.json" \
  --arg auth_md "${auth_prefix}.md" \
  --arg preflight_summary_json "${preflight_summary_json}" \
  --arg preflight_summary_md "${preflight_prefix}_summary.md" \
  --arg action_items_md "${action_items_md}" \
  --arg recommended_rerun_command "${recommended_rerun_command}" \
  '{
    generated_at: $generated_at,
    date_tag: $date_tag,
    repo: $repo,
    target_project: $target_project,
    projects: $projects,
    locations: $locations,
    overall_status: $iteration_status,
    recommended_rerun_command: $recommended_rerun_command,
    step_status: {
      auth_prereq_check: {
        exit_code: $auth_exit,
        overall_status: $auth_status,
        blockers: (
          if ($auth_blockers_csv | length) == 0 then [] else ($auth_blockers_csv | split(",") | map(select(length > 0))) end
        )
      },
      preflight: {
        exit_code: $preflight_exit,
        overall_status: $preflight_status,
        blockers: (
          if ($preflight_blockers_csv | length) == 0 then [] else ($preflight_blockers_csv | split(",") | map(select(length > 0))) end
        ),
        next_actions: (
          if ($preflight_actions_csv | length) == 0 then [] else ($preflight_actions_csv | split(",") | map(select(length > 0))) end
        )
      },
      manual_gate: {
        attempted: ($manual_gate_attempted == "true"),
        exit_code: $manual_gate_exit,
        status: $manual_gate_status,
        reason: $manual_gate_reason
      }
    },
    artifacts: {
      auth_prereq_json: $auth_json,
      auth_prereq_markdown: $auth_md,
      preflight_summary_json: $preflight_summary_json,
      preflight_summary_markdown: $preflight_summary_md,
      action_items_markdown: $action_items_md,
      manual_gate_prefix: $manual_gate_prefix,
      manual_gate_repo_state_before_json:
        (if ($manual_gate_prefix | length) == 0 then "" else "\($manual_gate_prefix)_repo-state.before.json" end),
      manual_gate_repo_state_before_markdown:
        (if ($manual_gate_prefix | length) == 0 then "" else "\($manual_gate_prefix)_repo-state.before.md" end),
      manual_gate_repo_state_after_json:
        (if ($manual_gate_prefix | length) == 0 then "" else "\($manual_gate_prefix)_repo-state.after.json" end),
      manual_gate_repo_state_after_markdown:
        (if ($manual_gate_prefix | length) == 0 then "" else "\($manual_gate_prefix)_repo-state.after.md" end),
      manual_gate_log:
        (if ($manual_gate_prefix | length) == 0 then "" else "\($manual_gate_prefix)_manual-gate.log" end)
    }
  }')"

jq '.' <<< "${iteration_report}" > "${iteration_json}"

{
  echo "# Backup Health Unblock Iteration Summary"
  echo
  echo "- Generated At (UTC): \`$(jq -r '.generated_at' <<< "${iteration_report}")\`"
  echo "- Date Tag: \`${DATE_TAG}\`"
  echo "- Overall Status: \`$(jq -r '.overall_status' <<< "${iteration_report}")\`"
  echo "- Repo: \`${REPO}\`"
  echo "- Target Project: \`${TARGET_PROJECT}\`"
  echo
  echo "## Step Results"
  echo
  echo "- auth_prereq_check:"
  echo "  - exit_code: \`${auth_exit}\`"
  echo "  - overall_status: \`${auth_overall_status}\`"
  echo "- preflight:"
  echo "  - exit_code: \`${preflight_exit}\`"
  echo "  - overall_status: \`${preflight_overall_status}\`"
  echo "  - blockers: \`${preflight_blockers_csv}\`"
  echo "  - next_actions: \`${preflight_actions_csv}\`"
  echo "- manual_gate:"
  echo "  - attempted: \`${manual_gate_attempted}\`"
  echo "  - exit_code: \`${manual_gate_exit}\`"
  echo "  - status: \`${manual_gate_status}\`"
  echo "  - reason: ${manual_gate_reason}"
  echo
  echo "## Artifacts"
  echo
  echo "- auth prereq: \`${auth_prefix}.md\` / \`${auth_prefix}.json\`"
  echo "- preflight summary: \`${preflight_prefix}_summary.md\` / \`${preflight_prefix}_summary.json\`"
  echo "- action items: \`${action_items_md}\`"
  if [[ -n "${manual_gate_prefix_effective}" ]]; then
    echo "- manual gate prefix: \`${manual_gate_prefix_effective}\`"
  fi
  echo "- iteration summary json: \`${iteration_json}\`"
  echo
  echo "## Recommended Next Command"
  echo
  printf '%s\n' '```bash'
  printf '%s\n' 'bash tool/ops/run_backup_health_unblock_iteration.sh \'
  printf '%s\n' "  --repo ${REPO} \\"
  printf '%s\n' "  --target-project ${TARGET_PROJECT} \\"
  printf '%s\n' "  --projects ${PROJECTS} \\"
  printf '%s\n' "  --locations ${LOCATIONS} \\"
  printf '%s\n' "  --date-tag ${DATE_TAG} \\"
  printf '%s\n' '  --attempt-manual-gate-if-ready true'
  printf '%s\n' '```'
} > "${iteration_md}"

echo "[5/5] Wrote iteration summary artifacts"
echo "  - ${iteration_md}"
echo "  - ${iteration_json}"

if [[ "${preflight_overall_status}" != "ready_for_manual_gate" ]]; then
  exit 1
fi

if [[ "${ATTEMPT_MANUAL_GATE_IF_READY}" == "true" ]]; then
  exit "${manual_gate_exit}"
fi
