import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/backup/backup_provider_catalog.dart';

class BackupProviderConfigAnalytics {
  const BackupProviderConfigAnalytics._();

  static Future<void> logConfigResolved(
    BackupProviderOptionsParseResult result,
  ) {
    return AnalyticsService.logEvent('backup_provider_config_resolved', {
      'status': result.status,
      'used_default': result.usedDefaultOptions,
      'raw_count': result.rawItemCount,
      'applied_count': result.appliedItemCount,
      'invalid_count': result.invalidItemCount,
      'duplicate_count': result.duplicateItemCount,
    });
  }
}
