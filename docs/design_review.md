# UI Design Review

Notes based on current Flutter screen implementations. Validate on-device to
confirm visual outcomes.

## Refactor Snapshot (2026-03-10)
- 스파게티 코드/UI 리팩토링의 후속 단계로, 앱 전반을 `제품형 UI` 기준으로 재정렬했습니다.
- 공통 프리미티브(`page_frame`, `glass_card`, `product_primitives`)를 도입했고,
  empty/error/snackbar/dialog/bottom sheet 문법을 대다수 핵심 화면에 적용했습니다.
- Home/Life Buddy/Timer/Account/Journal/Stats/Cross-domain/Community/Backup/Wearable/Paywall까지
  주요 화면이 같은 시각 언어 안으로 수렴했습니다.
- Legacy `figma_*` 상세 화면도 `state + rendering` 분리와 2색 규칙 정렬이 반영됐습니다.
- 최신 상태 보고서:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
- 초기 스파게티 UI 트랙의 변경 이력/근거:
  - `docs/review/2026-03-04_spaghetti-ui_update_log.md`
  - `docs/review/2026-03-04_spaghetti-ui_checklist.md`

## Cross-Screen Themes
- 기본 방향은 `neutral surface + limited hero emphasis + clear CTA` 입니다.
- 브랜드 색상은 `#3D5A80`, `#98C1D9` 두 개만 사용하고 나머지는 neutral로 정리합니다.
- 그라데이션은 페이지 전체가 아니라 hero/card 한정으로 사용합니다.
- 섹션 헤더, 상태 배지, feedback card, icon badge는 공통 프리미티브를 우선 사용합니다.
- 남은 과제는 “새 문법 정의”보다 “잔여 old-style surface 제거와 밀도 튜닝”입니다.

## Screen Notes
Home (`lib/features/home/home_dashboard.dart`):
- Strong greeting + progress story; consider a clearer "Next action" tile.
- Routine cards use the same secondary action; consider distinct secondaries.

Timer (`lib/features/timer/timer_page.dart`, `lib/features/timer/figma_timer_tab.dart`):
- Busy surface: many controls + nudges. Consider progressive disclosure for
  advanced settings.
- Preset chips use Korean strings; ensure localization and consistent casing.

Workout (`lib/features/workout/workout_navigator_page.dart`,
`lib/features/workout/figma_workout_tab.dart`):
- Visual style differs from Home/Timer; align colors and card radii.
- Emphasize the “current workout step” with a stronger visual anchor.

Sleep (`lib/features/sleep/figma_sleep_tab.dart`,
`lib/features/sleep/sleep_analysis_detail_page.dart`):
- Cosmic theme feels distinct; ensure it still matches app typography scale.
- Sleep analysis detail could use clearer section headers and data grouping.

Stats (`lib/features/stats/stats_page.dart`,
`lib/features/stats/cross_domain_dashboard_page.dart`):
- Two dashboards with different hierarchy; consider merging or aligning layout.
- Chart cards: standardize spacing and caption styles.

Journal (`lib/features/journal/journal_page.dart`):
- Calendar + entries benefit from a stronger empty state and date filter badge.

Community (`lib/features/community/community_challenges_page.dart`):
- Create/join sheets are functional but plain; add visual tiering and summary
  stats on cards.
- Leaderboard cards should surface rank and progress at a glance.

Backup (`lib/features/backup/backup_page.dart`):
- Consider elevating the most recent backup status in a hero card.
- Add quick CTA for “Create backup now” with visible state feedback.

Account (`lib/features/account/account_page.dart`):
- Section density is high; group critical actions into visual blocks.
- Highlight premium status distinctly from general settings.

Paywall (`lib/features/subscription/paywall_page.dart`):
- Package tiles are list-based; consider a grid or segmented layout for plan
  comparison.
- Add a stronger hero section explaining benefits and value proof.

Life Buddy (`lib/features/life_buddy/life_buddy_page.dart`):
- Ensure companion state changes have clear micro-animations and feedback.
- Distinguish quests vs. narrative content with different card styles.

Wearable (`lib/features/wearable/wearable_insights_page.dart`):
- Integrate wearable data with consistent progress visualization patterns.

Schedule (`lib/features/schedule/schedule_page.dart`):
- Clarify primary time slots vs. secondary details with spacing + type weight.

Onboarding (`lib/features/onboarding/onboarding_page.dart`):
- Add a more explicit progress indicator and stronger call-to-action on final
  step.

More (`lib/features/more/more_page.dart`):
- Grid uses 4 columns; consider 3 on smaller phones to improve tap targets.
- Ensure icon color contrast on light backgrounds.
