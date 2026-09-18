Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS FBLPromises Runtime Linkage Root-Cause Fix Context

## Why This Exists

- Previous tracks proved that manual `project.pbxproj` patching is not persistent.
- A `use_frameworks!` dynamic forcing strategy failed because `FirebaseAnalytics.xcframework` remains statically linked.
- The baseline `Podfile` still installs successfully, but the simulator app crashes before first frame with `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`.

## Current Working Theory

- The remaining problem is not just a missing embed phase.
- The next step is to find which binary or build setting injects the runtime framework load commands into `Runner.debug.dylib`.
- Once that source is identified, the fix should target the integration policy rather than repeat manual patching.

## Rules

- iOS runtime linkage only.
- One checklist item per turn.
- Update the checklist immediately after each completed item.
- Keep changes narrow and persistent.
- Do not repeat manual `pbxproj` patching as the primary fix path.
- Do not touch Android or UI code in this track.
