#!/usr/bin/env bash
set -euo pipefail

# Lightweight auth/permission pre-check for backup health unblock.
#
# It validates:
# - GitHub auth readiness (gh session or GH_TOKEN/GITHUB_TOKEN)
# - Google access token scopes (analytics/cloud-platform/bigquery)
# - BigQuery metadata probe permission on region-us INFORMATION_SCHEMA
#
# Example:
#   tool/ops/check_backup_health_auth_prerequisites.sh \
#     --target-project life-app-prod-8b6e4 \
#     --json docs/review/2026-03-08_backup-provider-health_auth-prereq-check.json \
#     --markdown docs/review/2026-03-08_backup-provider-health_auth-prereq-check.md

TARGET_PROJECT="life-app-prod-8b6e4"
JSON_OUT=""
MARKDOWN_OUT=""

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --target-project <id> Project id for BigQuery metadata probe (default: ${TARGET_PROJECT})
  --json <path>         Write JSON output
  --markdown <path>     Write Markdown output
  -h, --help            Show this help
EOF
}

append_csv_item() {
  local current="${1:-}"
  local item="${2:-}"
  if [[ -z "${item}" ]]; then
    echo "${current}"
    return 0
  fi
  if [[ -z "${current}" ]]; then
    echo "${item}"
  else
    echo "${current},${item}"
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target-project)
      TARGET_PROJECT="${2:-}"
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

for cmd in jq gcloud bq curl; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

gh_cli="missing"
gh_auth_status="unknown"
gh_token_env_present="false"
gh_message=""
if [[ -n "${GH_TOKEN:-}" || -n "${GITHUB_TOKEN:-}" ]]; then
  gh_token_env_present="true"
fi

if command -v gh >/dev/null 2>&1; then
  gh_cli="installed"
  if gh auth status >/dev/null 2>&1; then
    gh_auth_status="authenticated"
    gh_message="gh auth session is active"
  elif [[ "${gh_token_env_present}" == "true" ]]; then
    gh_auth_status="token_env_present"
    gh_message="GH_TOKEN/GITHUB_TOKEN detected"
  else
    gh_auth_status="missing"
    gh_message="Run gh auth login or set GH_TOKEN/GITHUB_TOKEN"
  fi
else
  gh_auth_status="missing_cli"
  gh_message="gh CLI not found"
fi

active_account="$(gcloud auth list --filter=status:ACTIVE --format='value(account)' | head -n 1)"
active_project="$(gcloud config list --format='value(core.project)' 2>/dev/null || true)"

token=""
token_source="none"
token="$(gcloud auth application-default print-access-token 2>/dev/null || true)"
if [[ -n "${token}" ]]; then
  token_source="application_default"
else
  token="$(gcloud auth print-access-token 2>/dev/null || true)"
  if [[ -n "${token}" ]]; then
    token_source="gcloud_auth"
  fi
fi
token_probe_status="skipped_no_token"
token_probe_message=""
token_scopes_csv=""
has_analytics_readonly="false"
has_analytics_edit="false"
has_cloud_platform="false"
has_bigquery="false"

if [[ -n "${token}" ]]; then
  tokeninfo_json="$(curl -sS "https://oauth2.googleapis.com/tokeninfo?access_token=${token}" || true)"
  tokeninfo_error="$(jq -r '.error_description // .error // ""' <<< "${tokeninfo_json}" 2>/dev/null || true)"
  if [[ -n "${tokeninfo_error}" ]]; then
    token_probe_status="error"
    token_probe_message="${tokeninfo_error}"
  else
    scope_string="$(jq -r '.scope // ""' <<< "${tokeninfo_json}" 2>/dev/null || true)"
    if [[ -n "${scope_string}" ]]; then
      token_probe_status="ok"
      token_probe_message="token scopes resolved"
      token_scopes_csv="$(tr ' ' '\n' <<< "${scope_string}" | sed '/^$/d' | paste -sd, -)"
      if [[ " ${scope_string} " == *" https://www.googleapis.com/auth/analytics.readonly "* ]]; then
        has_analytics_readonly="true"
      fi
      if [[ " ${scope_string} " == *" https://www.googleapis.com/auth/analytics.edit "* ]]; then
        has_analytics_edit="true"
      fi
      if [[ " ${scope_string} " == *" https://www.googleapis.com/auth/cloud-platform "* ]]; then
        has_cloud_platform="true"
      fi
      if [[ " ${scope_string} " == *" https://www.googleapis.com/auth/bigquery "* ]]; then
        has_bigquery="true"
      fi
    else
      token_probe_status="no_scope"
      token_probe_message="tokeninfo returned empty scope"
    fi
  fi
