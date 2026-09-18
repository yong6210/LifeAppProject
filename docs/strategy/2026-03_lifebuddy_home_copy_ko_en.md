# LifeBuddy Home + LifeBuddy Copy Deck (KO/EN) (2026-03)

> 2026-09-18: 당시 기획 원문을 보존합니다. 현재 재기획 기준은 [제품 기획서](../product_features.md)와 [실행 계획](2026-09_lifebuddy_delivery_plan.md)입니다. 아래 범위·수치·화면 구성은 새 구현에 자동 적용하지 않습니다.

Status: Archived — 2026-09 재기획 이전 참고
Owner: Product / Design / Content
Last Updated: 2026-03-04
Related:
- `docs/strategy/2026-03_lifebuddy_routine_detailed_spec.md`
- `docs/strategy/2026-03_lifebuddy_routine_wireframe_text_spec.md`
- `docs/strategy/2026-03_lifebuddy_routine_master_strategy.md`

## 1) 목적
- `Home`/`LifeBuddy` 화면의 핵심 카피를 한국어/영어로 고정한다.
- 슬롯 ID 단위로 관리해 개발/디자인/로컬라이징 작업을 바로 연결한다.

## 2) 카피 원칙
1. 짧고 명확하게 (ko 22자 내외, en 45 chars 내외)
2. 비난/압박 금지, 제안형 문장 사용
3. 시간 앵커 단어 우선(`지금`, `오늘`, `다음`)
4. 라이프버디 톤은 행동 유도 중심으로 유지

## 3) 슬롯 매핑
Home:
1. `COPY_HOME_HERO`
2. `COPY_HOME_SUBHERO`
3. `COPY_HOME_CTA`
4. `COPY_HOME_EMPTY`
5. `COPY_HOME_ERROR`
6. `COPY_HOME_RECO_SUCCESS`
7. `COPY_HOME_RECO_CHALLENGE`
8. `COPY_HOME_RECO_RECOVERY`

LifeBuddy:
1. `COPY_LB_HEADER`
2. `COPY_LB_QUEST_TITLE`
3. `COPY_LB_QUEST_CTA`
4. `COPY_LB_QUEST_DONE`
5. `COPY_LB_FEEDBACK_DEPLETED`
6. `COPY_LB_FEEDBACK_LOW`
7. `COPY_LB_FEEDBACK_STEADY`
8. `COPY_LB_FEEDBACK_THRIVING`
9. `COPY_LB_FEEDBACK_RADIANT`
10. `COPY_LB_RECOVERY_SUGGESTION`

## 4) 최종 권장 카피 (A안)

### 4.1 Home
`COPY_HOME_HERO`
- ko: `오늘도 충분히 해낼 수 있어요`
- en: `You can do enough today`

`COPY_HOME_SUBHERO`
- ko: `라이프버디가 오늘의 1개 루틴을 골라뒀어요`
- en: `LifeBuddy picked one routine for today`

`COPY_HOME_CTA`
- ko: `오늘 루틴 시작`
- en: `Start today's routine`

`COPY_HOME_EMPTY`
- ko: `오늘 추천을 준비 중이에요. 가벼운 10분 루틴부터 시작해볼까요?`
- en: `Recommendations are loading. Start with a light 10-minute routine?`

`COPY_HOME_ERROR`
- ko: `추천을 불러오지 못했어요. 기본 루틴으로 바로 시작할 수 있어요.`
- en: `Couldn't load recommendations. You can start with a default routine now.`

`COPY_HOME_RECO_SUCCESS`
- ko: `가장 성공 확률이 높은 루틴`
- en: `Highest chance of success`

`COPY_HOME_RECO_CHALLENGE`
- ko: `오늘 조금 더 성장하는 루틴`
- en: `A routine to level up today`

`COPY_HOME_RECO_RECOVERY`
- ko: `부담을 낮춘 회복 루틴`
- en: `A lighter recovery routine`

### 4.2 LifeBuddy
`COPY_LB_HEADER`
- ko: `오늘의 루틴 코치, 라이프버디`
- en: `Your routine coach for today`

`COPY_LB_QUEST_TITLE`
- ko: `오늘의 1회 실행 퀘스트`
- en: `Today's one-session quest`

