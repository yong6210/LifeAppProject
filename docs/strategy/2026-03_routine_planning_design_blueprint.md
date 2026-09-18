# Routine Planning + Design Blueprint (2026-03)

> 2026-09-18: 당시 기획 원문을 보존합니다. 현재 재기획 기준은 [제품 기획서](../product_features.md)와 [실행 계획](2026-09_lifebuddy_delivery_plan.md)입니다. 아래 범위·수치·화면 구성은 새 구현에 자동 적용하지 않습니다.

Status: Archived — 2026-09 재기획 이전 참고
Owner: Product / Design
Last Updated: 2026-03-04
Related:
- `docs/strategy/2026-03_product_design_direction.md`
- `docs/strategy/2026-03_lifebuddy_routine_master_strategy.md`
- `docs/strategy/2026-03_lifebuddy_routine_detailed_spec.md`
- `docs/strategy/2026-03_lifebuddy_routine_wireframe_text_spec.md`
- `docs/strategy/2026-03_lifebuddy_home_copy_ko_en.md`
- `docs/product_features.md`
- `docs/review/2026-03-04_us-mvp/01_mvp_scope_spec.md`
- `docs/design_review.md`

## 1) 이번 트랙 목표
- 이번 트랙은 구현이 아니라 기획/디자인 확정만 수행한다.
- "일상에 스며드는 루틴 코치"를 기준으로 MVP 우선순위, 화면 구조, 디자인 규칙을 고정한다.
- 이후 개발은 이 문서의 범위/완료조건을 기준으로 진행한다.

## 2) 제품 컨셉 요약
- 핵심 가치: 사용자가 오늘 바로 실행할 "다음 루틴"을 빠르게 선택하고 완료하게 만든다.
- 초기 핵심 타깃: 학생 감각을 가진 직장인(학습/업무 병행 사용자)
- 주 콘텐츠 우선순위:
  1. 캐릭터/라이프버디 성장 루프
  2. 루틴 추천 + 실행
  3. 자전거 추천(보조 콘텐츠)
- 대상 시나리오:
  - 공부 루틴 실행
  - 헬스 부위/목표 기반 추천
  - 자전거 강도 기반 경로 추천(단계적으로 확장)

## 3) MVP 우선순위 (기획 확정)

### Priority A (출시 첫 단계)
- 라이프버디 코어 루프(일일 체크/퀘스트/성장 피드백)
- 공부 루틴 추천 + 실행
- 헬스 부위별 루틴 추천 + 실행
- 홈에서 "다음 액션" 1탭 시작 UX

### Priority B (출시 다음 단계)
- 자전거 경로 추천(실시간 추적 없음, 보조 기능)
- 입력: 강도(1~5), 목표 시간, 출발 지점
- 출력: 추천 경로 2~3개 + 거리/예상시간/난이도

### Priority C (고난도 단계)
- 자전거 실시간 경로 표시
- 경로 이탈 감지/재안내

## 4) 화면 구조 (IA)
- Home
  - 라이프버디 상태/오늘의 성장 피드백
  - 오늘의 추천 루틴 카드
  - 연속일/완료율 요약
  - 바로 시작 CTA 1개
- Life Buddy
  - 퀘스트/보상/성장 상태
  - 오늘의 실행 제안
- Routine Recommend
  - 공부/헬스/자전거 탭
  - 사용자 입력(목표, 강도, 시간) 폼
  - 추천 카드 리스트
- Session Runner
  - 현재 단계, 남은 시간, 다음 단계
  - 일시정지/종료 액션
- Progress
  - 일/주 단위 완료율
  - 추천 수락/거절 기록
- Account
  - 개인화 설정
  - 권한/데이터 정책/삭제 진입점

## 5) 디자인 방향 (경쟁력 기준)
- 톤 앤 매너: "깔끔 + 성능감 + 신뢰감"
- 기준 제품 감성: 토스/노션처럼 군더더기 없는 정보 밀도
- 화면 원칙:
  - 1화면 1개 Primary CTA
  - 카드/타이포 계층 명확화
  - 장식보다 실행 속도 우선

