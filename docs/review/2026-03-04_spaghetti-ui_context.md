# 스파게티 코드/UI 개선 맥락 노트 (2026-03-04)

## 왜 이 작업을 하는가
- 화면 파일이 비대해져 수정 시 영향 범위를 예측하기 어렵고, 결함 재발 가능성이 높다.
- UI와 비즈니스 로직이 섞여 테스트 작성/회귀 검증 비용이 커졌다.
- 디자인 규칙이 파일별로 분산되어 일관성 유지가 어렵다.

## 작업 규칙
- 승인 전 실행 금지, 체크리스트 순차 실행, 단계별 셀프체크 유지
- 기존 사용자 변경 파일은 덮어쓰지 않음
- 한 단계에서 한 가지 목표만 수행(병렬 리팩토링 금지)
- 근거 없는 리팩토링 금지(파일/라인 기준으로 변경 이유 명시)

## 디자인 규칙(선별 반영)
- 컬러는 팔레트 기반 Hex를 디자인 토큰으로 고정 사용
- 핵심 컬러 2개(메인/서브) + 무채색 중심으로 화면 톤 통일
- 컴포넌트 재사용 우선(중복 위젯/스타일 정의 금지)
- Flutter 코드베이스와 직접 연결되지 않는 도구별 규칙(Stitch/MCP/shadcn)은 참고로만 보관

## 현재 근거 지점(핫스팟)
- `lib/features/community/community_challenges_page.dart` (980 lines)
- `lib/features/timer/timer_page.dart` (3564 lines)
- `lib/features/journal/journal_page.dart` (1492 lines)
- `lib/features/account/account_page.dart` (2048 lines)

## 참고 자료
- 기존 변경 사항: 커뮤니티 Repository/Provider/모델 안정화 패치
- 신규 테스트: `test/features/community/*`
- Firebase 접근제어/인덱스 패치 반영본
