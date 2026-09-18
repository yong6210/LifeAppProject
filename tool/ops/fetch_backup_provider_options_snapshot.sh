#!/usr/bin/env bash
set -euo pipefail

PROJECT_ID=""
DOCUMENT_PATH="remote_config/app"
OUTPUT_JSON=""
VALIDATOR_INPUT_JSON=""
RAW_JSON_OUT=""
TOKEN=""

usage() {
  cat <<USAGE
Usage: $0 --project <id> [options]

Options:
  --project <id>         GCP project id (required)
  --document <path>      Firestore document path (default: remote_config/app)
  --output <path>        Write normalized snapshot report JSON
  --validator-input <path>
                         Write validator input JSON ({ backup_provider_options: ... } or {})
  --raw-json <path>      Write raw Firestore API response JSON
  --token <token>        Use explicit OAuth bearer token (default: gcloud auth print-access-token)
  -h, --help             Show help

Exit codes:
  0 success (document found or missing-but-readable)
  1 request/permission/auth failure
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project)
      PROJECT_ID="${2:-}"
      shift 2
      ;;
    --document)
      DOCUMENT_PATH="${2:-}"
      shift 2
      ;;
    --output)
      OUTPUT_JSON="${2:-}"
      shift 2
      ;;
    --validator-input)
      VALIDATOR_INPUT_JSON="${2:-}"
      shift 2
      ;;
    --raw-json)
      RAW_JSON_OUT="${2:-}"
      shift 2
      ;;
    --token)
      TOKEN="${2:-}"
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

for cmd in curl jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

if [[ -z "${TOKEN}" ]]; then
  if ! command -v gcloud >/dev/null 2>&1; then
    echo "gcloud not found; pass --token explicitly." >&2
    exit 1
  fi
  TOKEN="$(gcloud auth print-access-token)"
fi

URL="https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents/${DOCUMENT_PATH}"
TMP_BODY="$(mktemp)"
HTTP_CODE="$(curl -sS -H "Authorization: Bearer ${TOKEN}" -o "${TMP_BODY}" -w '%{http_code}' "${URL}")"

if [[ -n "${RAW_JSON_OUT}" ]]; then
  mkdir -p "$(dirname "${RAW_JSON_OUT}")"
  cp "${TMP_BODY}" "${RAW_JSON_OUT}"
fi

if ! jq '.' "${TMP_BODY}" >/dev/null 2>&1; then
  echo "Firestore API returned non-JSON response (http=${HTTP_CODE})." >&2
  sed -n '1,120p' "${TMP_BODY}" >&2
  rm -f "${TMP_BODY}"
  exit 1
fi

NOW_UTC="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

REPORT="$(jq -nc \
  --arg project_id "${PROJECT_ID}" \
  --arg document_path "${DOCUMENT_PATH}" \
  --arg fetched_at "${NOW_UTC}" \
  --arg http_code "${HTTP_CODE}" \
  --arg url "${URL}" \
  --argjson body "$(cat "${TMP_BODY}")" '
  def fv:
    if has("nullValue") then null
    elif has("booleanValue") then .booleanValue
    elif has("integerValue") then (.integerValue | tonumber?)
    elif has("doubleValue") then .doubleValue
    elif has("timestampValue") then .timestampValue
    elif has("stringValue") then .stringValue
    elif has("mapValue") then ((.mapValue.fields // {}) | with_entries(.value |= fv))
    elif has("arrayValue") then ((.arrayValue.values // []) | map(fv))
    else .
    end;

  def parse_json_string($v):
    if ($v | type) == "string" then (try ($v | fromjson) catch $v) else $v end;

  ($http_code | tonumber) as $code
  | {
      project_id: $project_id,
      document_path: $document_path,
      fetched_at: $fetched_at,
      http_code: $code,
      url: $url,
      read_status:
        (if $code == 200 then "found"
         elif $code == 404 then "not_found"
         elif $code == 403 then "forbidden"
         elif $code == 401 then "unauthorized"
         else "error"
         end),
      raw_error: ($body.error // null)
    }
  | if $code != 200 then
      . + {
        has_backup_provider_options: false,
        backup_provider_options_value: null,
        backup_provider_options_type: "none",
        validator_mode_recommended:
          (if $code == 404 then "rollback" else "blocked" end),
        validator_input: {}
      }
    else
      ($body.fields // {}) as $fields
      | ($fields | with_entries(.value |= fv)) as $decoded
      | ($decoded.backup_provider_options // null) as $backup_raw
      | (parse_json_string($backup_raw)) as $backup_parsed
      | ($fields | has("backup_provider_options")) as $has_field
      | . + {
          has_backup_provider_options: $has_field,
          backup_provider_options_value: $backup_parsed,
          backup_provider_options_type:
            (if $has_field then ($backup_parsed | type) else "none" end),
          validator_mode_recommended:
            (if (($has_field | not) or ($backup_parsed == null)) then "rollback" else "payload" end),
          validator_input:
            (if $has_field then {backup_provider_options: $backup_raw} else {} end)
        }
    end
')"

if [[ -n "${OUTPUT_JSON}" ]]; then
  mkdir -p "$(dirname "${OUTPUT_JSON}")"
  jq '.' <<<"${REPORT}" > "${OUTPUT_JSON}"
  echo "Wrote snapshot report: ${OUTPUT_JSON}"
fi

if [[ -n "${VALIDATOR_INPUT_JSON}" ]]; then
  mkdir -p "$(dirname "${VALIDATOR_INPUT_JSON}")"
  jq '.validator_input' <<<"${REPORT}" > "${VALIDATOR_INPUT_JSON}"
  echo "Wrote validator input: ${VALIDATOR_INPUT_JSON}"
fi

READ_STATUS="$(jq -r '.read_status' <<<"${REPORT}")"
MODE="$(jq -r '.validator_mode_recommended' <<<"${REPORT}")"
HAS_FIELD="$(jq -r '.has_backup_provider_options' <<<"${REPORT}")"
TYPE="$(jq -r '.backup_provider_options_type' <<<"${REPORT}")"

echo "backup_provider_options snapshot project=${PROJECT_ID} status=${READ_STATUS} mode=${MODE} has_field=${HAS_FIELD} type=${TYPE}"

if [[ "${READ_STATUS}" == "forbidden" || "${READ_STATUS}" == "unauthorized" || "${READ_STATUS}" == "error" ]]; then
  jq -r '.raw_error.message // "Firestore read failed"' <<<"${REPORT}" >&2
  rm -f "${TMP_BODY}"
  exit 1
fi

rm -f "${TMP_BODY}"
exit 0
