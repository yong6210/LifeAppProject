# Sleep Sound Analysis Privacy Notes

> Status: Legacy implementation notes, reviewed as planning context on 2026-09-18.
> 아래 내용은 기존 녹음 분석 구현 기록이다. 새 기본 수면음 재생의 수집 정책이나 출시 완료 명세가 아니다. 현재 기획은 [수면·기상 기획](strategy/2026-09_lifebuddy_sleep_spec.md)을 따른다. 기본 취침 흐름은 녹음을 요구하지 않고, 진폭 기반 점수를 실제 수면의 질·시간으로 사용하지 않는다. 기존 코드·화면의 정리와 보관/삭제 검증은 남아 있다.

This document describes how the app records and analyzes sleep sounds.

## What Data Is Collected
- Microphone audio while a sleep sound session is active.
- Derived metrics: average amplitude, max amplitude, loud event counts, and a
  simple "restful" score.
- Session timing metadata (start/end, duration).

## Where Processing Happens
- Audio processing and scoring are performed on-device in
  `lib/services/audio/sleep_sound_analyzer.dart`.
- No server-side analysis is required for the current implementation.

## Where Data Is Stored
- The raw recording is saved locally:
  - iOS: application documents directory
  - Other platforms: temporary directory
- The latest summary is stored in
  `sleep_summaries/latest_summary.json` via
  `lib/services/audio/sleep_sound_store.dart`.

## Data Sharing
- The app does not upload sleep sound recordings or summary metrics by default.
- If cloud sync is enabled in the future, this document must be updated.

## Retention & Deletion
- Only the latest summary is persisted.
- Users can delete local data by clearing app data or deleting the recording.
- Add a UI affordance if explicit deletion is required for policy compliance.

## Permissions
- Microphone permission is requested only when starting a sleep sound session.
- The feature does not run in the background unless the user starts it.

## Open Policy Items
- [ ] Confirm whether recordings should be retained or deleted after analysis
- [ ] Add an in-app disclosure explaining on-device processing
- [ ] Update the public privacy policy to include this feature
