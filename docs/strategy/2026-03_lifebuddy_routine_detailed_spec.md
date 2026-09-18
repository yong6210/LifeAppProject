# LifeBuddy Routine Detailed Product Spec (2026-03)

> 2026-09-18: 당시 기획 원문을 보존합니다. 현재 재기획 기준은 [제품 기획서](../product_features.md)와 [실행 계획](2026-09_lifebuddy_delivery_plan.md)입니다. 아래 범위·수치·화면 구성은 새 구현에 자동 적용하지 않습니다.

Status: Archived — 2026-09 재기획 이전 참고
Owner: Product / Design / Engineering
Last Updated: 2026-03-04
Related:
- `docs/strategy/2026-03_lifebuddy_routine_master_strategy.md`
- `docs/strategy/2026-03_routine_planning_design_blueprint.md`
- `docs/strategy/2026-03_lifebuddy_routine_wireframe_text_spec.md`
- `docs/strategy/2026-03_lifebuddy_home_copy_ko_en.md`
- `docs/review/2026-03-04_us-mvp/01_mvp_scope_spec.md`
- `docs/review/2026-03-04_us-mvp/05_delivery_backlog.md`

## 1) 문서 목적
- 라이프버디+루틴 중심 Phase 1 MVP를 실제 설계/디자인/개발이 바로 실행 가능한 수준으로 고정한다.
- 본 문서는 화면 단위 명세, 상태 정의, 카피 톤, 이벤트 스키마를 단일 기준으로 제공한다.

## 2) 제품 목표와 성공 조건
제품 목표:
1. 사용자가 앱 진입 후 10초 안에 루틴을 시작하게 만든다.
2. 라이프버디 피드백으로 "하루 1회 실행" 습관을 만든다.
3. 루틴 완료 경험을 심리적 보상으로 연결해 재방문을 만든다.

성공 조건 (Phase 1):
1. Home -> Start CTA 전환율 >= 45%
2. Start -> Complete 완료율 >= 60%
3. D7 유지율 >= 20%
4. 추천 수락률 >= 35%

## 3) 타깃/사용 맥락
Primary Persona:
- 학생 감각의 직장인
- 하루 10~40분 단위로 자기계발/운동 루틴을 하려는 사용자

핵심 사용 맥락:
1. 출근 전 20분 집중
2. 점심 10~15분 리셋
3. 퇴근 후 20~30분 운동

## 4) 범위 정의 (Phase 1 기준)
포함:
1. 라이프버디 코어 루프(제안 -> 실행 -> 피드백)
2. 공부/헬스 루틴 추천 + 실행
3. 주간 진행률/회고 요약
4. 기본 보상(연속일, 완료 배지형 피드백)

제외:
1. 자전거 지도/경로 추천 (Phase 2)
2. 실시간 위치/경로 이탈 처리 (Phase 3)
3. 의료 판단/치료성 문구

## 5) 정보 구조(IA)와 네비게이션
탭 구조:
1. Home
2. LifeBuddy
3. Routine
4. Progress
5. Account

주요 이동 규칙:
1. Home의 Primary CTA는 항상 Session Runner로 이동
2. Routine에서 추천 카드 선택 시 Session Runner로 이동
3. Session 완료 후 결과 화면을 거쳐 Home으로 복귀

## 6) 화면별 상세 명세

### 6.1 Home
목적:
- "오늘 해야 할 1개 행동"을 즉시 제시하고 시작 전환을 만든다.

필수 컴포넌트:
1. `H-01` LifeBuddy 상태 헤더
  - 요소: 기분 상태, 오늘 포인트, 한 줄 피드백
2. `H-02` Today Routine 카드(최대 3개)
  - 카드 유형: 성공형/도전형/회복형
3. `H-03` Primary CTA 버튼
  - 라벨: `오늘 루틴 시작`
4. `H-04` 연속일/주간 진행률 미니 타일

상태:
1. Loading: 스켈레톤 카드 3개 + CTA 비활성
2. Ready: 추천 카드 노출 + CTA 활성
3. Empty: "오늘 추천을 준비 중이에요" + 기본 루틴 CTA
4. Error: 재시도 버튼 + fallback 기본 루틴

인터랙션:
1. 카드 탭 -> 해당 루틴 사전설정으로 Session Runner 이동
2. Primary CTA -> 카드 1순위 추천으로 즉시 시작

카피 톤:
1. 짧고 명령형보다 제안형
2. 실패 유도/죄책감 문구 금지

이벤트:
1. `home_viewed`
2. `home_reco_card_clicked`
3. `home_primary_cta_clicked`
4. `home_fallback_started`

