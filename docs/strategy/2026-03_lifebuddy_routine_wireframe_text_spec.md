# LifeBuddy Routine Wireframe Text Spec (2026-03)

> 2026-09-18: 당시 기획 원문을 보존합니다. 현재 재기획 기준은 [제품 기획서](../product_features.md)와 [실행 계획](2026-09_lifebuddy_delivery_plan.md)입니다. 아래 범위·수치·화면 구성은 새 구현에 자동 적용하지 않습니다.

Status: Archived — 2026-09 재기획 이전 참고
Owner: Product / Design
Last Updated: 2026-03-04
Related:
- `docs/strategy/2026-03_lifebuddy_routine_detailed_spec.md`
- `docs/strategy/2026-03_lifebuddy_routine_master_strategy.md`
- `docs/strategy/2026-03_routine_planning_design_blueprint.md`
- `docs/strategy/2026-03_lifebuddy_home_copy_ko_en.md`

## 1) 문서 목적
- 화면별 와이어프레임을 텍스트만으로 일관되게 재현할 수 있도록 구조를 고정한다.
- 개발/디자인/기획이 같은 블록 ID를 사용해 커뮤니케이션하도록 기준을 맞춘다.

## 2) 공통 캔버스 기준
기준 디바이스:
1. iPhone 13/14 기준 프레임: `390 x 844`
2. Android 기준 프레임: `360 x 800`

Safe area:
1. 상단 여백 포함 시작
2. 하단 탭바/제스처 영역 분리

레이아웃 규칙:
1. 좌우 기본 패딩: `16`
2. 섹션 간 기본 간격: `16`
3. 카드 내부 패딩: `16`
4. 미세 간격: `8`
5. CTA 버튼 최소 높이: `52`

색상 규칙:
1. Primary: `#3D5A80`
2. Secondary: `#E0FBFC`
3. 나머지 Neutral

## 3) Home Wireframe
Screen ID: `HOME_V1`

세로 구조(상 -> 하):
1. `H-W-01` App Bar (높이 56)
2. `H-W-02` LifeBuddy 상태 헤더 카드 (높이 120)
3. `H-W-03` 추천 카드 캐러셀/리스트 영역 (카드 3개, 각 132)
4. `H-W-04` 미니 지표 타일 행 (높이 84)
5. `H-W-05` Primary CTA 고정 버튼 (높이 52)
6. `H-W-06` 하단 여백/탭바

블록 상세:
`H-W-02` LifeBuddy 상태 헤더
- 좌측: 아바타/상태 아이콘(56)
- 중앙: 오늘 메시지 2줄
- 우측: 점수/연속일 배지

`H-W-03` 추천 카드
- 카드당: 제목, 소요시간, 난이도, 태그, 시작 버튼
- 카드 순서: 성공형 -> 도전형 -> 회복형

상태별 레이아웃:
1. Loading: `H-W-02~04` 스켈레톤
2. Empty: `H-W-03`을 안내 카드 1개로 대체
3. Error: `H-W-03` 상단에 인라인 에러 + 재시도 버튼

## 4) LifeBuddy Wireframe
Screen ID: `LIFEBUDDY_V1`

세로 구조:
1. `L-W-01` 상단 상태 요약 카드 (높이 140)
2. `L-W-02` 오늘 퀘스트 카드 (높이 132)
3. `L-W-03` 성장 지표 3열 타일 (높이 96)
4. `L-W-04` 피드백 타임라인 리스트 (가변)
5. `L-W-05` 톤 설정 세그먼트 (높이 48)

블록 상세:
`L-W-01`
- 상태명(`depleted~radiant`)
- 한 줄 메시지
- 오늘 목표 진행 바

`L-W-02`
- 퀘스트 타이틀
- 완료 조건
- CTA: `지금 시작`

`L-W-04`
- 최근 5개 로그
- 각 로그: 시간, 행동, 피드백 문구

상태 분기:
1. Quest 완료 시 `L-W-02` CTA 비활성 + 완료 배지
2. Streak 갱신 시 `L-W-03` 강조 상태

## 5) Routine Recommend Wireframe
Screen ID: `ROUTINE_RECO_V1`

세로 구조:
1. `R-W-01` 카테고리 탭 바 (높이 44)
2. `R-W-02` 필터 행 (높이 44)
3. `R-W-03` 정렬/결과수 행 (높이 32)
4. `R-W-04` 추천 카드 리스트 (가변)

카드 구조(`R-W-04-CARD`):
1. 제목 + 태그
2. 메타행(시간/난이도/성공확률)
3. 설명 1~2줄
4. CTA: `이 루틴 시작`

Cycling 탭(Phase 1):
1. 리스트 대신 `R-W-04-SOON` 안내 카드 노출
2. CTA: `업데이트 알림 받기`

결과 없음 상태:
1. `R-W-04-EMPTY` 안내 문구
2. CTA: `필터 완화하기`

