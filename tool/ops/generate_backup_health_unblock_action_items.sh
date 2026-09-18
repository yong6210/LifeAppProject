#!/usr/bin/env bash
set -euo pipefail

# Generate operator action items from preflight summary JSON.
#
# Example:
#   tool/ops/generate_backup_health_unblock_action_items.sh \
#     --summary-json docs/review/2026-03-07_backup-provider-health_preflight_summary.json \
#     --markdown docs/review/2026-03-08_backup-provider-health_unblock_action-items.md

SUMMARY_JSON=""
MARKDOWN_OUT=""
REPO="yong6210/Flutter_Project_1"
TARGET_PROJECT=""
PROJECTS=""
LOCATIONS=""
PREFLIGHT_PREFIX="docs/review/$(date +%F)_backup-provider-health_preflight"

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --summary-json <path>     Preflight summary JSON path (required)
  --markdown <path>         Output markdown path (required)
  --repo <owner/name>       Target GitHub repo (default: ${REPO})
  --target-project <id>     Override target GCP project (optional)
  --projects <csv>          Override project list (optional)
  --locations <csv>         Override location list (optional)
  --preflight-prefix <path> Prefix for rerun preflight output files (optional)
  -h, --help                Show help
EOF
}

emit_action_section() {
  local action="$1"
  local idx="$2"

  case "${action}" in
    configure_github_auth)
      echo "### ${idx}) GitHub 인증 구성"
      echo
      cat <<'EOF'
```bash
gh auth login
gh auth status -h github.com
```
EOF
      echo
      ;;
    reauth_with_analytics_scope)
      echo "### ${idx}) Google Analytics scope 포함 재인증"
      echo
      cat <<'EOF'
```bash
gcloud auth application-default login \
  --scopes="https://www.googleapis.com/auth/cloud-platform,https://www.googleapis.com/auth/analytics.readonly"
```
EOF
      echo
      ;;
    grant_bigquery_metadata_permissions)
      echo "### ${idx}) BigQuery metadata 조회 권한 확인/보강"
      echo
      printf '%s\n' '```bash'
      printf '%s\n' 'ACTIVE_ACCOUNT="$(gcloud auth list --filter=status:ACTIVE --format='"'"'value(account)'"'"' | head -n 1)"'
      printf '%s\n' 'echo "Active account: ${ACTIVE_ACCOUNT}"'
      printf '%s\n' "bq query --project_id=\"${TARGET_PROJECT}\" --location=US --use_legacy_sql=false \\"
      printf '%s\n' "  'SELECT schema_name FROM \`${TARGET_PROJECT}\`.INFORMATION_SCHEMA.SCHEMATA LIMIT 1'"
      printf '%s\n' '```'
      cat <<'EOF'
- 최소 확인 권한:
    - `roles/bigquery.jobUser` (project)
    - `roles/bigquery.dataViewer` (export dataset)
    - region metadata 조회 가능 권한
EOF
      echo
      ;;
    confirm_ga4_export_destination)
      echo "### ${idx}) GA4 -> BigQuery export dataset/location 확정"
      echo
      printf '%s\n' '```bash'
      printf '%s\n' 'tool/ops/diagnose_backup_health_environment.sh \'
      printf '%s\n' "  --projects ${PROJECTS} \\"
      printf '%s\n' "  --locations ${LOCATIONS} \\"
      printf '%s\n' "  --target-project ${TARGET_PROJECT} \\"
      printf '%s\n' '  --markdown docs/review/$(date +%F)_backup-provider-health_env-diagnosis.md \'
      printf '%s\n' '  --json docs/review/$(date +%F)_backup-provider-health_env-diagnosis.json'
      printf '%s\n' ''
      printf '%s\n' 'tool/ops/discover_backup_health_bq_cross_project.sh \'
      printf '%s\n' "  --projects ${PROJECTS} \\"
      printf '%s\n' "  --locations ${LOCATIONS} \\"
      printf '%s\n' '  --json docs/review/$(date +%F)_backup-provider-health_bq-cross-discovery.json'
      printf '%s\n' '```'
      echo
      ;;
    rerun_preflight_after_fixes)
      echo "### ${idx}) preflight 재실행"
      echo
      printf '%s\n' '```bash'
      printf '%s\n' 'tool/ops/run_backup_health_unblock_preflight.sh \'
      printf '%s\n' "  --projects ${PROJECTS} \\"
      printf '%s\n' "  --locations ${LOCATIONS} \\"
      printf '%s\n' "  --target-project ${TARGET_PROJECT} \\"
      printf '%s\n' "  --prefix ${PREFLIGHT_PREFIX}"
      printf '%s\n' '```'
      echo
      ;;
    *)
      echo "### ${idx}) ${action}"
      echo
      echo "- 템플릿 명령이 없는 action code입니다. preflight 요약을 기준으로 수동 조치하세요."
      echo
      ;;
  esac
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --summary-json)
      SUMMARY_JSON="${2:-}"
      shift 2
      ;;
    --markdown)
      MARKDOWN_OUT="${2:-}"
      shift 2
      ;;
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
    --preflight-prefix)
      PREFLIGHT_PREFIX="${2:-}"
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

