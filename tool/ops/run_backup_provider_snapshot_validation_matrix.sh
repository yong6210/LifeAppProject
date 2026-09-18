#!/usr/bin/env bash
set -euo pipefail

PROJECTS="life-app-dev,life-app-ed218,life-app-prod-8b6e4"
OUTPUT_DIR="docs/review"
PREFIX="$(date +%F)_backup-provider-options"
DOCUMENT_PATH="remote_config/app"

usage() {
  cat <<USAGE
Usage: $0 [options]

Options:
  --projects <csv>       Comma-separated project ids
                         (default: ${PROJECTS})
  --output-dir <path>    Output directory (default: ${OUTPUT_DIR})
  --prefix <name>        File prefix (default: ${PREFIX})
  --document <path>      Firestore document path (default: ${DOCUMENT_PATH})
  -h, --help             Show help
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --projects)
      PROJECTS="${2:-}"
      shift 2
      ;;
    --output-dir)
      OUTPUT_DIR="${2:-}"
      shift 2
      ;;
    --prefix)
      PREFIX="${2:-}"
      shift 2
      ;;
    --document)
      DOCUMENT_PATH="${2:-}"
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

if [[ -z "${PROJECTS}" ]]; then
  echo "Empty --projects value" >&2
  exit 1
fi

for cmd in jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FETCH_SCRIPT="${ROOT_DIR}/tool/ops/fetch_backup_provider_options_snapshot.sh"
VALIDATE_SCRIPT="${ROOT_DIR}/tool/ops/validate_backup_provider_options_contract.sh"

for path in "${FETCH_SCRIPT}" "${VALIDATE_SCRIPT}"; do
  if [[ ! -x "${path}" ]]; then
    echo "Required executable not found: ${path}" >&2
    exit 1
  fi
done

mkdir -p "${OUTPUT_DIR}"
IFS=',' read -r -a PROJECT_LIST <<< "${PROJECTS}"

TMP_RESULTS="$(mktemp)"

for project in "${PROJECT_LIST[@]}"; do
  project="$(echo "${project}" | awk '{gsub(/^ +| +$/, ""); print}')"
  if [[ -z "${project}" ]]; then
    continue
  fi

  snapshot_json="${OUTPUT_DIR}/${PREFIX}_snapshot.${project}.json"
  validator_input_json="${OUTPUT_DIR}/${PREFIX}_validator-input.${project}.json"
  contract_json="${OUTPUT_DIR}/${PREFIX}_contract-validation.${project}.json"
  contract_md="${OUTPUT_DIR}/${PREFIX}_contract-validation.${project}.md"

  fetch_exit=0
  validate_exit=0
  validate_mode="blocked"

  set +e
  "${FETCH_SCRIPT}" \
    --project "${project}" \
    --document "${DOCUMENT_PATH}" \
    --output "${snapshot_json}" \
    --validator-input "${validator_input_json}"
  fetch_exit=$?
  set -e

  if [[ "${fetch_exit}" -eq 0 ]]; then
    validate_mode="$(jq -r '.validator_mode_recommended' "${snapshot_json}")"
    if [[ "${validate_mode}" == "payload" || "${validate_mode}" == "rollback" ]]; then
      set +e
      "${VALIDATE_SCRIPT}" \
        --payload-file "${validator_input_json}" \
        --mode "${validate_mode}" \
        --json "${contract_json}" \
        --markdown "${contract_md}"
      validate_exit=$?
      set -e
    fi
  fi

  jq -nc \
    --arg project "${project}" \
    --arg snapshot_json "${snapshot_json}" \
    --arg validator_input_json "${validator_input_json}" \
    --arg contract_json "${contract_json}" \
    --arg contract_md "${contract_md}" \
    --argjson fetch_exit "${fetch_exit}" \
    --arg validate_mode "${validate_mode}" \
    --argjson validate_exit "${validate_exit}" \
    '{
      project: $project,
      fetch_exit: $fetch_exit,
      validate_mode: $validate_mode,
      validate_exit: $validate_exit,
      artifacts: {
        snapshot_json: $snapshot_json,
        validator_input_json: $validator_input_json,
        contract_json: $contract_json,
        contract_markdown: $contract_md
      }
    }' >> "${TMP_RESULTS}"

done

SUMMARY_JSON="${OUTPUT_DIR}/${PREFIX}_snapshot-validation-summary.json"
SUMMARY_MD="${OUTPUT_DIR}/${PREFIX}_snapshot-validation-summary.md"

jq -s '.' "${TMP_RESULTS}" > "${SUMMARY_JSON}"

{
  echo "# Backup Provider Snapshot Validation Summary"
  echo
  echo "- Generated At (UTC): $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "- Projects: ${PROJECTS}"
  echo
  echo "| Project | Fetch Exit | Mode | Validate Exit |"
  echo "|---|---|---|---|"
  jq -r '.[] | "| `\(.project)` | \(.fetch_exit) | `\(.validate_mode)` | \(.validate_exit) |"' "${SUMMARY_JSON}"
} > "${SUMMARY_MD}"

rm -f "${TMP_RESULTS}"

echo "Wrote summary JSON: ${SUMMARY_JSON}"
echo "Wrote summary Markdown: ${SUMMARY_MD}"
