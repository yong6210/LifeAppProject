# 서버측 보상 검증 맥락 노트 (2026-03-04)

Status: Active
Owner: Engineering
Last Updated: 2026-03-04
Related:
- `docs/community_challenges.md`
- `docs/review/2026-03-04_server-reward-validation_plan.md`
- `firebase/functions/src/index.ts`
- `firebase/firestore.rules`

## 배경
- `docs/community_challenges.md` 기준, 남은 1순위 백로그는 서버측 보상 검증이다.
- 현재 커뮤니티 보상은 클라이언트 로컬 저장소 중심이라 조작/중복 지급/경합 업데이트 리스크가 있다.
- 목표는 "클라이언트는 의도(intent)만 보내고, 서버가 최종 상태를 확정"하는 구조로 전환하는 것이다.

## 현재 구현 인벤토리

### 1) 클라이언트 로컬 보상 경로
- `lib/services/engagement/engagement_store.dart`
  - `completeDailyQuest()`: 일일 완료 처리(+15 코인, 45일마다 루틴 부스트 패스 +1)
  - `spendCoins()`: 코인 차감
  - `consumeRoutineBoostPass()`: 루틴 부스트 패스 차감
- `lib/services/engagement/reward_store.dart`
  - `unlockMusicPack()`: 보상 상점 음악팩 언락 상태 저장
  - `activateRoutineBoostForDays(7)`: 루틴 부스트 활성 시간 저장
- `lib/features/community/widgets/community_engagement_card.dart`
  - UI에서 위 로컬 스토어 메서드를 직접 호출한다.

### 2) 서버 함수 경로(현행)
- `firebase/functions/src/index.ts`
  - `claimDailyQuest`: `users/{uid}/decor_inventory/state`에 코인 지급(현재 +20)
  - `unlockDecorItem`: 장식 언락 + 코인 차감
- 위 경로는 Life Buddy/Decor 도메인 중심이며, 커뮤니티 보상 정책(+15, 45일 패스)과 직접 일치하지 않는다.

### 3) Firestore Rules 경로(현행)
- `firebase/firestore.rules`
  - `/users/{userId}`에 대해 "본인 read/write 허용"이 넓게 열려 있어 하위 문서 직접 쓰기 차단 경계가 약하다.
  - `/challenges/{challengeId}`는 멤버/오너 업데이트를 허용하지만, 보상 확정 권한이 서버 전용으로 분리되어 있지 않다.

## 확인된 갭
1. 커뮤니티 보상의 SoT(Source of Truth)가 서버가 아니라 로컬 저장소다.
2. 중복 호출 방지를 위한 멱등성 키 저장 경로가 없다.
3. 정책 상수가 도메인별로 불일치한다.
   - 커뮤니티 정책 문서: 일일 +15
   - 기존 함수(`claimDailyQuest`): +20
4. 네이밍 하위호환 필드(`premiumWeekPasses`, `reward_premium_until`)가 남아 있어 서버 스키마 표준화가 필요하다.

## 주요 위협 시나리오
- 동일 요청 반복 전송(네트워크 재시도/더블탭)으로 중복 지급 발생
- 클라이언트에서 코인/패스/활성 시간 필드를 임의 조작
- 오래된 상태 기준 갱신으로 역순 반영(Last-write-wins 부작용)
- Rules 허점을 통한 직접 문서 쓰기 우회

## 고정 규칙
- 커뮤니티 보상 entitlement는 앱 Premium entitlement와 절대 혼합하지 않는다.
- 서버 시각/서버 상태를 단일 기준으로 사용한다.
- 클라이언트 입력값은 신뢰하지 않고 서버에서 재계산한다.
- 보상 쓰기는 감사 가능한 이벤트 로그를 남긴다.

## 설계 제약
- 기존 사용자 데이터 하위호환을 유지해야 한다.
- 단계적 전환(문서 -> 구현 -> 마이그레이션)으로 릴리즈 리스크를 낮춰야 한다.
- 구현 전에 문서 기준(계약/룰/테스트)을 고정해 추적성을 확보한다.
