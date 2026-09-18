Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS gRPC Modulemap Build Blocker Fix Plan

## Goal

- Restore iOS simulator build by fixing the missing `gRPC-Core.modulemap` path on the non-`use_frameworks!` integration path.

## Scope

- Inspect gRPC header/modulemap generation and all CocoaPods-generated references to it.
- Apply the narrowest persistent fix for the mismatched modulemap path.
- Re-verify `pod install`, simulator build, and launch gate.

## Execution Order

1. Identify the source of the missing `gRPC-Core.modulemap` path.
2. Apply a narrow fix for gRPC header/modulemap generation or include paths.
3. Re-run `pod install` and simulator build.
4. Re-run simulator launch.
5. Sync review/status documents.
6. Close with self-check and expert review.

## Done Criteria

- iOS simulator build no longer fails on `gRPC-Core.modulemap`.
- The next launch check can evaluate the underlying `FBLPromises` runtime state again.
- Review documents reflect the updated blocker state.