## 6) 컬러 정책 (강제 규칙)
- 색상 선택은 직접 고르지 않고 [Coolors](https://coolors.co/) 자동 생성 팔레트에서 선택한다.
- 확정 팔레트 출처: [3D5A80-98C1D9-E0FBFC-EE6C4D-293241](https://coolors.co/3d5a80-98c1d9-e0fbfc-ee6c4d-293241)
- 브랜드 색상은 정확히 2개만 사용한다.
  - Primary(강조): `#3D5A80`
  - Secondary(배경/보조): `#E0FBFC`
- 나머지 색은 흰색/검은색/회색 계열만 사용한다.
- 선택한 Hex는 절대 임의 수정하지 않는다.

### 진한 메인색 사용 가이드
- Primary(`#3D5A80`)는 전체 화면 면적의 10~15% 이내로 제한한다.
- 큰 배경은 흰색/회색을 기본으로 하고, Secondary(`#E0FBFC`)만 보조 배경에 사용한다.
- 본문 텍스트는 검정/회색 중심으로 사용하고, Primary 텍스트 남용을 금지한다.
- 핵심 버튼/활성 상태/중요 아이콘에만 Primary를 사용한다.

### 팔레트 확정 절차
1. Coolors 자동 생성으로 후보 3세트 생성
2. 각 후보에서 Primary 1개, Secondary 1개만 선택
3. 가독성(텍스트/버튼/배경) 확인 후 1세트 확정
4. 확정 Hex를 디자인 토큰 문서/코드에 동일 반영

## 7) UI 생성 툴 운영 규칙 (Stitch 포함)
- Stitch 사용 시 Hex 코드를 정확히 그대로 입력한다.
- 요구사항은 영문으로 구체적으로 입력한다.
- Figma MCP 직접 편집은 기본 금지(맥락 분산/비용 증가 방지).
- Flutter 앱 기준 최종 구현은 재사용 가능한 위젯/토큰 체계로 고정한다.

### Stitch 영문 프롬프트 템플릿
```text
Design a premium mobile routine coaching app screen set.
Use only two brand colors from this palette:
- Primary: {PRIMARY_HEX}
- Secondary: {SECONDARY_HEX}
Use only grayscale for all other UI elements.

Create clean, market-competitive layouts for:
1) Home with one clear primary CTA ("Start today's routine")
2) Routine recommendation screen (Study / Workout / Cycling)
3) Session runner screen with timer and step progression

Style direction:
- Minimal, high-end, trustful
- Clear hierarchy, generous spacing
- No decorative clutter
- Mobile-first (iPhone + Android)
```

## 8) 디자인 시스템 최소 규칙
- Spacing scale: `4 / 8 / 12 / 16 / 24 / 32`
- Radius scale: `8 / 12 / 16 / 24`
- Type hierarchy:
  - Hero
  - Section Title
  - Body
  - Caption
- 컴포넌트 우선순위:
  - Primary Button
  - Routine Card
  - Recommendation Card
  - Progress Metric Tile

## 9) 기획 검증 지표 (디자인/제품 공통)
- 홈 진입 대비 루틴 시작률
- 시작 대비 완료율
- 추천 수락률
- D1 / D7 유지율

## 10) 이번 트랙 완료 조건
- MVP 우선순위(A/B/C)가 확정되어 문서 충돌이 없다.
- 화면 IA와 핵심 사용자 플로우가 정의되어 있다.
- 2색 정책과 Stitch 입력 규칙이 문서로 고정되어 있다.
- 다음 단계(개발)가 참고할 단일 기준 문서가 존재한다.

## 11) 즉시 결정이 필요한 항목
1. [확정] Coolors 최종 Hex 2개: `#3D5A80` / `#E0FBFC`
2. [확정] 초기 타깃: 학생 감각의 직장인
3. [확정] 출시 첫 단계 자전거 기능 포함 여부: `B(비포함, 보조 기능으로 후순위 배치)`