### 6.2 LifeBuddy
목적:
- 실행 동기와 성장을 가시화한다.

필수 컴포넌트:
1. `L-01` 오늘 퀘스트 카드
2. `L-02` 성장 지표 카드(레벨/연속일/완료횟수)
3. `L-03` 최근 피드백 타임라인
4. `L-04` 톤 설정(차분/단호/유쾌)

상태:
1. Quest 미완료: "오늘의 1회 실행" 강조
2. Quest 완료: 완료 배지 + 내일 제안 예약
3. Streak 갱신: 강조 애니메이션 1회

인터랙션:
1. 퀘스트 카드 CTA -> 추천 루틴 시작
2. 톤 설정 변경 -> 즉시 이후 카피에 반영

이벤트:
1. `lifebuddy_viewed`
2. `lifebuddy_quest_clicked`
3. `lifebuddy_tone_changed`
4. `lifebuddy_feedback_opened`

### 6.3 Routine Recommend
목적:
- 사용자 조건에 맞는 루틴을 선택하게 만든다.

필수 컴포넌트:
1. `R-01` 카테고리 탭 (Study / Workout / Cycling)
  - Phase 1에서 Cycling 탭은 `coming soon` 상태
2. `R-02` 필터 (시간, 강도, 목적)
3. `R-03` 추천 카드 리스트
4. `R-04` 정렬 토글(추천순/짧은순)

상태:
1. Study/Workout: 추천 카드 정상 노출
2. Cycling: 보조 기능 안내 + 알림 신청 버튼
3. 결과 없음: 필터 완화 제안 버튼

추천 카드 필드:
1. 루틴명
2. 예상 소요 시간
3. 난이도
4. 성공확률(텍스트 레이블)
5. 시작 CTA

이벤트:
1. `routine_tab_changed`
2. `routine_filter_applied`
3. `routine_card_clicked`
4. `routine_started_from_recommend`

### 6.4 Session Runner
목적:
- 세션 완주율을 극대화한다.

필수 컴포넌트:
1. `S-01` 현재 단계명 + 남은 시간
2. `S-02` 단계 진행 바
3. `S-03` 컨트롤 (일시정지/재개/종료)
4. `S-04` 다음 단계 안내

상태:
1. Running
2. Paused
3. Completed
4. Abandoned

종료 분기:
1. Completed -> 결과 화면 + 라이프버디 피드백
2. Abandoned -> 이유 선택(시간 부족/피로/방해) + 짧은 대체 루틴 제안

이벤트:
1. `session_started`
2. `session_paused`
3. `session_resumed`
4. `session_completed`
5. `session_abandoned`
6. `session_abandon_reason_selected`

### 6.5 Progress
목적:
- "내가 나아지고 있다"는 증거를 보여준다.

필수 컴포넌트:
1. `P-01` 주간 완료율 카드
2. `P-02` 루틴 카테고리별 성공률
3. `P-03` 추천 수락/거절 비율
4. `P-04` 주간 회고 카드

상태:
1. 데이터 충분: 주간 차트 노출
2. 데이터 부족: 3일 이상 실행 유도 안내

이벤트:
1. `progress_viewed`
2. `progress_weekly_review_opened`

### 6.6 Account
목적:
- 개인화/권한/데이터 통제를 명확히 제공한다.

필수 컴포넌트:
1. `A-01` 개인화 설정
2. `A-02` 권한 상태
3. `A-03` 데이터 관리(내보내기/삭제)
4. `A-04` Premium 진입

이벤트:
1. `account_viewed`
2. `permission_entry_clicked`
3. `data_delete_requested`
4. `premium_entry_clicked`

## 7) 라이프버디 상태 시스템
상태 단계:
1. `depleted`
2. `low`
3. `steady`
4. `thriving`
5. `radiant`

상태 변화 규칙 (v1):
1. 완료 1회: +1 단계 (최대 `radiant`)
2. 2일 연속 미실행: -1 단계 (최소 `depleted`)
3. 하루 최대 상승 1단계 제한

피드백 강도:
1. `depleted/low`: 부담 완화 문구
2. `steady`: 실행 유지 문구
3. `thriving/radiant`: 성취 강화 문구

## 8) 추천 규칙 엔진 상세 (v1)
입력:
1. `completion_rate_7d`
2. `best_time_slot`
3. `avg_session_duration`
4. `goal_type`
5. `last_abandon_reason`

출력:
1. `recommended_routines[]` (최대 3개)
2. `confidence_label` (`high` / `medium` / `recovery`)
3. `fallback_routine`

