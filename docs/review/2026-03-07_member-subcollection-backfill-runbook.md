# 멤버 서브컬렉션 백필/모니터링 런북 (2026-03-07)

Status: Archived (Reference Only)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `firebase/functions/src/ops/challenge_members_backfill.ts`
- `firebase/functions/src/ops/challenge_members_monitor.ts`
- `docs/review/2026-03-07_member-subcollection-backfill-gate.md`

## 목적
- legacy `members` array 의존 제거 전, 백필 실행 및 모니터링 근거를 수집한다.
- 2026-03-07 warning-observation baseline 완료 후 active track에서는 제외되었고,
  필요 시 복구/재점검 용도로만 사용한다.

## 사전 조건
1. Firebase Admin 자격 증명 설정
- `GOOGLE_APPLICATION_CREDENTIALS` 환경변수에 서비스 계정 JSON 경로 지정

2. 실행 위치
- 프로젝트 루트에서 실행

3. 빌드
- `npm --prefix firebase/functions run build`

## 1) 드라이런(영향도 점검)
```bash
npm --prefix firebase/functions run ops:challenge-members:backfill:dry-run -- --limit=500
```
- 확인 포인트:
  - `summary.missingSubcollection`
  - `summary.candidateSamples`
  - `nextCursor`

## 2) 실제 백필 실행
```bash
npm --prefix firebase/functions run ops:challenge-members:backfill:apply -- --limit=500
```
- 페이징 실행 예시:
```bash
npm --prefix firebase/functions run ops:challenge-members:backfill:apply -- --limit=500 --start-after=<last_id>
```
- 확인 포인트:
  - `summary.syncedChallenges`
  - `summary.failedChallenges`
  - `summary.memberIdsUpdated`

## 3) 모니터링 리포트 생성
```bash
npm --prefix firebase/functions run ops:challenge-members:monitor -- --limit=1000 --markdown=\"$PWD/docs/review/2026-03-07_member-subcollection-monitoring_report.md\"
```
- 게이트 기준:
  - `summary.legacyOnly == 0`
  - `summary.memberIdsWithoutSubcollection == 0`
  - `summary.memberIdsMissing == 0`

## 4) 증빙 문서 업데이트
- `docs/review/2026-03-07_member-subcollection-backfill-evidence.md`
  - 실행 시각
  - 범위(스캔 개수/커서)
  - 성공/실패 요약
  - 모니터링 결과
- `docs/review/2026-03-07_member-subcollection-backfill-gate.md`
  - 최종 판정 갱신

## 주의 사항
- 백필은 운영 데이터를 변경한다. 반드시 `--dry-run`으로 선검증 후 진행한다.
- 실패 샘플 ID는 재실행 대상 추적에 사용하고, 임의 삭제/수정은 금지한다.
