# 스파게티 코드/UI 개선 통합 업데이트 로그

Status: Active  
Owner: Engineering  
Last Updated: 2026-03-07  
Related:
- `docs/review/2026-03-04_spaghetti-ui_context.md`
- `docs/review/2026-03-04_spaghetti-ui_plan.md`
- `docs/review/2026-03-04_spaghetti-ui_diagnostic.md`
- `docs/review/2026-03-04_spaghetti-ui_checklist.md`
- `docs/design_review.md`

## 목적

- 체크리스트 3~5단계에서 수행한 리팩토링/검증 결과를 한 문서에 통합해 추적 가능성을 확보한다.
- "무엇을 왜 바꿨는지"와 "무엇이 아직 남았는지"를 분리해서 이후 단계(7번 검토) 기준으로 사용한다.

## 변경 이력

### 1) 사전 진단/규칙 정리 (완료)

- 근거 문서:
  - `docs/review/2026-03-04_spaghetti-ui_diagnostic.md`
  - `docs/review/2026-03-04_document_curation.md`
- 핵심 판단:
  - P0: 타이머 `build()` 내부 부수효과 제거 우선
  - P1: 커뮤니티/타이머 대형 화면 책임 분리
  - 문서 추가 규칙은 Flutter 코드베이스 직접 적용성 기준으로 채택/제외

### 2) 1차 리팩토링 (Community 책임 분리, 완료)

- 주요 파일:
  - `lib/features/community/community_challenges_page.dart`
  - `lib/features/community/community_challenge_actions.dart`
  - `lib/features/community/community_ui_helpers.dart`
  - `lib/features/community/widgets/community_challenge_card.dart`
  - `lib/features/community/widgets/community_create_challenge_sheet.dart`
  - `lib/features/community/widgets/community_join_challenge_sheet.dart`
  - `lib/features/community/widgets/community_engagement_card.dart`
- 핵심 변경:
  - 페이지 파일은 조합 역할 중심으로 정리
  - 비동기 액션 에러 처리 공통화(`runCommunityAction`)
  - 시트/카드/헬퍼를 분리해 단일 파일 결합도 축소

### 3) 2차 리팩토링 (Timer 추가 분리, 완료)

- 주요 파일:
  - `lib/features/timer/timer_page.dart`
  - `lib/features/timer/widgets/timer_coach_card.dart`
  - `lib/features/timer/widgets/timer_permission_section.dart`
- 핵심 변경:
  - `build()` 내부 `addPostFrameCallback` 제거
  - `ref.listenManual(timerControllerProvider)` 기반 announcer 처리로 이전
  - 권한 타일/코치 카드 UI를 위젯 파일로 분리

### 4) 회귀 검증/정리 (완료)

- 정적 분석:
  - `flutter analyze ...` (타이머/커뮤니티 대상 14개 항목)
  - 결과: `No issues found!`
- 테스트:
  - `flutter test ...` (타이머/커뮤니티 대상 8개 파일)
  - 결과: `All tests passed!` (37 tests)
- 검증 중 정리:
  - 테스트 lint(info) 5건 수정
  - 수정 파일:
    - `test/features/timer/sleep_analysis_card_test.dart`
    - `test/features/timer/sleep_routine_planner_test.dart`
    - `test/features/timer/timer_page_workout_entry_test.dart`

## 현재 상태 요약

- 체크리스트 기준:
  - 1~7단계 완료
  - 6단계(본 문서화) 완료 반영
  - 7단계(최종 Self-Check + 전문가 검토) 완료
- 설계 원칙 준수 상태:
  - `build()` 부수효과 제거: 적용
  - 액션 예외 처리 가드: 적용
  - 페이지-위젯 책임 분리: Community/Timer 일부 적용

## 남은 리스크

1. 대형 파일 잔존
- `lib/features/timer/timer_page.dart`, `lib/features/account/account_page.dart`, `lib/features/journal/journal_page.dart`는 여전히 크기가 커 추가 분해 여지가 큼.

2. 디자인 토큰 정합성
- 일부 화면에 하드코딩 색상/스타일 흔적이 남아 있어 토큰 일원화가 완결되지 않음.

3. 검증 범위 한계
- 이번 5단계 테스트는 타이머/커뮤니티 중심 선택 실행이며, 앱 전체 E2E/골든 테스트까지는 포함하지 않음.

## 후속 액션

1. 스파게티/UI 트랙 유지보수:
- 최종 Self-Check/전문가 검토는 완료 상태로 유지하고, 회귀 이슈 재발 시 본 로그에 증분 반영

2. 차기 리팩토링 후보:
- `account_page.dart` 섹션 분리
- `journal_page.dart` 컨트롤러/필드 lifecycle 정리

3. 교차 트랙 우선순위:
- `docs/release_readiness.md` 13번(backup-provider health workflow vars/secrets + manual run) 차단 해소
4. 문서 유지:
- SSOT 문서(`docs/design_review.md`)와 리뷰 인덱스(`docs/review/README.md`) 링크 상태 동기화 유지
