# 스파게티 코드/UI 최종 Self-Check + 전문가 리뷰 보고서

Status: Active  
Owner: Engineering  
Last Updated: 2026-03-07  
Related:
- `docs/review/2026-03-04_spaghetti-ui_checklist.md`
- `docs/review/2026-03-04_spaghetti-ui_update_log.md`
- `docs/review/2026-03-04_spaghetti-ui_diagnostic.md`

## 무엇을 발견했는가

1. 에러 메시지 노출 위험
- `lib/features/community/community_challenge_actions.dart`에서 실패 시 원본 에러 문자열을 그대로 사용자 Snackbar에 노출하고 있었다.
- 백엔드/권한 예외의 상세 문구가 UI에 그대로 표시될 수 있어 보안/UX 측면에서 부적절했다.

2. 문서 상태 문구 정합성 이슈
- `docs/review/2026-03-04_spaghetti-ui_update_log.md`의 상태 요약에
  "6단계 완료 예정" 문구가 남아 있어, 실제 체크리스트 상태(6 완료)와 표현이 불일치했다.

3. 구조적 잔여 리스크
- 타이머/계정/저널 대형 파일의 근본 분해는 일부만 완료되었고
  Account/Journal은 후속 리팩토링이 필요하다.

## 무엇을 수정했는가

1. 에러 노출 완화
- 수정 파일:
  - `lib/features/community/community_challenge_actions.dart`
- 변경 내용:
  - 사용자 메시지에는 원본 예외 텍스트 대신 `runtimeType` 기반 요약값을 노출
  - 상세 예외는 debug 로그(`assert + debugPrint`)로만 남기도록 조정

2. 문서 정합성 보정
- 수정 파일:
  - `docs/review/2026-03-04_spaghetti-ui_update_log.md`
- 변경 내용:
  - "6단계 완료 예정 반영" -> "6단계 완료 반영"으로 상태 문구 수정

3. 검증 실행
- 정적분석:
  - `flutter analyze lib/features/community/community_challenge_actions.dart lib/features/community/community_challenges_page.dart lib/features/community/widgets/community_challenge_card.dart test/features/community/community_repository_test.dart test/features/community/community_challenge_model_test.dart test/providers/community_challenges_provider_test.dart`
  - 결과: `No issues found!`
- 테스트:
  - `flutter test test/features/community/community_repository_test.dart test/features/community/community_challenge_model_test.dart test/providers/community_challenges_provider_test.dart`
  - 결과: `All tests passed!`

## 왜 그렇게 판단했는가

1. 보안/운영 관점
- 사용자에게 내부 예외 원문을 노출하면 구현 세부사항이 드러나고, 번역/가독성 측면에서도 일관성이 떨어진다.
- 사용자 노출 메시지는 축약하고, 상세 원인은 개발자 로그에서 확인하는 구조가 안전하다.

2. 문서 신뢰성 관점
- 체크리스트와 업데이트 로그의 상태가 다르면 이후 승인/검토 과정에서 의사결정 오류가 발생할 수 있다.
- 단계 상태 문구를 실제 완료 상태와 일치시켜 추적 가능성을 유지했다.

3. 맥락 규칙 준수 관점
- 순차 실행 원칙에 따라 7단계에서는 품질/리스크 검토와 수정 사항만 반영했다.
- 후속 대형 리팩토링(Account/Journal)은 별도 단계로 유지해 범위 확장을 방지했다.