`COPY_LB_QUEST_CTA`
- ko: `지금 시작`
- en: `Start now`

`COPY_LB_QUEST_DONE`
- ko: `오늘 퀘스트 완료! 내일도 같은 리듬으로 가볼까요?`
- en: `Quest complete! Keep the same rhythm tomorrow?`

`COPY_LB_FEEDBACK_DEPLETED`
- ko: `괜찮아요. 오늘은 10분만 가볍게 시작해요.`
- en: `You're okay. Let's start light for 10 minutes.`

`COPY_LB_FEEDBACK_LOW`
- ko: `흐름을 다시 만들 시간이에요. 짧게 한 번 해봐요.`
- en: `Let's rebuild momentum with one short session.`

`COPY_LB_FEEDBACK_STEADY`
- ko: `좋은 페이스예요. 오늘 1회만 채우면 충분해요.`
- en: `Nice pace. One session is enough for today.`

`COPY_LB_FEEDBACK_THRIVING`
- ko: `좋아요. 오늘은 한 단계 더 도전해볼까요?`
- en: `Great. Ready for one level-up challenge today?`

`COPY_LB_FEEDBACK_RADIANT`
- ko: `완벽한 흐름이에요. 이 리듬을 내일까지 이어가요.`
- en: `Perfect flow. Let's carry this rhythm into tomorrow.`

`COPY_LB_RECOVERY_SUGGESTION`
- ko: `시간이 부족하면 10분 루틴으로 전환해도 좋아요.`
- en: `If time is tight, switch to a 10-minute routine.`

## 5) 대안 카피 (B안, A/B 테스트용)

### 5.1 Home
`COPY_HOME_HERO`
- ko: `오늘의 작은 실행이 내일을 바꿔요`
- en: `A small action today changes tomorrow`

`COPY_HOME_CTA`
- ko: `지금 10분 시작`
- en: `Start 10 minutes now`

`COPY_HOME_RECO_CHALLENGE`
- ko: `조금 어려운 도전 루틴`
- en: `A slightly harder challenge`

### 5.2 LifeBuddy
`COPY_LB_QUEST_TITLE`
- ko: `오늘 딱 1번만 실행해요`
- en: `Just one run today`

`COPY_LB_FEEDBACK_STEADY`
- ko: `안정적이에요. 지금 시작하면 리듬이 유지돼요.`
- en: `You're stable. Start now to keep the rhythm.`

## 6) 상태별 조합 규칙
Home Hero:
1. 기본: `COPY_HOME_HERO` + `COPY_HOME_SUBHERO`
2. Empty: `COPY_HOME_EMPTY`
3. Error: `COPY_HOME_ERROR`

LifeBuddy Feedback:
1. 상태 `depleted` -> `COPY_LB_FEEDBACK_DEPLETED`
2. 상태 `low` -> `COPY_LB_FEEDBACK_LOW`
3. 상태 `steady` -> `COPY_LB_FEEDBACK_STEADY`
4. 상태 `thriving` -> `COPY_LB_FEEDBACK_THRIVING`
5. 상태 `radiant` -> `COPY_LB_FEEDBACK_RADIANT`

## 7) 이벤트 연결 기준
1. `COPY_HOME_CTA` 노출/클릭 -> `home_primary_cta_clicked`
2. 추천 라벨(`SUCCESS/CHALLENGE/RECOVERY`) 클릭 -> `home_reco_card_clicked`
3. `COPY_LB_QUEST_CTA` 클릭 -> `lifebuddy_quest_clicked`
4. 상태 피드백 노출 -> `lifebuddy_feedback_seen`

## 8) 로컬라이징 적용 메모
권장 키 네이밍:
1. `home_lb_hero`
2. `home_lb_subhero`
3. `home_lb_cta`
4. `home_lb_empty`
5. `home_lb_error`
6. `lifebuddy_quest_title`
7. `lifebuddy_feedback_depleted`
8. `lifebuddy_feedback_low`
9. `lifebuddy_feedback_steady`
10. `lifebuddy_feedback_thriving`
11. `lifebuddy_feedback_radiant`

적용 순서:
1. A안 기본 적용
2. 2주 측정 후 B안 실험 여부 결정
