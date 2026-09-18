#!/usr/bin/env bash
set -euo pipefail

# Collect Firebase WEB app measurement IDs per project.
# Also attempts to resolve Firebase analytics property id per project
# (best-effort; requires gcloud + curl and sufficient scopes).
#
# Example:
#   tool/ops/collect_firebase_measurement_ids.sh \
#     --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
#     --json docs/review/backup-provider-health_measurement-ids.json \
#     --markdown docs/review/backup-provider-health_measurement-ids.md

PROJECTS="life-app-dev,life-app-ed218,life-app-prod-8b6e4"
JSON_OUT=""
MARKDOWN_OUT=""

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --projects <csv>      Firebase project ids to scan (default: ${PROJECTS})
  --json <path>         Write JSON output (includes dataset_candidates)
  --markdown <path>     Write Markdown output
  -h, --help            Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --projects)
      PROJECTS="${2:-}"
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

for cmd in firebase jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

IFS=',' read -r -a project_list <<< "${PROJECTS}"
report='{"generated_at":"","projects":[],"dataset_candidates":[]}'
report="$(jq --arg now "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '.generated_at=$now' <<< "${report}")"

for raw_project in "${project_list[@]}"; do
  project="$(echo "${raw_project}" | xargs)"
  [[ -z "${project}" ]] && continue

  apps_json="$(firebase apps:list WEB --project "${project}" --json 2>/dev/null || true)"
  status="$(jq -r '.status // "error"' <<< "${apps_json}" 2>/dev/null || echo "error")"
  if [[ "${status}" != "success" ]]; then
    report="$(jq \
      --arg project "${project}" \
      --arg status "apps_list_error" \
      '.projects += [{project_id:$project, status:$status, web_apps:[]}]' <<< "${report}")"
    continue
  fi

  web_apps="$(jq -c '.result // []' <<< "${apps_json}")"
  web_count="$(jq 'length' <<< "${web_apps}")"
  if [[ "${web_count}" -eq 0 ]]; then
    report="$(jq \
      --arg project "${project}" \
      --arg status "no_web_apps" \
      '.projects += [{project_id:$project, status:$status, web_apps:[]}]' <<< "${report}")"
    continue
  fi

  resolved_apps='[]'
  while IFS= read -r app; do
    app_id="$(jq -r '.appId // ""' <<< "${app}")"
    display_name="$(jq -r '.displayName // ""' <<< "${app}")"
    [[ -z "${app_id}" ]] && continue

    sdk_json="$(firebase apps:sdkconfig WEB "${app_id}" --project "${project}" --json 2>/dev/null || true)"
    sdk_status="$(jq -r '.status // "error"' <<< "${sdk_json}" 2>/dev/null || echo "error")"
    if [[ "${sdk_status}" != "success" ]]; then
      resolved_apps="$(jq \
        --arg app_id "${app_id}" \
        --arg display_name "${display_name}" \
        --arg status "sdkconfig_error" \
        '. + [{app_id:$app_id, display_name:$display_name, status:$status}]' <<< "${resolved_apps}")"
      continue
    fi

    measurement_id="$(jq -r '.result.sdkConfig.measurementId // ""' <<< "${sdk_json}")"
    project_number="$(jq -r '.result.sdkConfig.projectNumber // ""' <<< "${sdk_json}")"
    resolved_apps="$(jq \
      --arg app_id "${app_id}" \
      --arg display_name "${display_name}" \
      --arg status "ok" \
      --arg measurement_id "${measurement_id}" \
      --arg project_number "${project_number}" \
      '. + [{
        app_id:$app_id,
        display_name:$display_name,
        status:$status,
        measurement_id:$measurement_id,
        project_number:$project_number
      }]' <<< "${resolved_apps}")"
  done < <(jq -c '.[]' <<< "${web_apps}")

  analytics_property_id=""
  analytics_details_status="not_checked"
  analytics_details_error=""
  if command -v gcloud >/dev/null 2>&1 &&
    command -v curl >/dev/null 2>&1; then
    set +e
    firebase_token="$(gcloud auth print-access-token 2>/dev/null)"
    token_exit=$?
    set -e
    if [[ "${token_exit}" -eq 0 && -n "${firebase_token}" ]]; then
      set +e
      analytics_details_json="$(curl -sS \
        -H "Authorization: Bearer ${firebase_token}" \
        -H "x-goog-user-project: ${project}" \
        "https://firebase.googleapis.com/v1beta1/projects/${project}/analyticsDetails")"
      details_exit=$?
      set -e
      if [[ "${details_exit}" -eq 0 && -n "${analytics_details_json}" ]]; then
        analytics_property_id="$(jq -r '.analyticsProperty.id // ""' <<< "${analytics_details_json}" 2>/dev/null || true)"
        if [[ -n "${analytics_property_id}" ]]; then
          analytics_details_status="ok"
        else
          analytics_details_status="error"
          analytics_details_error="$(jq -r '.error.message // "analytics property id missing"' <<< "${analytics_details_json}" 2>/dev/null || echo "analytics property id missing")"
        fi
      else
        analytics_details_status="error"
        analytics_details_error="analyticsDetails request failed"
      fi
    else
      analytics_details_status="token_error"
      analytics_details_error="gcloud auth print-access-token failed"
    fi
  fi

  report="$(jq \
    --arg project "${project}" \
    --arg status "ok" \
    --arg analytics_property_id "${analytics_property_id}" \
    --arg analytics_details_status "${analytics_details_status}" \
    --arg analytics_details_error "${analytics_details_error}" \
    --argjson resolved_apps "${resolved_apps}" \
    '.projects += [{
      project_id:$project,
      status:$status,
      analytics_property_id:$analytics_property_id,
      analytics_details_status:$analytics_details_status,
      analytics_details_error:$analytics_details_error,
      web_apps:$resolved_apps
    }]' <<< "${report}")"
