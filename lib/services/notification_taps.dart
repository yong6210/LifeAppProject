import 'dart:async';

/// Payloads of notifications the user tapped, so screens can react (for
/// example the close-the-day reminder opens the 기록 tab).
abstract final class NotificationTaps {
  static final StreamController<String> _controller =
      StreamController<String>.broadcast();
  static String? _pending;

  /// Taps while the app is running.
  static Stream<String> get stream => _controller.stream;

  /// Records a tap. Kept as pending too, for a tap that launched the app
  /// before any screen was listening.
  static void add(String? payload) {
    if (payload == null || payload.isEmpty) return;
    _pending = payload;
    _controller.add(payload);
  }

  /// The last tap no screen has handled yet, cleared on read.
  static String? takePending() {
    final payload = _pending;
    _pending = null;
    return payload;
  }
}
