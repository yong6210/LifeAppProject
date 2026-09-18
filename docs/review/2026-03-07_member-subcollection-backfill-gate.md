# 멤버 서브컬렉션 백필/모니터링 게이트 판정 (2026-03-07)

Status: Archived (Gate Passed, Reference Only)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/review/2026-03-07_member-subcollection-migration_checklist.md`
- `docs/review/2026-03-07_legacy-members-array-removal_checklist.md`
- `docs/community_challenges.md`

## 판정 목적
- legacy `members` array 의존 제거 착수 전, 백필/모니터링 완료 증빙이 준비되었는지 확인한다.

## 확인 범위
1. 문서 확인
- `docs/community_challenges.md`
- `docs/review/2026-03-07_member-subcollection-migration_checklist.md`
- `docs/review/*` 내 backfill/monitor 관련 문서

2. 저장소 검색
- 키워드: `backfill`, `monitoring window`, `members only`, `legacy array 의존 제거`
- 검색 경로: `docs`, `firebase/functions/src`, `lib`, `test`

## 확인 결과
- 백필/모니터링 실행 자산(스크립트/런북/템플릿): 준비 완료
- 운영 데이터 실행 결과(`life-app-dev`):
  - dry-run: `scannedCount=0`, `missingSubcollection=0`
  - apply: `syncedChallenges=0`, `failedChallenges=0`
  - monitor: `legacyOnly=0`, `memberIdsWithoutSubcollection=0`,
    `memberIdsMissing=0`
- 실행 환경 근거:
  - `GOOGLE_APPLICATION_CREDENTIALS`:
    `$HOME/.config/gcloud/legacy_credentials/yong6gi@gmail.com/adc.json`
  - `GOOGLE_CLOUD_PROJECT=life-app-dev`

## 게이트 판정
- 결과: **Passed (`life-app-dev` 기준)**
- 이유:
  운영 재실행 결과에서 legacy array 제거 착수 게이트 지표가 모두 0으로 확인됐다.

## 해소 조치(이번 단계 완료)
1. 실행 스크립트 추가
- `firebase/functions/src/ops/challenge_members_backfill.ts`
- `firebase/functions/src/ops/challenge_members_monitor.ts`

2. 실행 명령 연결
- `firebase/functions/package.json` scripts:
  - `ops:challenge-members:backfill:dry-run`
  - `ops:challenge-members:backfill:apply`
  - `ops:challenge-members:monitor`

3. 운영 문서화
- 실행 런북:
  `docs/review/2026-03-07_member-subcollection-backfill-runbook.md`
- 증빙 템플릿:
  `docs/review/2026-03-07_member-subcollection-backfill-evidence.md`

4. 실행 가능성 검증
- `npm --prefix firebase/functions run build` 통과
- `node firebase/functions/lib/ops/challenge_members_backfill.js --help` 통과
- `node firebase/functions/lib/ops/challenge_members_monitor.js --help` 통과

5. 운영 실행 시도 결과
- 백필 드라이런:
  `Could not load the default credentials`로 실패
- 모니터링:
  `Could not load the default credentials`로 실패
- 증빙 문서 반영:
  `docs/review/2026-03-07_member-subcollection-backfill-evidence.md`

6. 에뮬레이터 실행 검증 결과
- `firebase emulators:exec --project demo-life-app-rules --only firestore ...`
  로 `dry-run -> apply -> monitor` 전 구간 실행 성공
- 핵심 결과:
  - dry-run: `missingSubcollection=1` (`ch_b`)
  - apply: `syncedChallenges=2`, `failedChallenges=0`
  - monitor: `legacyOnly=0`, `memberIdsMissing=0`
- 보고서:
  `docs/review/2026-03-07_member-subcollection-monitoring_report.emulator.md`

7. 운영 재실행 결과 (`life-app-dev`)
- 드라이런 결과 파일:
  `docs/review/2026-03-07_member-subcollection-backfill_dryrun.life-app-dev.json`
- 적용 결과 파일:
  `docs/review/2026-03-07_member-subcollection-backfill_apply.life-app-dev.json`
- 모니터링 결과 파일:
  `docs/review/2026-03-07_member-subcollection-monitor.life-app-dev.json`
- 모니터링 리포트:
  `docs/review/2026-03-07_member-subcollection-monitoring_report.life-app-dev.md`

## 게이트 해소를 위한 최소 산출물
1. 백필 실행 증빙
- 대상 문서 수, 성공/실패 수, 재시도 결과, 실행 시각

2. 모니터링 증빙
- 관측 기간, 샘플링 기준, 서브컬렉션 누락률 추이, 종료 판정 시각

3. 승인 로그
- 제거 작업 착수 승인자/승인 시각/근거 링크

## 결론
- `life-app-dev` 기준으로 게이트가 통과되어 체크리스트 2번으로 진행 가능하다.
- 다른 프로젝트(`life-app-ed218`, `life-app-prod-8b6e4`)는 별도 판정이 필요하다.
- 2026-03-07 legacy warning-observation 트랙 종료 후 active 실행 문서에서는 제외하고
  참고 증빙으로만 보관한다.
