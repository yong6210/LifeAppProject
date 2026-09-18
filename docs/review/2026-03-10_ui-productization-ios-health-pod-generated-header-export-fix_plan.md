Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Health Pod Generated Header Export Fix Plan

## 목표

- iOS simulator build를 막는 `health/health-Swift.h file not found` compile blocker를 해소한다.
- `health` pod의 generated Swift Objective-C header가 현재 build 방식에서 왜 노출되지 않는지 확인하고, 가장 좁은 수정으로 build gate를 다음 단계까지 진행시킨다.

## 실행 설계

1. `health-13.1.4` plugin 소스와 podspec, `Pods.xcodeproj`의 `health` target build settings를 대조해 generated header 누락 source를 확정한다.
2. 수정 범위를 `health` plugin의 import path 또는 generated header visibility 문제로 제한한다.
3. 가능하면 project-local override 없이, 가장 좁고 재현 가능한 수정만 적용한다.
4. 수정 후 `pod install -> generated header 존재 상태 확인 -> flutter build ios --debug --simulator` 순서로 재검증한다.
5. build가 통과하면 그 다음에만 launch gate와 baseline `FBLPromises` fallback blocker를 다시 판정한다.

## 완료 기준

- `Lexical or Preprocessor Issue: 'health/health-Swift.h' file not found`가 사라진다.
- iOS simulator build가 compile 단계를 넘어 다음 blocker까지 진행한다.

## 제외 범위

- Android 변경
- UI 수정
- broad CocoaPods integration 재설계
- `FBLPromises` runtime 문제 직접 수정
