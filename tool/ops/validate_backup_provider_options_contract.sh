#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

PAYLOAD_FILE=""
MODE="payload"
EN_ARB="${ROOT_DIR}/lib/l10n/intl_en.arb"
KO_ARB="${ROOT_DIR}/lib/l10n/intl_ko.arb"
JSON_OUT=""
MARKDOWN_OUT=""

usage() {
  cat <<USAGE
Usage: $0 --payload-file <path> [options]

Options:
  --payload-file <path>   JSON file to validate
                         Supported shapes:
                         1) backup_provider_options payload array
                         2) null (rollback)
                         3) object containing backup_provider_options field
  --mode <payload|rollback>
                         payload: require valid options array
                         rollback: require null or missing backup_provider_options
  --en-arb <path>         intl_en.arb path
  --ko-arb <path>         intl_ko.arb path
  --json <path>           write structured validation report JSON
  --markdown <path>       write markdown summary
  -h, --help              show help
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --payload-file)
      PAYLOAD_FILE="${2:-}"
      shift 2
      ;;
    --mode)
      MODE="${2:-}"
      shift 2
      ;;
    --en-arb)
      EN_ARB="${2:-}"
      shift 2
      ;;
    --ko-arb)
      KO_ARB="${2:-}"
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

if [[ -z "${PAYLOAD_FILE}" ]]; then
  echo "Missing required argument: --payload-file" >&2
  exit 1
fi

if [[ "${MODE}" != "payload" && "${MODE}" != "rollback" ]]; then
  echo "Invalid --mode: ${MODE} (expected payload or rollback)" >&2
  exit 1
fi

for cmd in jq awk; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

for path in "${PAYLOAD_FILE}" "${EN_ARB}" "${KO_ARB}"; do
  if [[ ! -f "${path}" ]]; then
    echo "File not found: ${path}" >&2
    exit 1
  fi
done

if ! jq '.' "${PAYLOAD_FILE}" >/dev/null 2>&1; then
  echo "Invalid JSON in payload file: ${PAYLOAD_FILE}" >&2
  exit 1
fi

PAYLOAD_JSON="$(jq -c --arg mode "${MODE}" '
  if type=="array" or .==null then
    .
  elif type=="string" then
    (try fromjson catch {"__error":"invalid_json_string"})
  elif type=="object" then
    if has("backup_provider_options") then
      .backup_provider_options
      | if .==null or type=="array" then
          .
        elif type=="string" then
          (try fromjson catch {"__error":"invalid_backup_provider_options_string"})
        else
          {"__error":"invalid_backup_provider_options_type","actual_type":(type)}
        end
    elif $mode=="rollback" then
      null
    else
      {"__error":"missing_backup_provider_options_field"}
    end
  else
    {"__error":"unsupported_input_shape","actual_type":(type)}
  end
' "${PAYLOAD_FILE}")"

if jq -e 'type=="object" and has("__error")' >/dev/null <<<"${PAYLOAD_JSON}"; then
  error_reason="$(jq -r '.__error' <<<"${PAYLOAD_JSON}")"
  echo "Payload normalization failed: ${error_reason}" >&2
  exit 1
fi

INPUT_SHAPE="$(jq -r 'if .==null then "null" else type end' <<<"${PAYLOAD_JSON}")"
TIMESTAMP_UTC="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

STATUS="pass"
FAIL_REASONS='[]'
RAW_COUNT=0
VALID_COUNT=0
INVALID_COUNT=0
DUPLICATE_COUNT=0
APPLIED_COUNT=0
NON_CANONICAL_COUNT=0
DUPLICATE_VALUES='[]'
NON_CANONICAL_ROWS='[]'
MISSING_EN_KEYS='[]'
MISSING_KO_KEYS='[]'
REQUIRED_KEYS='[]'
ROW_REPORT='[]'

if [[ "${MODE}" == "rollback" ]]; then
  if [[ "${INPUT_SHAPE}" != "null" ]]; then
    STATUS="fail"
    FAIL_REASONS='["rollback_requires_null_or_missing_field"]'
  fi
