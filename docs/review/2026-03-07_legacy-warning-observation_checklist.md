# Legacy Warning Observation 체크리스트 (2026-03-07)

Status: Completed (Closed)
Scope:
- `docs/community_challenges.md`의 Next Priority
- 대상 함수: `onCommunityChallengeWrite`

- [완료] 1. 배포/로그 관측 가능성 점검 (dev/staging/prod)
- [완료] 2. 안정화 윈도우 경고 baseline 확인 후 마이그레이션 문서 보관

## 1번 완료 반영
- 실행 일시: 2026-03-07 (Asia/Seoul)
- 실행 명령:
  - `firebase deploy --project life-app-dev --only functions:onCommunityChallengeWrite --force`
  - `firebase deploy --project life-app-ed218 --only functions:onCommunityChallengeWrite --force`
  - `firebase deploy --project life-app-prod-8b6e4 --only functions:onCommunityChallengeWrite --force`
  - `firebase functions:list --project life-app-dev`
  - `firebase functions:list --project life-app-ed218`
  - `firebase functions:list --project life-app-prod-8b6e4`
- 결과:
  - `onCommunityChallengeWrite`가 dev/staging/prod 모두 조회 가능 상태
  - prod 선행 차단 해소:
    - `gcloud services enable firestore.googleapis.com --project life-app-prod-8b6e4 --quiet`
    - `gcloud firestore databases create --project life-app-prod-8b6e4 --database='(default)' --location=asia-northeast3 --type=firestore-native --quiet`

## 2번 완료 반영
- 안정화 윈도우 기준(UTC):
  - baseline 조회 시작: `2026-03-07T05:00:00Z`
  - 최종 확인 시각: `2026-03-07T05:11:23Z`
- 실행 명령:
  - probe write/delete(legacy 포함/미포함):
    - `curl -X PATCH/DELETE https://firestore.googleapis.com/v1/projects/<project>/databases/(default)/documents/challenges/<probeDoc>`
      (Bearer: `gcloud auth print-access-token`)
  - warning baseline 조회:
    - `gcloud logging read 'resource.type="cloud_function" AND resource.labels.function_name="onCommunityChallengeWrite" AND jsonPayload.message="Legacy challenge members array detected" AND timestamp>="2026-03-07T05:00:00Z" AND NOT jsonPayload.challengeId:"codex_probe_"' --project <project>`
- 관측 결과:
  - probe 관측 검증:
    - dev/staging/prod에서 `codex_probe_legacy_members_*` 이벤트로 warning 로그 발생 확인
  - baseline(프로브 제외) 결과:
    - `life-app-dev`: 0건
    - `life-app-ed218`: 0건
    - `life-app-prod-8b6e4`: 0건
- 결론:
  - target environments 기준 warning baseline은 0으로 확인되었다.
  - migration-only backfill playbook 문서는 운영 참고용 아카이브 상태로 전환한다.

## 아카이브 반영 문서
- `docs/review/2026-03-07_member-subcollection-backfill-runbook.md`
- `docs/review/2026-03-07_member-subcollection-backfill-gate.md`
- `docs/review/2026-03-07_member-subcollection-backfill-evidence.md`

## 다음 작업(승인 후)
1. `docs/release_readiness.md`의 미완료 2개 항목
   - backup-provider health workflow 변수/시크릿 실주입 + 수동 실행 검증
   - `backup_provider_options` payload/rollback preflight 검증
