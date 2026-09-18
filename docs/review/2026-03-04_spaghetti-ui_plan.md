# 스파게티 코드/UI 개선 계획서 (2026-03-04)

## 목표
- 커뮤니티/타이머/저널/계정 화면의 과도한 결합과 중복 UI 로직을 단계적으로 분리한다.
- 기능 회귀 없이 유지보수성, 테스트 가능성, UI 일관성을 높인다.

## 범위
- 1차 핵심 범위: `lib/features/community/community_challenges_page.dart`
- 2차 확장 범위: `lib/features/timer/timer_page.dart`, `lib/features/journal/journal_page.dart`, `lib/features/account/account_page.dart`
- 비범위: 위젯(iOS), 기존 사용자 변경 파일(`.gitignore`, widget 서비스, 저널 캘린더 테스트)의 임의 수정

## 설계 원칙
- 화면(`Page`)은 조합/라우팅만 담당하고, 액션/비동기/에러 처리 로직은 컨트롤러/헬퍼로 분리
- BottomSheet/Form/Card 단위를 파일로 분리해 의존성 방향을 단순화
- `build()` 내부 부수효과 제거(`postFrameCallback`/listener 오남용 금지)
- 비동기 액션은 반드시 `await` + 예외 처리 + `mounted` 가드 적용
- 디자인은 토큰 기반(컬러/간격/타이포)으로 통일, 하드코딩 색상 최소화
- 문서 추가 요구사항은 "채택/제외/근거"를 기록해 맥락 노트에 반영

## 실행 단계
1. 진단 보고서 작성(P0/P1/P2, 라인 근거 포함)
2. 커뮤니티 화면 1차 분리 리팩토링(생성/참여/카드 액션 분리)
3. 타이머/저널/계정 중 결합도가 큰 지점 1~2개 추가 리팩토링
4. 정적분석/테스트로 회귀 확인
5. 전체 변경 문서화 및 최종 품질 검수

## 완료 기준(DoD)
- 대형 파일의 책임 분리(핵심 화면 최소 1개 이상 실질 분해)
- 비동기 액션 누락/부수효과 패턴 제거
- `flutter analyze` 및 관련 테스트 통과
- 변경/근거/리스크/후속 작업이 문서에 남아 있음
