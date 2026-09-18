Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization Platform Follow-ups Plan

## 목적

모바일 visual QA 이후 남은 platform/runtime follow-up 2건을
좁은 범위로 해결하기 위한 실행 계획입니다.

## 목표

1. iOS simulator launch blocker를 해소해 first frame까지 진입시킨다.
2. Android `HealthPlugin` host activity compatibility issue를 정리한다.

## 순서

1. iOS launch blocker 원인 확인
2. iOS `FBLPromises.framework` 누락 수정
3. iOS simulator launch gate 재검증
4. Android `HealthPlugin` host activity 요구사항 확인
5. Android host activity compatibility 수정
6. Android runtime sanity 재검증
7. findings/status/checklist 문서 동기화
8. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 완료 기준

- iOS simulator에서 `xcrun simctl launch` 후 즉시 종료되지 않는다.
- Android에서 `MainActivity cannot be cast to androidx.activity.ComponentActivity` 로그가 사라진다.
- 관련 review/status 문서가 최신 결과와 일치한다.

