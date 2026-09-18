Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS gRPC Modulemap Build Blocker Fix Context

## Why This Exists

- The previous iOS runtime linkage track removed `use_frameworks! :linkage => :static` from `ios/Podfile`.
- That change moved CocoaPods-generated link flags from framework-style inputs toward library-style inputs.
- However, the non-`use_frameworks!` path exposed a new earlier blocker: `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` is referenced during build but does not exist.

## Current Working Theory

- CocoaPods now generates gRPC headers under `Pods/Headers/Private/gRPC-Core` and `Pods/Headers/Public/gRPC-Core`.
- Some generated xcconfigs still reference `Pods/Headers/Private/grpc/gRPC-Core.modulemap`.
- The actual generated modulemap exists under `Pods/Target Support Files/gRPC-Core/gRPC-Core.modulemap`, not under the referenced headers path.

## Rules

- Focus only on the iOS gRPC build blocker.
- One checklist item per turn.
- Update the checklist immediately after each completed item.
- Do not change Android or UI code in this track.
- Keep the fix persistent and as narrow as possible.