## 6) Session Runner Wireframe
Screen ID: `SESSION_RUNNER_V1`

세로 구조:
1. `S-W-01` 상단 진행 요약 (현재 단계/총 단계)
2. `S-W-02` 대형 타이머 영역 (높이 220)
3. `S-W-03` 단계 진행 바 (높이 12)
4. `S-W-04` 다음 단계 안내 카드 (높이 88)
5. `S-W-05` 컨트롤 버튼 3개 (일시정지/완료/종료)

컨트롤 배치:
1. 좌: Secondary (`일시정지`)
2. 중: Primary (`완료`)
3. 우: Text/Button (`종료`)

종료 모달:
1. 사유 선택 칩 3개
2. CTA1: `짧은 루틴으로 전환`
3. CTA2: `세션 종료`

완료 화면(오버레이):
1. 결과 점수
2. 라이프버디 피드백
3. CTA: `홈으로`

## 7) Progress Wireframe
Screen ID: `PROGRESS_V1`

세로 구조:
1. `P-W-01` 주간 요약 헤더 (높이 96)
2. `P-W-02` 주간 완료율 차트 카드 (높이 220)
3. `P-W-03` 카테고리별 성공률 카드 (높이 160)
4. `P-W-04` 추천 수락/거절 카드 (높이 120)
5. `P-W-05` 주간 회고 카드 (높이 140)

데이터 부족 상태:
1. `P-W-02~04` 축소
2. `P-W-EMPTY` 실행 유도 카드 표시

## 8) Account Wireframe
Screen ID: `ACCOUNT_V1`

세로 구조:
1. `A-W-01` 프로필 요약 (높이 88)
2. `A-W-02` 개인화 설정 섹션
3. `A-W-03` 권한 상태 섹션
4. `A-W-04` 데이터 관리 섹션
5. `A-W-05` Premium 진입 카드

섹션 규칙:
1. 섹션 제목과 항목 간격 `12`
2. 리스트 행 높이 `52`
3. 파괴적 액션(삭제)은 최하단 분리

## 9) 하단 탭바 규칙
구성:
1. Home
2. LifeBuddy
3. Routine
4. Progress
5. Account

활성 스타일:
1. 아이콘/라벨 Primary
2. 비활성은 Neutral Gray

## 10) 반응형 규칙 (모바일)
작은 화면(`<=360w`):
1. 카드 내부 패딩 16 -> 12
2. 헤더 텍스트 2줄 제한
3. 타일 3열 -> 2열 우선 전환

큰 화면(`>=412w`):
1. 카드 최대 폭 제한(가독성 유지)
2. 텍스트 줄 길이 28~34자 목표

## 11) 접근성 와이어프레임 체크
1. 터치 타겟 최소 44x44
2. 텍스트 대비 AA 이상
3. 아이콘 단독 버튼은 라벨 제공
4. 진행 바에는 텍스트 값 동시 표기

## 12) 상태 오버레이 표준
Loading:
1. 블록 위치 유지
2. 스켈레톤으로 치환

Empty:
1. 원인 한 줄 + 대안 CTA 한 개

Error:
1. 상황 요약 한 줄 + 재시도 CTA
2. 심각 오류 시 fallback 루틴 CTA 동시 제공

## 13) 카피 슬롯 가이드
슬롯 ID:
1. `COPY_HOME_HERO`
2. `COPY_HOME_CTA`
3. `COPY_LB_FEEDBACK`
4. `COPY_RECO_EMPTY`
5. `COPY_SESSION_COMPLETE`
6. `COPY_PROGRESS_REVIEW`

규칙:
1. 한 문장 22자 내외(ko 기준)
2. 비난형 문장 금지
3. "지금/오늘/다음" 시간 앵커 단어 우선

## 14) 이벤트 매핑 (와이어프레임 블록 기준)
1. `H-W-05` 클릭 -> `home_primary_cta_clicked`
2. `H-W-03-CARD` 클릭 -> `home_reco_card_clicked`
3. `L-W-02` 클릭 -> `lifebuddy_quest_clicked`
4. `R-W-04-CARD` 클릭 -> `routine_card_clicked`
5. `S-W-05` 완료 -> `session_completed`
6. `P-W-05` 클릭 -> `progress_weekly_review_opened`

## 15) 인수인계 형식
디자인/개발 전달 단위:
1. Screen ID
2. Block ID
3. 상태(Loading/Ready/Empty/Error)
4. 카피 슬롯 ID
5. 이벤트 키

예시:
- `HOME_V1 / H-W-05 / Ready / COPY_HOME_CTA / home_primary_cta_clicked`

## 16) Phase 2 예비 슬롯 (보조)
`ROUTINE_RECO_V2`에서만 활성:
1. Cycling route preview card
2. route difficulty summary row
3. non-realtime map thumbnail

Phase 1에서는 화면에 노출하지 않는다.