if [[ -z "${SUMMARY_JSON}" || -z "${MARKDOWN_OUT}" ]]; then
  echo "--summary-json and --markdown are required." >&2
  usage >&2
  exit 1
fi

if [[ ! -f "${SUMMARY_JSON}" ]]; then
  echo "Summary JSON not found: ${SUMMARY_JSON}" >&2
  exit 1
fi

for cmd in jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Required command not found: ${cmd}" >&2
    exit 1
  fi
done

generated_at="$(jq -r '.generated_at // ""' "${SUMMARY_JSON}")"
overall_status="$(jq -r '.overall_status // "unknown"' "${SUMMARY_JSON}")"
summary_target_project="$(jq -r '.target_project // ""' "${SUMMARY_JSON}")"
summary_projects="$(jq -r '.projects // ""' "${SUMMARY_JSON}")"
summary_locations="$(jq -r '.locations // ""' "${SUMMARY_JSON}")"

if [[ -z "${TARGET_PROJECT}" ]]; then
  TARGET_PROJECT="${summary_target_project}"
fi
if [[ -z "${PROJECTS}" ]]; then
  PROJECTS="${summary_projects}"
fi
if [[ -z "${LOCATIONS}" ]]; then
  LOCATIONS="${summary_locations}"
fi

if [[ -z "${TARGET_PROJECT}" ]]; then
  TARGET_PROJECT="life-app-prod-8b6e4"
fi
if [[ -z "${PROJECTS}" ]]; then
  PROJECTS="life-app-dev,life-app-ed218,life-app-prod-8b6e4"
fi
if [[ -z "${LOCATIONS}" ]]; then
  LOCATIONS="US,asia-northeast3"
fi

github_auth_status="$(jq -r '.readiness.github_auth_status // "unknown"' "${SUMMARY_JSON}")"
oauth_has_analytics_readonly="$(jq -r '.readiness.oauth_has_analytics_readonly // false' "${SUMMARY_JSON}")"
oauth_has_analytics_edit="$(jq -r '.readiness.oauth_has_analytics_edit // false' "${SUMMARY_JSON}")"
ga4_bigquery_links_status="$(jq -r '.readiness.ga4_bigquery_links_status // "unknown"' "${SUMMARY_JSON}")"
bq_region_metadata_probe_status="$(jq -r '.readiness.bq_region_metadata_probe_status // "unknown"' "${SUMMARY_JSON}")"
bq_transfer_config_probe_status="$(jq -r '.readiness.bq_transfer_config_probe_status // "unknown"' "${SUMMARY_JSON}")"
cross_matched_projects="$(jq -r '.readiness.cross_matched_projects // 0' "${SUMMARY_JSON}")"

mkdir -p "$(dirname "${MARKDOWN_OUT}")"

