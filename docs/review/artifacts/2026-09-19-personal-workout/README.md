# 개인 운동 타이머·수행 기록 검사 증거

- `tests.log`: 관련 자동 검사 98개 최종 통과.
- `analyze.log`: 정적 분석 문제 없음.
- `ios.log`: iOS 18.6 한국어, 알림 권한 창에서 허용한 후 실제 main·저장소·타이머 전체 흐름 통과.
- `ios_personal_workout_timer.png` / `ios_personal_workout_report.png`: 수정 빌드의 실행·보고 목록 캡처.
- `android.log`: API 34 영어, 실제 main·SharedPreferences·Isar·타이머. 전용 빈 QA 앱에 알림/정확한 알람 권한을 부여한 뒤 진행.
- `android_personal_workout_timer.png`: 직접 정한 운동 이름·시간, 일시정지된 실행 화면.
- `android_personal_workout_report.png`: 일부 함 기록을 모름으로 수정한 뒤의 목록. 합성 QA 자료.

실기기 사용, 실제 운동 수행, 실제 코스 정확성을 증명하는 자료는 아니다. 각 검사의 확인 범위는 상위 [리뷰](../../2026-09-19_personal_workout.md)에 기록한다.
