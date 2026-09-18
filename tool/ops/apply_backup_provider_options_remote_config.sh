#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

PROJECT_ID=""
DOCUMENT_PATH="remote_config/app"
MODE="payload"
PAYLOAD_FILE="${ROOT_DIR}/docs/review/2026-03-07_backup-provider-options_staging-template.json"
TOKEN=""
PRINT_ONLY="false"
RESPONSE_JSON=""

usage() {
  cat <<USAGE
Usage: $0 --project <id> [options]

Options:
  --project <id>         GCP project id (required)
  --mode <payload|rollback>
                         payload: set backup_provider_options using payload JSON
                         rollback: set backup_provider_options to null
  --payload-file <path>  JSON payload file for payload mode
                         (default: docs/review/2026-03-07_backup-provider-options_staging-template.json)
  --document <path>      Firestore document path (default: remote_config/app)
  --token <token>        OAuth bearer token (default: gcloud auth print-access-token)
  --print-only           Print request details, do not call Firestore API
  --response-json <path> Write Firestore API response JSON
  -h, --help             Show help
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project)
      PROJECT_ID="${2:-}"
      shift 2
      ;;
    --mode)
      MODE="${2:-}"
      shift 2
      ;;
    --payload-file)
      PAYLOAD_FILE="${2:-}"
      shift 2
      ;;
    --document)
      DOCUMENT_PATH="${2:-}"
      shift 2
      ;;
    --token)
      TOKEN="${2:-}"
      shift 2
      ;;
    --print-only)
      PRINT_ONLY="true"
      shift
      ;;
    --response-json)
      RESPONSE_JSON="${2:-}"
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
  echo "Missing required argument: --project" >&2
  exit 1
fi

if [[ "${MODE}" != "payload" && "${MODE}" != "rollback" ]]; then
  echo "Invalid --mode: ${MODE} (expected payload or rollback)" >&2
  exit 1
fi

for cmd in jq curl; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

if [[ "${MODE}" == "payload" ]]; then
  if [[ ! -f "${PAYLOAD_FILE}" ]]; then
    echo "Payload file not found: ${PAYLOAD_FILE}" >&2
    exit 1
  fi

  VALIDATE_SCRIPT="${ROOT_DIR}/tool/ops/validate_backup_provider_options_contract.sh"
  if [[ -x "${VALIDATE_SCRIPT}" ]]; then
    "${VALIDATE_SCRIPT}" --payload-file "${PAYLOAD_FILE}" --mode payload >/dev/null
  fi

  PAYLOAD_COMPACT="$(jq -c '.' "${PAYLOAD_FILE}")"
  REQUEST_BODY="$(jq -nc --arg payload "${PAYLOAD_COMPACT}" '{fields: {backup_provider_options: {stringValue: $payload}}}')"
else
  REQUEST_BODY='{"fields":{"backup_provider_options":{"nullValue":null}}}'
fi

URL="https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents/${DOCUMENT_PATH}"

if [[ "${PRINT_ONLY}" == "true" ]]; then
  echo "method=PATCH"
  echo "url=${URL}"
  echo "mode=${MODE}"
  echo "request_body=${REQUEST_BODY}"
  exit 0
fi

if [[ -z "${TOKEN}" ]]; then
  if ! command -v gcloud >/dev/null 2>&1; then
    echo "gcloud not found; pass --token explicitly." >&2
    exit 1
  fi
  TOKEN="$(gcloud auth print-access-token)"
fi

TMP_RESPONSE="$(mktemp)"
HTTP_CODE="$(curl -sS -X PATCH \
  -H "Authorization: Bearer ${TOKEN}" \
  -H 'Content-Type: application/json' \
  --data "${REQUEST_BODY}" \
  -o "${TMP_RESPONSE}" \
  -w '%{http_code}' \
  "${URL}")"

if ! jq '.' "${TMP_RESPONSE}" >/dev/null 2>&1; then
  echo "Firestore API returned non-JSON response (http=${HTTP_CODE})." >&2
  sed -n '1,120p' "${TMP_RESPONSE}" >&2
  rm -f "${TMP_RESPONSE}"
  exit 1
fi

if [[ -n "${RESPONSE_JSON}" ]]; then
  mkdir -p "$(dirname "${RESPONSE_JSON}")"
  cp "${TMP_RESPONSE}" "${RESPONSE_JSON}"
  echo "Wrote response JSON: ${RESPONSE_JSON}"
fi

if [[ "${HTTP_CODE}" != "200" ]]; then
  echo "remote_config apply failed (http=${HTTP_CODE})" >&2
  jq -r '.error.message // "unknown error"' "${TMP_RESPONSE}" >&2
  rm -f "${TMP_RESPONSE}"
  exit 1
fi

doc_name="$(jq -r '.name // "(unknown)"' "${TMP_RESPONSE}")"
echo "remote_config apply success project=${PROJECT_ID} mode=${MODE} document=${doc_name}"

rm -f "${TMP_RESPONSE}"
exit 0
