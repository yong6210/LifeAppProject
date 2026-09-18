import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/backup/backup_provider_catalog.dart';

void main() {
  group('backupProviderOptionsFromJson', () {
    test('falls back to defaults when input is empty', () {
      final options = backupProviderOptionsFromJson(null);
      expect(options, hasLength(defaultBackupProviderOptions.length));
      expect(options.first.value, 'auto');
    });

    test('parses options, normalizes aliases, and removes duplicates', () {
      const rawJson = '''
[
  {"value":"Auto","label_key":"backup_provider_auto"},
  {"value":"Google Drive","label_key":"backup_provider_google_drive"},
  {"value":"자동","label_key":"backup_provider_auto"}
]
''';
      final options = backupProviderOptionsFromJson(rawJson);
      expect(options.map((option) => option.value), ['auto', 'Google Drive']);
    });

    test('ignores invalid rows and keeps valid rows', () {
      const rawJson = '''
[
  {"value":"other","label_key":"backup_provider_other"},
  {"value":"","label_key":"missing_value"},
  {"value":"Device-only"}
]
''';
      final options = backupProviderOptionsFromJson(rawJson);
      expect(options, hasLength(1));
      expect(options.single.value, 'other');
      expect(options.single.labelKey, 'backup_provider_other');
    });
  });

  group('parseBackupProviderOptions', () {
    test('returns parsed_with_drops when duplicates or invalid rows exist', () {
      const rawJson = '''
[
  {"value":"auto","label_key":"backup_provider_auto"},
  {"value":"auto","label_key":"backup_provider_auto"},
  {"value":"", "label_key":"missing"}
]
''';
      final result = parseBackupProviderOptions(rawJson);
      expect(result.status, 'parsed_with_drops');
      expect(result.usedDefaultOptions, isFalse);
      expect(result.rawItemCount, 3);
      expect(result.appliedItemCount, 1);
      expect(result.invalidItemCount, 1);
      expect(result.duplicateItemCount, 1);
    });

    test('returns invalid_json status when payload is malformed', () {
      final result = parseBackupProviderOptions('{bad json');
      expect(result.status, 'invalid_json');
      expect(result.usedDefaultOptions, isTrue);
      expect(result.appliedItemCount, defaultBackupProviderOptions.length);
    });
  });

  group('provider value helpers', () {
    test('normalizes legacy values', () {
      expect(normalizeBackupProviderValue('Auto'), 'auto');
      expect(normalizeBackupProviderValue('자동'), 'auto');
      expect(normalizeBackupProviderValue('OneDrive'), 'other');
      expect(normalizeBackupProviderValue('Device-only export'), 'Device-only');
    });

    test('resolves group selection with safe fallback', () {
      final options = <BackupProviderOption>[
        const BackupProviderOption(
            value: 'auto', labelKey: 'backup_provider_auto'),
        const BackupProviderOption(
            value: 'other', labelKey: 'backup_provider_other'),
      ];
      expect(
        resolveBackupProviderSelection('Google Drive', options: options),
        'auto',
      );
      expect(resolveBackupProviderSelection('Auto', options: options), 'auto');
    });

    test('finds label key from normalized value', () {
      final options = <BackupProviderOption>[
        const BackupProviderOption(
            value: 'auto', labelKey: 'backup_provider_auto'),
        const BackupProviderOption(
            value: 'other', labelKey: 'backup_provider_other'),
      ];
      expect(
        backupProviderLabelKeyForValue('자동', options: options),
        'backup_provider_auto',
      );
      expect(
        backupProviderLabelKeyForValue('Dropbox', options: options),
        'backup_provider_other',
      );
      expect(
          backupProviderLabelKeyForValue('Unknown', options: options), isNull);
    });
  });
}