fi

metadata_probe_status="skipped"
metadata_probe_message=""
if [[ -n "${token}" ]]; then
  probe_err_file="$(mktemp)"
  probe_query="SELECT schema_name FROM \`${TARGET_PROJECT}\`.INFORMATION_SCHEMA.SCHEMATA LIMIT 1"
  set +e
  bq query \
    --project_id="${TARGET_PROJECT}" \
    --location=US \
    --use_legacy_sql=false \
    --format=json \
    --quiet \
    "${probe_query}" >/dev/null 2>"${probe_err_file}"
  probe_rc=$?
  set -e
  probe_err_msg="$(tr '\n' ' ' < "${probe_err_file}" | sed 's/[[:space:]]\+/ /g' | xargs || true)"
  rm -f "${probe_err_file}"
  if [[ "${probe_rc}" -eq 0 ]]; then
    metadata_probe_status="ok"
    metadata_probe_message="project metadata query succeeded"
  else
    if [[ -z "${probe_err_msg}" ]]; then
      set +e
      debug_out="$(bq query \
        --project_id="${TARGET_PROJECT}" \
        --location=US \
        --use_legacy_sql=false \
        "${probe_query}" 2>&1)"
      set -e
      probe_err_msg="$(echo "${debug_out}" | tr '\n' ' ' | sed 's/[[:space:]]\+/ /g' | xargs || true)"
    fi
    metadata_probe_status="error"
    metadata_probe_message="${probe_err_msg:-metadata query failed}"
    if [[ "${metadata_probe_message}" == *"Access Denied"* ]]; then
      metadata_probe_status="permission_denied"
    fi
  fi
fi

overall_status="blocked"
blockers_csv=""
next_actions_csv=""

if [[ "${gh_auth_status}" != "authenticated" && "${gh_auth_status}" != "token_env_present" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "github_auth_missing")"
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "configure_github_auth")"
fi

if [[ "${has_analytics_readonly}" != "true" && "${has_analytics_edit}" != "true" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "analytics_scope_missing")"
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "reauth_with_analytics_scope")"
fi

if [[ "${metadata_probe_status}" == "permission_denied" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "bq_region_metadata_permission_denied")"
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "grant_bigquery_metadata_permissions")"
elif [[ "${metadata_probe_status}" == "error" ]]; then
  blockers_csv="$(append_csv_item "${blockers_csv}" "bq_region_metadata_probe_error")"
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "verify_bigquery_access_context")"
fi

if [[ -z "${blockers_csv}" ]]; then
  overall_status="ready"
else
  next_actions_csv="$(append_csv_item "${next_actions_csv}" "run_full_preflight")"
fi