선정 로직:
1. 성공률 높은 시간대 우선
2. 직전 이탈 원인 반영 (시간 부족이면 짧은 루틴 우선)
3. 같은 유형 연속 3회 이상이면 대체 유형 1개 강제 포함

## 9) 디자인 시스템 상세 규칙
브랜드 컬러:
1. Main `#3D5A80`
2. Sub `#E0FBFC`
3. 기타 Neutral만 사용

색상 사용:
1. Main: CTA, 활성 탭, 핵심 아이콘
2. Sub: 카드 배경, 정보 구역 강조
3. 본문 텍스트는 Neutral(Gray 700~900)

금지:
1. 제3 브랜드 컬러 추가
2. Main을 넓은 배경에 과도 사용
3. 의미 없는 그라데이션 남발

모션:
1. 완료/성장 피드백: 300~500ms
2. 페이지 진입: 200~300ms
3. 무의미한 반복 애니메이션 금지

## 10) 카피/톤 가이드
톤 원칙:
1. 짧고 명확
2. 판단/비난 없음
3. 행동 제안 중심

금지 문구:
1. "왜 또 실패했나요?"
2. "오늘도 못했네요"

권장 문구:
1. "지금 10분 루틴으로 가볍게 시작해볼까요?"
2. "좋아요. 내일은 더 짧게 시작해도 충분해요."

## 11) 이벤트 스키마 (필수)
공통 속성:
1. `user_id`
2. `timestamp`
3. `screen_id`
4. `lifebuddy_state`
5. `routine_type`
6. `entry_point`

핵심 이벤트:
1. `home_primary_cta_clicked`
2. `routine_started`
3. `routine_completed`
4. `routine_abandoned`
5. `lifebuddy_feedback_seen`
6. `weekly_review_seen`
7. `premium_entry_clicked`

## 12) 실패/예외 처리 명세
네트워크 오류:
1. 추천 로드 실패 시 fallback 루틴 제공
2. 재시도 버튼 + 마지막 로컬 추천 노출

데이터 부족:
1. 3회 미만 사용자에게는 규칙 기반 기본 추천 사용

세션 중 앱 이탈:
1. 복귀 시 "이어하기" 우선 노출
2. 30분 이상 경과 시 종료/재시작 선택 제공

## 13) 접근성/로컬라이징 기준
접근성:
1. 버튼 최소 터치 영역 44x44 이상
2. 색상 대비 WCAG AA 준수
3. 스크린리더 라벨 필수

로컬라이징:
1. 하드코딩 문자열 금지
2. 한국어/영어 동시 관리
3. 카피 톤 일관성 유지

## 14) Premium 연계 명세
노출 규칙:
1. 무료 코어 루프를 방해하지 않는 위치에 노출
2. 완료 경험 이후 진입점 우선

노출 위치:
1. Progress 심화 인사이트 잠금 카드
2. LifeBuddy 확장 테마 잠금 카드

## 15) 릴리즈 체크리스트 (기획 관점)
1. Home CTA 경로가 단일하고 명확한가
2. 라이프버디 피드백이 모든 상태에서 제공되는가
3. 추천 실패 시 fallback이 존재하는가
4. 이벤트 계측 누락이 없는가
5. 색상 2개 정책 위반 화면이 없는가
6. Cycling이 Phase 1에서 과노출되지 않는가

## 16) Phase 2 준비 요구사항 (보조)
1. 자전거 추천 API 입력/출력 계약 확정
2. 지도 미리보기 UX 명세
3. 위치 권한 안내/거절 대체 플로우 문서화

## 17) 부록: Stitch 입력용 영문 프롬프트 (상세)
```text
Design a premium mobile app UI for a LifeBuddy-first routine coach.

Brand color constraints:
- Primary: #3D5A80
- Secondary: #E0FBFC
- Use grayscale only for all remaining UI elements.
- Do not introduce any additional brand colors.

Target persona:
- Office workers with student-like self-improvement habits
- Need quick 10-40 minute routines across study and workout

Design the following screens:
1) Home: LifeBuddy status header, 1 primary CTA, 3 recommended routine cards
2) LifeBuddy: daily quest, growth metrics, feedback timeline
3) Routine Recommend: tabs (Study/Workout/Cycling), filters, recommendation list
4) Session Runner: current step, timer, progress, pause/resume/end
5) Progress: weekly completion, acceptance ratio, weekly review card

UX requirements:
- One strong primary CTA per screen
- Fast readability and low cognitive load
- Friendly and non-judgmental tone
- Mobile-first layout for both iOS and Android
```