else
  if [[ "${INPUT_SHAPE}" != "array" ]]; then
    STATUS="fail"
    FAIL_REASONS='["payload_must_be_array"]'
  else
    RAW_COUNT="$(jq 'length' <<<"${PAYLOAD_JSON}")"
    if [[ "${RAW_COUNT}" -eq 0 ]]; then
      STATUS="fail"
      FAIL_REASONS='["payload_array_empty"]'
    else
      ROW_REPORT="$(jq -c '
        def trim: gsub("^\\s+|\\s+$"; "");
        def normalize_value($raw):
          ($raw | trim) as $v
          | if $v=="자동" or $v=="Auto" then "auto"
            elif $v=="기타" or $v=="Dropbox" or $v=="OneDrive" then "other"
            elif $v=="Device-only export" then "Device-only"
            else $v
            end;
        [
          to_entries[]
          | .key as $idx
          | .value as $row
          | if ($row | type) != "object" then
              {
                index: ($idx|tonumber),
                valid: false,
                reason: "row_not_object",
                raw_value: null,
                normalized_value: null,
                label_key: null,
                description_key: null
              }
            else
              ($row.value // null) as $value
              | ($row.label_key // $row.labelKey // null) as $label
              | ($row.description_key // $row.descriptionKey // null) as $description
              | ($value | type == "string") as $value_string
              | ($label | type == "string") as $label_string
              | ($value_string and (($value | trim) | length > 0)) as $value_ok
              | ($label_string and (($label | trim) | length > 0)) as $label_ok
              | ($description == null or ($description | type) == "string") as $description_type_ok
              | {
                  index: ($idx|tonumber),
                  valid: ($value_ok and $label_ok and $description_type_ok),
                  reason:
                    (if ($value_ok and $label_ok and $description_type_ok) then
                      null
                    else
                      [
                        (if ($value_ok | not) then "invalid_value" else empty end),
                        (if ($label_ok | not) then "invalid_label_key" else empty end),
                        (if ($description_type_ok | not) then "invalid_description_key_type" else empty end)
                      ] | join(",")
                    end),
                  raw_value: (if $value_string then ($value | trim) else null end),
                  normalized_value: (if $value_ok then normalize_value($value) else null end),
                  label_key: (if $label_ok then ($label | trim) else null end),
                  description_key:
                    (if $description == null then
                      null
                    elif ($description | type) == "string" and (($description | trim) | length > 0) then
                      ($description | trim)
                    else
                      null
                    end)
                }
            end
        ]
      ' <<<"${PAYLOAD_JSON}")"

      VALID_COUNT="$(jq '[.[] | select(.valid)] | length' <<<"${ROW_REPORT}")"
      INVALID_COUNT="$(jq '[.[] | select(.valid|not)] | length' <<<"${ROW_REPORT}")"
      DUPLICATE_COUNT="$(jq '
        [.[] | select(.valid) | .normalized_value]
        | group_by(.)
        | map(select(length > 1) | (length - 1))
        | add // 0
      ' <<<"${ROW_REPORT}")"
      DUPLICATE_VALUES="$(jq -c '
        [.[] | select(.valid) | .normalized_value]
        | group_by(.)
        | map(select(length > 1) | .[0])
      ' <<<"${ROW_REPORT}")"
      NON_CANONICAL_ROWS="$(jq -c '[
        .[]
        | select(.valid)
        | select(.raw_value != .normalized_value)
        | {index, raw_value, normalized_value}
      ]' <<<"${ROW_REPORT}")"
      NON_CANONICAL_COUNT="$(jq 'length' <<<"${NON_CANONICAL_ROWS}")"
      APPLIED_COUNT=$((VALID_COUNT - DUPLICATE_COUNT))

      REQUIRED_KEYS="$(jq -c '
        [.[] | select(.valid) | .label_key, .description_key | select(. != null)] | unique
      ' <<<"${ROW_REPORT}")"
      EN_KEYS="$(jq -c 'keys' "${EN_ARB}")"
      KO_KEYS="$(jq -c 'keys' "${KO_ARB}")"
      MISSING_EN_KEYS="$(jq -nc --argjson required "${REQUIRED_KEYS}" --argjson existing "${EN_KEYS}" '
        $required | map(select(($existing | index(.)) | not))
      ')"
      MISSING_KO_KEYS="$(jq -nc --argjson required "${REQUIRED_KEYS}" --argjson existing "${KO_KEYS}" '
        $required | map(select(($existing | index(.)) | not))
      ')"

      FAIL_REASONS="$(jq -nc \
        --argjson invalid_count "${INVALID_COUNT}" \
        --argjson duplicate_count "${DUPLICATE_COUNT}" \
        --argjson valid_count "${VALID_COUNT}" \
        --argjson applied_count "${APPLIED_COUNT}" \
        --argjson non_canonical_count "${NON_CANONICAL_COUNT}" \
        --argjson missing_en "${MISSING_EN_KEYS}" \
        --argjson missing_ko "${MISSING_KO_KEYS}" '
          [
            (if $invalid_count > 0 then "invalid_rows_present" else empty end),
            (if $duplicate_count > 0 then "duplicate_values_present" else empty end),
            (if $valid_count == 0 then "no_valid_rows" else empty end),
            (if $applied_count == 0 then "no_applied_rows_after_dedup" else empty end),
            (if $non_canonical_count > 0 then "non_canonical_values_present" else empty end),
            (if ($missing_en | length) > 0 then "missing_localization_keys_en" else empty end),
            (if ($missing_ko | length) > 0 then "missing_localization_keys_ko" else empty end)
          ]
        ')"

      if [[ "$(jq 'length' <<<"${FAIL_REASONS}")" -gt 0 ]]; then
        STATUS="fail"
      fi
    fi
  fi
fi

REPORT_JSON="$(jq -nc \
  --arg generated_at "${TIMESTAMP_UTC}" \
  --arg mode "${MODE}" \
  --arg input_file "${PAYLOAD_FILE}" \
  --arg input_shape "${INPUT_SHAPE}" \
  --arg status "${STATUS}" \
  --argjson raw_count "${RAW_COUNT}" \
  --argjson valid_count "${VALID_COUNT}" \
  --argjson invalid_count "${INVALID_COUNT}" \
  --argjson duplicate_count "${DUPLICATE_COUNT}" \
  --argjson applied_count "${APPLIED_COUNT}" \
  --argjson non_canonical_count "${NON_CANONICAL_COUNT}" \
  --argjson fail_reasons "${FAIL_REASONS}" \
  --argjson duplicate_values "${DUPLICATE_VALUES}" \
  --argjson non_canonical_rows "${NON_CANONICAL_ROWS}" \
  --argjson missing_en_keys "${MISSING_EN_KEYS}" \
  --argjson missing_ko_keys "${MISSING_KO_KEYS}" \
  --argjson required_keys "${REQUIRED_KEYS}" \
  --argjson rows "${ROW_REPORT}" '
{
  generated_at: $generated_at,
  mode: $mode,
  input_file: $input_file,
  input_shape: $input_shape,
  status: $status,
  counts: {
    raw_rows: $raw_count,
    valid_rows: $valid_count,
    invalid_rows: $invalid_count,
    duplicate_rows: $duplicate_count,
    applied_rows: $applied_count,
    non_canonical_rows: $non_canonical_count
  },
  fail_reasons: $fail_reasons,
  duplicate_values: $duplicate_values,
  localization: {
    required_keys: $required_keys,
    missing_en_keys: $missing_en_keys,
    missing_ko_keys: $missing_ko_keys
  },
  non_canonical_rows: $non_canonical_rows,
  rows: $rows
}
')"

echo "backup_provider_options contract validation [${STATUS}]"
echo "mode=${MODE} shape=${INPUT_SHAPE} raw=${RAW_COUNT} valid=${VALID_COUNT} applied=${APPLIED_COUNT} invalid=${INVALID_COUNT} duplicates=${DUPLICATE_COUNT} non_canonical=${NON_CANONICAL_COUNT}"

if [[ "${STATUS}" == "fail" ]]; then
  FAIL_REASON_LINE="$(jq -r '.fail_reasons | join(",")' <<<"${REPORT_JSON}")"
  echo "fail_reasons=${FAIL_REASON_LINE}"
fi

if [[ "$(jq '.localization.missing_en_keys | length' <<<"${REPORT_JSON}")" -gt 0 ]]; then
  MISSING_EN_LINE="$(jq -r '.localization.missing_en_keys | join(",")' <<<"${REPORT_JSON}")"
  echo "missing_en_keys=${MISSING_EN_LINE}"
fi
if [[ "$(jq '.localization.missing_ko_keys | length' <<<"${REPORT_JSON}")" -gt 0 ]]; then
  MISSING_KO_LINE="$(jq -r '.localization.missing_ko_keys | join(",")' <<<"${REPORT_JSON}")"
  echo "missing_ko_keys=${MISSING_KO_LINE}"
fi
if [[ "${NON_CANONICAL_COUNT}" -gt 0 ]]; then
  echo "non_canonical_rows=$(jq -c '.non_canonical_rows' <<<"${REPORT_JSON}")"
fi

if [[ -n "${JSON_OUT}" ]]; then
  mkdir -p "$(dirname "${JSON_OUT}")"
  jq '.' <<<"${REPORT_JSON}" > "${JSON_OUT}"
  echo "Wrote JSON report: ${JSON_OUT}"
fi

if [[ -n "${MARKDOWN_OUT}" ]]; then
  FAIL_REASONS_MD="$(jq -r '.fail_reasons | if length==0 then "- (none)" else map("- " + .) | join("\n") end' <<<"${REPORT_JSON}")"
  MISSING_EN_MD="$(jq -r '.localization.missing_en_keys | if length==0 then "(none)" else join(", ") end' <<<"${REPORT_JSON}")"
  MISSING_KO_MD="$(jq -r '.localization.missing_ko_keys | if length==0 then "(none)" else join(", ") end' <<<"${REPORT_JSON}")"
  mkdir -p "$(dirname "${MARKDOWN_OUT}")"
  cat > "${MARKDOWN_OUT}" <<MARKDOWN
# Backup Provider Options Contract Validation

- Generated At (UTC): ${TIMESTAMP_UTC}
- Mode: ${MODE}
- Input File: ${PAYLOAD_FILE}
- Input Shape: ${INPUT_SHAPE}
- Status: ${STATUS}

## Counts

- raw_rows: ${RAW_COUNT}
- valid_rows: ${VALID_COUNT}
- invalid_rows: ${INVALID_COUNT}
- duplicate_rows: ${DUPLICATE_COUNT}
- applied_rows: ${APPLIED_COUNT}
- non_canonical_rows: ${NON_CANONICAL_COUNT}

## Fail Reasons

${FAIL_REASONS_MD}

## Missing Localization Keys

- en: ${MISSING_EN_MD}
- ko: ${MISSING_KO_MD}
MARKDOWN
  echo "Wrote Markdown report: ${MARKDOWN_OUT}"
fi

if [[ "${STATUS}" == "pass" ]]; then
  exit 0
fi

exit 1