report_json="$(jq -n \
  --arg generated_at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --arg overall_status "${overall_status}" \
  --arg target_project "${TARGET_PROJECT}" \
  --arg active_account "${active_account}" \
  --arg active_project "${active_project}" \
  --arg gh_cli "${gh_cli}" \
  --arg gh_auth_status "${gh_auth_status}" \
  --arg gh_message "${gh_message}" \
  --arg gh_token_env_present "${gh_token_env_present}" \
  --arg token_probe_status "${token_probe_status}" \
  --arg token_probe_message "${token_probe_message}" \
  --arg token_source "${token_source}" \
  --arg token_scopes_csv "${token_scopes_csv}" \
  --arg has_analytics_readonly "${has_analytics_readonly}" \
  --arg has_analytics_edit "${has_analytics_edit}" \
  --arg has_cloud_platform "${has_cloud_platform}" \
  --arg has_bigquery "${has_bigquery}" \
  --arg metadata_probe_status "${metadata_probe_status}" \
  --arg metadata_probe_message "${metadata_probe_message}" \
  --arg blockers_csv "${blockers_csv}" \
  --arg next_actions_csv "${next_actions_csv}" \
  '{
    generated_at: $generated_at,
    overall_status: $overall_status,
    target_project: $target_project,
    active_account: $active_account,
    active_project: $active_project,
    github_auth: {
      gh_cli: $gh_cli,
      status: $gh_auth_status,
      message: $gh_message,
      token_env_present: ($gh_token_env_present == "true")
    },
    oauth_token_probe: {
      status: $token_probe_status,
      message: $token_probe_message,
      token_source: $token_source,
      scopes_csv: $token_scopes_csv,
      has_analytics_readonly: ($has_analytics_readonly == "true"),
      has_analytics_edit: ($has_analytics_edit == "true"),
      has_cloud_platform: ($has_cloud_platform == "true"),
      has_bigquery: ($has_bigquery == "true")
    },
    bq_region_metadata_probe: {
      status: $metadata_probe_status,
      message: $metadata_probe_message
    },
    blockers: (
      if ($blockers_csv | length) == 0 then
        []
      else
        ($blockers_csv | split(",") | map(select(length > 0)))
      end
    ),
    next_actions: (
      if ($next_actions_csv | length) == 0 then
        []
      else
        ($next_actions_csv | split(",") | map(select(length > 0)))
      end
    )
  }')"

if [[ -n "${JSON_OUT}" ]]; then
  mkdir -p "$(dirname "${JSON_OUT}")"
  jq '.' <<< "${report_json}" > "${JSON_OUT}"
  echo "Wrote JSON report: ${JSON_OUT}"
fi

if [[ -n "${MARKDOWN_OUT}" ]]; then
  mkdir -p "$(dirname "${MARKDOWN_OUT}")"
  {
    echo "# Backup Health Auth Prerequisite Check"
    echo
    echo "- Generated At (UTC): \`$(jq -r '.generated_at' <<< "${report_json}")\`"
    echo "- Overall Status: \`${overall_status}\`"
    echo "- Target Project: \`${TARGET_PROJECT}\`"
    echo "- Active Account: \`${active_account}\`"
    echo "- Active Project: \`${active_project}\`"
    echo
    echo "## Signals"
    echo
    echo "- github_auth_status: \`${gh_auth_status}\`"
    echo "- oauth_token_probe_status: \`${token_probe_status}\`"
    echo "- oauth_token_source: \`${token_source}\`"
    echo "- oauth_has_analytics_readonly: \`${has_analytics_readonly}\`"
    echo "- oauth_has_analytics_edit: \`${has_analytics_edit}\`"
    echo "- bq_region_metadata_probe_status: \`${metadata_probe_status}\`"
    echo
    if [[ -n "${blockers_csv}" ]]; then
      echo "## Blockers"
      echo
      IFS=',' read -r -a blockers_arr <<< "${blockers_csv}"
      for blocker in "${blockers_arr[@]}"; do
        [[ -n "${blocker}" ]] && echo "- \`${blocker}\`"
      done
      echo
    fi
    if [[ -n "${next_actions_csv}" ]]; then
      echo "## Next Actions"
      echo
      IFS=',' read -r -a actions_arr <<< "${next_actions_csv}"
      for action in "${actions_arr[@]}"; do
        [[ -n "${action}" ]] && echo "- \`${action}\`"
      done
      echo
    fi
  } > "${MARKDOWN_OUT}"
  echo "Wrote Markdown report: ${MARKDOWN_OUT}"
fi

echo "backup-health auth prereq [${overall_status}] gh=${gh_auth_status} token_source=${token_source} analytics_readonly=${has_analytics_readonly} analytics_edit=${has_analytics_edit} bq_metadata=${metadata_probe_status}"

if [[ "${overall_status}" != "ready" ]]; then
  exit 1
fi
