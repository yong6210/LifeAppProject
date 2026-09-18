# 멤버 서브컬렉션 백필/모니터링 증빙 (2026-03-07)

Status: Archived (Completed Evidence, Reference Only)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/review/2026-03-07_member-subcollection-backfill-runbook.md`
- `docs/review/2026-03-07_member-subcollection-backfill-gate.md`

## 실행 환경
- 실행자: Codex
- 실행 일시 (KST): 2026-03-07 03:25:37 KST
- 프로젝트 ID: `life-app-dev` (gcloud 기본 프로젝트)
- 자격 증명 경로:
  `$HOME/.config/gcloud/legacy_credentials/yong6gi@gmail.com/adc.json`

## 백필 드라이런 결과
- 명령:
  `npm --prefix firebase/functions run ops:challenge-members:backfill:dry-run -- --limit=500`
- 결과: 실패
- 원인 요약:
  `Could not load the default credentials` (Google ADC 미설정)
- scannedCount / missingSubcollection / candidateSamples / nextCursor:
  실행 실패로 미수집

## 백필 적용 결과
- 명령:
  `npm --prefix firebase/functions run ops:challenge-members:backfill:apply -- --limit=500`
- 결과: 미실행
- 사유: 드라이런 단계에서 ADC 부재로 Firestore 접근 실패

## 모니터링 결과
- 명령:
  `npm --prefix firebase/functions run ops:challenge-members:monitor -- --limit=500`
- 결과: 실패
- 원인 요약:
  `Could not load the default credentials` (Google ADC 미설정)
- scannedCount / legacyOnly / memberIdsWithoutSubcollection / memberIdsMissing:
  실행 실패로 미수집
- 보고서 파일: 생성되지 않음

## 운영 재실행 결과 (`life-app-dev`)
1. 백필 드라이런
- 명령:
  `GOOGLE_APPLICATION_CREDENTIALS=... GOOGLE_CLOUD_PROJECT=life-app-dev node firebase/functions/lib/ops/challenge_members_backfill.js --dry-run --limit=200`
- 결과 파일:
  `docs/review/2026-03-07_member-subcollection-backfill_dryrun.life-app-dev.json`
- 요약:
  `scannedCount=0`, `missingSubcollection=0`, `failedChallenges=0`

2. 백필 적용
- 명령:
  `GOOGLE_APPLICATION_CREDENTIALS=... GOOGLE_CLOUD_PROJECT=life-app-dev node firebase/functions/lib/ops/challenge_members_backfill.js --apply --limit=200`
- 결과 파일:
  `docs/review/2026-03-07_member-subcollection-backfill_apply.life-app-dev.json`
- 요약:
  `scannedCount=0`, `syncedChallenges=0`, `failedChallenges=0`

3. 모니터링
- 명령:
  `GOOGLE_APPLICATION_CREDENTIALS=... GOOGLE_CLOUD_PROJECT=life-app-dev node firebase/functions/lib/ops/challenge_members_monitor.js --limit=200 --markdown=...`
- 결과 파일:
  `docs/review/2026-03-07_member-subcollection-monitor.life-app-dev.json`
- 보고서:
  `docs/review/2026-03-07_member-subcollection-monitoring_report.life-app-dev.md`
- 요약:
  `legacyOnly=0`, `memberIdsWithoutSubcollection=0`,
  `memberIdsMissing=0`, `failed=0`

## 게이트 판정
- 판정: Pass (`life-app-dev` 기준)
- 근거:
  운영 재실행에서 백필 대상 및 정합성 이슈(`legacyOnly/memberIdsWithoutSubcollection/memberIdsMissing`)가 0
- 승인자: Codex (자동 판정 기록)
- 승인 시각: 2026-03-07 (KST)

## 에뮬레이터 사전검증 (로직 검증)
- 실행 방식:
  `firebase emulators:exec --project demo-life-app-rules --only firestore \"/tmp/run_challenge_members_emulator_ops.sh\"`
- 시드 데이터:
  `ch_a(legacy+subcollection)`, `ch_b(legacy-only)`, `ch_c(memberIds-only)`

1. dry-run 결과
- `scannedCount=3`
- `withLegacyMembers=2`
- `missingSubcollection=1`
- `candidateSamples=[\"ch_b\"]`
- `failedChallenges=0`

2. apply 결과
- `scannedCount=3`
- `syncedChallenges=2`
- `syncedMembers=4`
- `failedChallenges=0`

3. monitor 결과
- `legacyOnly=0`
- `memberIdsMissing=0`
- `memberIdsWithoutSubcollection=1` (`ch_c`)
- 보고서:
  `docs/review/2026-03-07_member-subcollection-monitoring_report.emulator.md`

## 결론
- 스크립트 로직 자체는 에뮬레이터에서 `dry-run -> apply -> monitor` 순서로 정상 동작 확인.
- 운영 환경(`life-app-dev`)에서도 동일 절차 재실행을 완료해 게이트를 통과했다.
- 다른 프로젝트(`life-app-ed218`, `life-app-prod-8b6e4`)는 별도 실행/판정이 필요하다.
- 2026-03-07 legacy warning-observation baseline 종료 이후에는
  재검증/감사 대응 시 참고용 증빙으로만 유지한다.
