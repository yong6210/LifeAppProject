Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS FBLPromises Runtime Linkage Root-Cause Fix Plan

## Goal

- Restore iOS simulator launch by removing or correctly satisfying the runtime `@rpath/FBLPromises.framework/FBLPromises` dependency that currently crashes the app before first frame.

## Scope

- Inspect the actual Mach-O linkage in the installed app bundle and build outputs.
- Identify which build input injects the dynamic framework load commands into `Runner.debug.dylib`.
- Apply the narrowest persistent iOS integration fix.
- Re-verify `pod install`, build outputs, and simulator launch.

## Execution Order

1. Identify the `FBLPromises` runtime linkage source in the installed bundle and build outputs.
2. Apply a narrow iOS integration change based on the identified source.
3. Re-run `pod install` and verify the resulting linkage state.
4. Re-run iOS simulator launch.
5. Sync findings and status documents.
6. Close with self-check and expert review.

## Done Criteria

- The installed `Runner.app` no longer crashes on missing `FBLPromises.framework`.
- The linkage state is consistent with the final integration strategy.
- Review documents reflect the final result and any remaining blockers.
