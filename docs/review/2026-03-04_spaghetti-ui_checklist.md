# 스파게티 코드/UI 개선 체크리스트 (2026-03-04)

- [완료] 1. 사전 범위 확인 및 기존 사용자 변경 파일 보호 원칙 확정
- [완료] 2. 스파게티 코드/UI 꼬임 진단 보고서 작성(P0/P1/P2)
- [완료] 2-1. 문서 추가 내용 선별 정리(채택/제외/근거 반영)
- [완료] 3. 1차 리팩토링: Community 화면 책임 분리(UI/액션/시트 분해)
- [완료] 4. 2차 리팩토링: 대형 화면 1~2개 추가 분해(Timer/Journal/Account 중 우선순위 기반)
- [완료] 5. 정적분석/테스트 회귀 검증
- [완료] 6. 지금까지 전체 작업 문서화(변경 이력 + 근거 + 남은 리스크)
- [완료] 7. 최종 Self-Check + 전문가 검토 보고서(3단 구조)

## 4번 완료 반영
- `lib/features/timer/timer_page.dart`
  - `build()` 내부 `addPostFrameCallback` 제거
  - `ref.listenManual(timerControllerProvider)` 기반으로 announcer 호출/리셋 처리
  - 권한 타일/코치 카드 UI를 외부 위젯으로 위임
- 신규 분리 파일
  - `lib/features/timer/widgets/timer_permission_section.dart`
  - `lib/features/timer/widgets/timer_coach_card.dart`
- 검증
  - `flutter analyze lib/features/timer/timer_page.dart lib/features/timer/widgets/timer_coach_card.dart lib/features/timer/widgets/timer_permission_section.dart` 통과

## 다음 작업
- 스파게티/UI 트랙 종료. 다음 우선순위는 release readiness 잔여 항목:
  - `docs/release_readiness.md` 13번(backup-provider health workflow vars/secrets + manual run) 차단 해소

## 5번 완료 반영
- 정적분석 실행:
  - `flutter analyze lib/features/timer/timer_page.dart lib/features/timer/widgets/timer_coach_card.dart lib/features/timer/widgets/timer_permission_section.dart lib/features/community/community_challenges_page.dart lib/features/community/community_challenge_actions.dart lib/features/community/community_ui_helpers.dart test/features/timer/sleep_preset_summary_test.dart test/features/timer/sleep_analysis_card_test.dart test/features/timer/timer_page_workout_entry_test.dart test/features/timer/sleep_routine_planner_test.dart test/features/community/community_repository_test.dart test/features/community/community_challenge_model_test.dart test/providers/community_challenges_provider_test.dart test/services/timer_announcer_test.dart`
  - 결과: `No issues found!`
- 회귀 테스트 실행:
  - `flutter test test/features/timer/sleep_preset_summary_test.dart test/features/timer/sleep_analysis_card_test.dart test/features/timer/timer_page_workout_entry_test.dart test/features/timer/sleep_routine_planner_test.dart test/features/community/community_repository_test.dart test/features/community/community_challenge_model_test.dart test/providers/community_challenges_provider_test.dart test/services/timer_announcer_test.dart`
  - 결과: `All tests passed!` (총 37 tests)
- 검증 과정 보강:
  - 테스트 코드 lint(info) 5건 정리 (`prefer_const_constructors`, `unnecessary_import`, `unnecessary_const`)
  - 수정 파일:
    - `test/features/timer/sleep_analysis_card_test.dart`
    - `test/features/timer/sleep_routine_planner_test.dart`
    - `test/features/timer/timer_page_workout_entry_test.dart`

## 6번 완료 반영
- 통합 문서화:
  - `docs/review/2026-03-04_spaghetti-ui_update_log.md`
  - 포함 내용: 3~5단계 변경 이력, 실행 근거, 잔여 리스크, 후속 액션
- SSOT 링크 갱신:
  - `docs/review/README.md`의 스파게티 트랙 설명 보강
  - `docs/design_review.md`에 최신 리팩토링 증적 링크 추가

## 7번 완료 반영
- Self-Check + 전문가 리뷰 보고서 작성:
  - `docs/review/2026-03-04_spaghetti-ui_self-check-report.md`
- 즉시 수정 반영:
  - `lib/features/community/community_challenge_actions.dart`
    - 사용자 에러 노출 완화(원본 예외 문자열 직접 노출 제거)
  - `docs/review/2026-03-04_spaghetti-ui_update_log.md`
    - 단계 상태 문구 정합성 보정
- 검증:
  - `flutter analyze` (community 액션/페이지/카드 + 관련 테스트 파일) 통과
  - `flutter test` (community repository/model/provider) 통과
