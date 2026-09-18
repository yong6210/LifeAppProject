# 커뮤니티 챌린지 Legacy `members` Array 의존 제거 계획서 (2026-03-07)

Status: Completed (Closed)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/community_challenges.md`
- `docs/review/2026-03-07_legacy-members-array-removal_context.md`
- `docs/review/2026-03-07_legacy-members-array-removal_checklist.md`

## 목표
- 챌린지 멤버 SSOT를 `memberIds` + members sub-collection으로 고정
- 클라이언트/Rules/Cloud Function의 legacy root `members` 의존 제거
- 회귀 없는 상태로 문서/검증 근거까지 정합화

## 실행 설계 (완료)
1. 게이트 확인
- 백필/모니터링 증빙 통과(`life-app-dev`) 후 제거 작업 착수

2. 모델/저장소 전환
- 모델 직렬화/역직렬화에서 legacy 경로 제거
- 저장소 write/read/mutation fallback 제거 및 sub-collection 기준 고정

3. Rules/Functions 정리
- Rules에서 legacy shape 제거 + members write 최소 권한 정책 도입
- `onCommunityChallengeWrite` legacy live sync 제거(삭제 clear + warning 로깅만 유지)

4. 검증
- Flutter analyze/test
- Functions build/test
- Rules emulator test
- 코드 검색 기반 legacy 경로 잔존 여부 확인

5. 문서 동기화 + 셀프체크
- 체크리스트 단계별 증빙 업데이트
- SSOT 문서(`docs/community_challenges.md`) 상태/우선순위 동기화
- 셀프체크 중 발견된 잔존 fallback 즉시 수정

## 완료 기준(DoD) 결과
- 프로덕션 모델/저장소 경로의 root `members` read/write 의존 제거: 완료
- Rules/Functions 계약 정리: 완료
- 분석/테스트/규칙 검증: 완료
- 문서 정합화 및 체크리스트 1~7 완료: 완료

## 후속 관찰 항목
- legacy-array warning 로그 단기 관찰 후 migration-only 운영 산출물 보관/종결 처리