{
  echo "# Backup Health Unblock Action Items"
  echo
  echo "- Source Summary: \`${SUMMARY_JSON}\`"
  echo "- Generated At (UTC): \`${generated_at}\`"
  echo "- Overall Status: \`${overall_status}\`"
  echo "- Repo: \`${REPO}\`"
  echo "- Target Project: \`${TARGET_PROJECT}\`"
  echo
  echo "## 현재 차단 신호"
  echo
  echo "- \`github_auth_status=${github_auth_status}\`"
  echo "- \`oauth_has_analytics_readonly=${oauth_has_analytics_readonly}\`"
  echo "- \`oauth_has_analytics_edit=${oauth_has_analytics_edit}\`"
  echo "- \`ga4_bigquery_links_status=${ga4_bigquery_links_status}\`"
  echo "- \`bq_region_metadata_probe_status=${bq_region_metadata_probe_status}\`"
  echo "- \`bq_transfer_config_probe_status=${bq_transfer_config_probe_status}\`"
  echo "- \`cross_matched_projects=${cross_matched_projects}\`"
  echo

  echo "## 빠른 재실행 (권장)"
  echo
  printf '%s\n' '```bash'
  printf '%s\n' 'bash tool/ops/run_backup_health_unblock_iteration.sh \'
  printf '%s\n' "  --repo ${REPO} \\"
  printf '%s\n' "  --target-project ${TARGET_PROJECT} \\"
  printf '%s\n' "  --projects ${PROJECTS} \\"
  printf '%s\n' "  --locations ${LOCATIONS} \\"
  printf '%s\n' '  --date-tag $(date +%F) \'
  printf '%s\n' '  --attempt-manual-gate-if-ready true'
  printf '%s\n' '```'
  echo

  if jq -e '(.blockers // [] | length) > 0' "${SUMMARY_JSON}" >/dev/null; then
    echo "## Blockers"
    echo
    while IFS= read -r blocker; do
      [[ -n "${blocker}" ]] && echo "- \`${blocker}\`"
    done < <(jq -r '.blockers // [] | .[]' "${SUMMARY_JSON}")
    echo
  fi

  if jq -e '(.next_actions // [] | length) > 0' "${SUMMARY_JSON}" >/dev/null; then
    echo "## 우선순위 실행 항목"
    echo
    idx=1
    while IFS= read -r action; do
      [[ -z "${action}" ]] && continue
      emit_action_section "${action}" "${idx}"
      idx=$((idx + 1))
    done < <(jq -r '.next_actions // [] | .[]' "${SUMMARY_JSON}")
  fi

  echo "## manual gate 실행 (preflight 통과 후)"
  echo
  printf '%s\n' '```bash'
  printf '%s\n' 'tool/ops/run_backup_health_workflow_manual_gate.sh \'
  printf '%s\n' "  --repo ${REPO} \\"
  printf '%s\n' "  --project ${TARGET_PROJECT} \\"
  printf '%s\n' '  --dry-run true \'
  printf '%s\n' '  --auto-discover true \'
  printf '%s\n' '  --wait'
  printf '%s\n' '```'
  echo

  echo "## repo 상태 스냅샷 증적 저장 (manual gate 전/후)"
  echo
  printf '%s\n' '```bash'
  printf '%s\n' 'tool/ops/capture_backup_health_repo_state.sh \'
  printf '%s\n' "  --repo ${REPO} \\"
  printf '%s\n' '  --workflow backup-provider-config-health.yml \'
  printf '%s\n' '  --json docs/review/$(date +%F)_backup-provider-health_repo-state-snapshot.json \'
  printf '%s\n' '  --markdown docs/review/$(date +%F)_backup-provider-health_repo-state-snapshot.md'
  printf '%s\n' '```'
  echo

  echo "## 완료 판정"
  echo
  cat <<'EOF'
- preflight summary에서 아래 모두 충족:
  - `github_auth_status`가 `authenticated` 또는 `token_env_present`
  - `oauth_has_analytics_readonly=true` 또는 `oauth_has_analytics_edit=true`
  - `cross_matched_projects > 0` 또는 `confirmed_dataset/location` 입력
- `run_backup_health_workflow_manual_gate.sh`로 `workflow_dispatch` run id 확보 및 성공 확인
- repo state snapshot에서 필수 변수/시크릿 존재와 최근 run 성공 이력 확인
EOF
} > "${MARKDOWN_OUT}"

echo "Wrote action items markdown: ${MARKDOWN_OUT}"