done

report="$(jq '
  .dataset_candidates = (
    (
      [.projects[].web_apps[]? | .project_number | select(length > 0) | "analytics_\(.)"] +
      [.projects[] | .analytics_property_id | select(length > 0) | "analytics_\(.)"]
    ) | unique
  )' <<< "${report}")"

if [[ -n "${JSON_OUT}" ]]; then
  mkdir -p "$(dirname "${JSON_OUT}")"
  jq '.' <<< "${report}" > "${JSON_OUT}"
  echo "Wrote JSON report: ${JSON_OUT}"
fi

if [[ -n "${MARKDOWN_OUT}" ]]; then
  mkdir -p "$(dirname "${MARKDOWN_OUT}")"
  {
    echo "# Firebase Measurement ID Report"
    echo
    echo "- Generated At (UTC): \`$(jq -r '.generated_at' <<< "${report}")\`"
    echo "- Projects: \`${PROJECTS}\`"
    echo
    while IFS= read -r p; do
      project_id="$(jq -r '.project_id' <<< "${p}")"
      project_status="$(jq -r '.status' <<< "${p}")"
      echo "## ${project_id}"
      echo
      echo "- status: \`${project_status}\`"
      analytics_property_id="$(jq -r '.analytics_property_id // ""' <<< "${p}")"
      analytics_details_status="$(jq -r '.analytics_details_status // "not_checked"' <<< "${p}")"
      analytics_details_error="$(jq -r '.analytics_details_error // ""' <<< "${p}")"
      echo "- analytics_property_id: \`${analytics_property_id}\`"
      echo "- analytics_details_status: \`${analytics_details_status}\`"
      if [[ -n "${analytics_details_error}" ]]; then
        echo "- analytics_details_error: \`${analytics_details_error}\`"
      fi
      app_count="$(jq '.web_apps | length' <<< "${p}")"
      echo "- web_apps: \`${app_count}\`"
      while IFS= read -r app; do
        app_id="$(jq -r '.app_id' <<< "${app}")"
        display_name="$(jq -r '.display_name // ""' <<< "${app}")"
        app_status="$(jq -r '.status' <<< "${app}")"
        measurement_id="$(jq -r '.measurement_id // ""' <<< "${app}")"
        project_number="$(jq -r '.project_number // ""' <<< "${app}")"
        echo "- app: \`${display_name}\` (\`${app_id}\`) status=\`${app_status}\` measurement_id=\`${measurement_id}\` project_number=\`${project_number}\`"
      done < <(jq -c '.web_apps[]?' <<< "${p}")
      echo
    done < <(jq -c '.projects[]' <<< "${report}")
    dataset_candidates_csv="$(jq -r '.dataset_candidates | join(",")' <<< "${report}")"
    echo "## Dataset Candidates"
    echo
    echo "- candidates: \`${dataset_candidates_csv}\`"
  } > "${MARKDOWN_OUT}"
  echo "Wrote Markdown report: ${MARKDOWN_OUT}"
fi

jq -r '.projects[] | "\(.project_id): status=\(.status), property=\(.analytics_property_id // ""), web_apps=\(.web_apps|length)"' <<< "${report}"
