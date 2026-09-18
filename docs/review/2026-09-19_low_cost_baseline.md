# 수익 전 운영비 기준과 현재 상태

- 날짜: 2026-09-19
- 요청: 수익이 없는 초기 단계의 운영비를 최대한 줄인다.
- 정책 원문: [제품 기획의 수익 전 구현 기준](../product_features.md#수익-전-구현-기준--2026-09-19)
- 상태: 이 문서는 기획·초기 점검 시점의 기록이다. 이후 [원격 설정/결제 기본 비활성화와 공부 서비스 교체](2026-09-19_local_service_boundaries.md)를 구현했다. 앱의 모든 원격 의존 제거·클라우드 과금 차단은 미완료.

## 실제로 확인한 클라우드 상태

기존 인증을 이용한 `gcloud billing projects describe`와 `firebase functions:list` 읽기 전용 조회 결과다. 결제 계정 식별자·인증 정보는 문서에 저장하지 않는다.

| 프로젝트 | 결제 연결 / billingEnabled | 조회된 배포 함수 |
|---|---|---|
| life-app-dev | 연결됨 / true | onCommunityChallengeWrite, ACTIVE, us-central1 |
| life-app-ed218 (staging) | 연결됨 / true | onCommunityChallengeWrite, ACTIVE, us-central1 |
| life-app-prod-8b6e4 | 연결됨 / true | onCommunityChallengeWrite, ACTIVE, us-central1 |

각 조회에서 함수는 한 개씩 반환됐다. Firestore `challenges/{challengeId}` 쓰기로 실행되는 1세대 함수이며, 반환 설정의 maxInstances는 3000이다. 이는 현재 인스턴스 수·요청 수·청구액이 아니다. 실제 사용량과 청구 내역은 이번에 조회하지 않았다. 모든 Cloud Run·Storage·Scheduler·BigQuery 리소스를 조사한 것도 아니므로 표를 전체 비용 목록으로 보지 않는다.

## 코드에서 확인한 원격 의존

| 위치 | 현재 구현 | 후속 처리 |
|---|---|---|
| `lib/main.dart` | Firebase/Analytics 초기화, RevenueCat provider 구독 | 기본 흐름과 선택적 온라인 기능의 초기화를 분리 |
| `lib/services/remote_config/remote_config_service.dart` | Firestore의 `remote_config/app` 읽기 | 초기 로컬 설정으로도 같은 핵심 흐름 제공. Firebase Remote Config SDK 자체를 사용하는 코드가 아님 |
| `lib/providers/sync_providers.dart` | 로그인 상태에서 동기화, 실패 후 다시 예약 | 자동 동기화를 초기 필수에서 제외하고 명시적 상태·제한된 재시도 설계 |
| `lib/providers/life_buddy_providers.dart` 및 remote service | 원격 인벤토리·보상 경로 | 로컬 캐릭터 반응 유지; 서버 보상 경제·커뮤니티는 초기 핵심에서 분리 |
| `firebase/functions/src/index.ts` | Callable/Firestore 트리거와 주간 집계 정의 | 코드 존재와 배포 상태 구분. 전체 functions 일괄 배포를 신규 비용 없이 안전하다고 가정하지 않음 |
| `.github/workflows/backup-provider-config-health.yml` | 매시간 BigQuery 점검 정의 | 이번 변경에서 cron 제거, 수동 실행만 유지 |
| `tool/ops/setup_firebase_budgets.sh` | 예산 알림 생성 스크립트 | 실행하지 않음. 알림을 지출 차단으로 설명하지 않음 |

Firestore·RevenueCat SDK 호출이 발견됐다는 사실만으로 현재 유료 청구가 발생했다고 판단하지 않는다. 현재 요청 목적은 초기 운영비 최소화이며, 무료 진단 도구까지 일괄 삭제하는 것은 목표가 아니다.

## 이번에 적용한 변경

1. 제품 기획에 초기 로컬 기본 기능, 신규 유료 API/상시 서버 도입 0원 기준, 로컬 AI의 선택적 도입을 기록했다. 전체 하루 비전과 캐릭터는 유지한다.
2. 다음 단계·실행 계획에서 사진/원격 AI를 초기 베타의 전제로 읽지 않도록 정리했다.
3. BigQuery 점검 workflow의 매시간 예약을 제거했다. `workflow_dispatch`는 유지하며 실행 전 쿼리 비용 확인이 필요하다. `dry_run`은 웹훅 발송 억제 옵션이므로 쿼리가 무료라는 뜻이 아니다.

워크플로 변경은 작업 폴더에서 확인했다. 이 작업에서 직접 커밋·푸시를 실행하지 않았으며, 진행 도중 로컬 HEAD가 해당 변경을 포함한 커밋으로 갱신된 것을 확인했다. GitHub 기본 브랜치 반영 여부는 확인하지 않았으므로 원격 예약 실행이 실제 중단됐다고 주장하지 않는다. 원격 함수 삭제·배포·결제 계정 해제·데이터 변경·새 유료 서비스 실행은 하지 않았다.

## 다음 개발 묶음의 종료 조건

- 기본 루틴 선택·타이머·기록·캐릭터 반응이 계정 없이 동작하고, 실제 네트워크 차단에서도 기록이 유지된다.
- 기본 경로에서 원격 설정·동기화·보상 호출이 불필요하게 발생하지 않는다. 선택적 온라인 기능의 상태를 정상 완료로 가장하지 않는다.
- 기존 사용자 데이터·구매 권한 캐시를 보존한다. 로컬 전환을 이유로 유료 권한을 임의 부여하거나 데이터를 삭제하지 않는다.
- 백업에는 포함 범위와 빠지는 항목이 표시된다. 오프라인을 지원한다는 이유로 완전한 백업을 약속하지 않는다.
- 클라우드 리소스는 실제 사용량·의존성·보존 필요성을 확인한 뒤 정리한다. 미출시만을 근거로 일괄 삭제하지 않는다.
- 로컬 기기·에뮬레이터 검증을 먼저 사용하고, Test Lab 등은 무료 할당량과 실행 비용 조건이 확인된 경우에만 실행한다.

## 비용 해석과 근거

Firebase는 무료 Spark와 종량제 Blaze를 구분하며 결제 계정 연결은 Blaze 전환과 연관된다. 무료 할당량이 있어도 초과 사용·다른 리소스 비용이 자동으로 막힌다고 가정하지 않는다. [Firebase 공식 요금제 설명](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans)

예산 알림 자체는 사용량/청구액의 상한이 아니다. 적용 가능한 서비스별 지출 제한과 리소스 정책은 별도 확인 대상이다. [Cloud Billing 예산 안내](https://cloud.google.com/billing/docs/how-to/budgets)

기획의 0원은 신규 상시 유료 서비스 도입 기준이며 전체 사업비가 항상 0원이라는 보장이 아니다. 스토어 계정·실기기·자산 권리·모델 배포·개발/유지보수 시간은 별도 비용으로 관리한다.
