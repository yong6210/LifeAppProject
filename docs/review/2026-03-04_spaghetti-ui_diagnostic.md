# 스파게티 코드/UI 꼬임 진단 보고서 (체크리스트 2번)

## 스냅샷
- `lib/features/timer/timer_page.dart`: 3564 lines
- `lib/features/account/account_page.dart`: 2048 lines
- `lib/features/journal/journal_page.dart`: 1492 lines
- `lib/features/community/community_challenges_page.dart`: 980 lines

## 핵심 발견사항 (우선순위별)

### P0 (즉시 개선 필요)
1. `lib/features/timer/timer_page.dart:616`
   - 발견: `build()` 내부에서 `WidgetsBinding.instance.addPostFrameCallback`로 알림/리셋 부수효과 실행.
   - 영향: 리빌드마다 콜백이 누적 실행되어 예측 불가능한 중복 동작/성능 저하 위험.
   - 권고: `ref.listen`/state transition 감지로 이동하고, `build()`는 순수 렌더링만 담당.
2. `lib/features/community/community_challenges_page.dart:812`, `lib/features/community/community_challenges_page.dart:835`
   - 발견: `leave`, `updateProgress` 비동기 호출을 `await`/`try-catch` 없이 fire-and-forget으로 실행.
   - 영향: 실패 시 UI가 성공처럼 보이거나 예외가 누락될 수 있음.
   - 권고: 버튼 핸들러를 `async`로 전환하고 예외 메시지/중복 탭 방지 처리 추가.

### P1 (이번 리팩토링 사이클에서 처리 권장)
1. `lib/features/community/community_challenges_page.dart:91`, `lib/features/community/community_challenges_page.dart:120`, `lib/features/community/community_challenges_page.dart:716`
   - 발견: 페이지/시트/스토어/카드 액션/폼 상태가 단일 파일에 결합.
   - 영향: 작은 수정에도 영향 범위가 커지고 테스트 작성 난도가 높아짐.
   - 권고: `page`, `sheets`, `cards`, `actions` 단위 파일 분리.
2. `lib/features/timer/timer_page.dart:346`, `lib/features/timer/timer_page.dart:587`
   - 발견: `_TimerPageState`가 권한, 코치, 라우팅, 프리셋, 타이머 제어를 한 클래스/빌드에서 동시 처리.
   - 영향: 회귀 리스크 증가, 신규 기능 추가 시 충돌 빈도 상승.
   - 권고: `coach/permissions/sleep-sheet/control-bar` 영역을 feature widget + action handler로 분리.
3. `lib/features/account/account_page.dart:33`
   - 발견: `AccountPage` 상단 빌드에서 인증/구독/설정/백업/진단/삭제 흐름을 모두 조합.
   - 영향: 화면 상태 변화가 복잡하게 얽혀 디버깅 비용 증가.
   - 권고: 섹션 컨테이너 위젯과 메시지/사이드이펙트 핸들러 분리.
4. `lib/features/journal/journal_page.dart:354`
   - 발견: `_DatePickerField`가 `build()` 때마다 `TextEditingController`를 생성.
   - 영향: 불필요한 객체 생성과 상태 관리 모호성.
   - 권고: 컨트롤러 제거(읽기전용 텍스트/`InputDecorator`) 또는 `StatefulWidget`에서 lifecycle 관리.
5. `lib/features/account/account_page.dart:114`, `lib/features/account/account_page.dart:116`, `lib/features/timer/timer_page.dart:2598`
   - 발견: 화면별 하드코딩 색상 사용이 남아 있어 디자인 규칙(메인/서브 2색 중심)과 충돌.
   - 영향: 화면 간 톤 불일치, 디자인 유지보수 비용 증가.
   - 권고: 테마 토큰(색상 2개 + 무채색)으로 통합하고 직접 색상 참조 제거.

### P2 (후속 정리 권장)
1. `lib/features/community/community_challenges_page.dart:122`
   - 발견: Join 시트에서 `TextEditingController`를 지역 변수로 생성 후 dispose 명시가 없음.
   - 영향: 단발 시트라 치명적이진 않지만 lifecycle 책임이 불명확.
   - 권고: 시트를 별도 StatefulWidget으로 분리해 dispose를 명시.
2. `lib/features/community/community_challenges_page.dart:15`, `lib/features/community/community_challenges_page.dart:806`
   - 발견: 인증 필요 스낵바/액션 가드 로직이 여러 위치에 중복.
   - 영향: 메시지/예외 처리 정책 불일치 가능성.
   - 권고: 공통 액션 가드 유틸 또는 핸들러로 통합.
3. `lib/features/journal/journal_page.dart:362`, `lib/features/timer/timer_page.dart:92`
   - 발견: 일부 UI 텍스트가 로컬라이제이션 키 대신 하드코딩.
   - 영향: 번역 누락 및 문구 일관성 저하.
   - 권고: `l10n.tr(...)` 키로 이전.

## 1차 리팩토링 대상(다음 단계)
- 1순위: `community_challenges_page.dart`
- 분리 후보:
  - `community_challenges_page.dart` (페이지 셸)
  - `widgets/community_challenge_card.dart`
  - `widgets/community_join_sheet.dart`
  - `widgets/community_create_sheet.dart`
  - `community_challenge_actions.dart` (비동기 + 에러 처리)

## 리스크
- 파일 분리 과정에서 Riverpod provider 접근 범위가 달라질 수 있음
- 기존 SnackBar 메시지/타이밍이 바뀔 수 있어 UX 회귀 확인 필요
