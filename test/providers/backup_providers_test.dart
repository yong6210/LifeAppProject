import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/remote_config/remote_config_service.dart';

class _CapturedAnalyticsEvent {
  _CapturedAnalyticsEvent(this.name, this.parameters);

  final String name;
  final Map<String, Object?> parameters;
}

void main() {
  group('backupProviderOptionsProvider analytics', () {
    final captured = <_CapturedAnalyticsEvent>[];

    setUp(() {
      captured.clear();
      AnalyticsService.setTestConsent(const AnalyticsConsent.disabled());
      AnalyticsService.setTestObserver((name, parameters) {
        captured.add(
          _CapturedAnalyticsEvent(name, Map<String, Object?>.from(parameters)),
        );
      });
    });

    tearDown(() {
      AnalyticsService.setTestObserver(null);
    });

    test('logs parsed status when remote config payload is valid', () {
      const snapshot = RemoteConfigSnapshot(
        backupProviderOptionsJson:
            '[{"value":"auto","label_key":"backup_provider_auto"}]',
      );
      final container = ProviderContainer(
        overrides: [
          remoteConfigProvider.overrideWith((ref) => snapshot),
        ],
      );
      addTearDown(container.dispose);

      final options = container.read(backupProviderOptionsProvider);
      expect(options, hasLength(1));
      final event = captured.singleWhere(
        (event) => event.name == 'backup_provider_config_resolved',
      );
      expect(event.parameters['status'], 'parsed');
      expect(event.parameters['used_default'], false);
      expect(event.parameters['raw_count'], 1);
      expect(event.parameters['applied_count'], 1);
      expect(event.parameters['invalid_count'], 0);
      expect(event.parameters['duplicate_count'], 0);
    });

    test('logs invalid_json fallback status when payload is malformed', () {
      const snapshot = RemoteConfigSnapshot(
        backupProviderOptionsJson: '{invalid json',
      );
      final container = ProviderContainer(
        overrides: [
          remoteConfigProvider.overrideWith((ref) => snapshot),
        ],
      );
      addTearDown(container.dispose);

      final options = container.read(backupProviderOptionsProvider);
      expect(options, isNotEmpty);
      final event = captured.singleWhere(
        (event) => event.name == 'backup_provider_config_resolved',
      );
      expect(event.parameters['status'], 'invalid_json');
      expect(event.parameters['used_default'], true);
    });
  });
}
