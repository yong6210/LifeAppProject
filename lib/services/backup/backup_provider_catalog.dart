import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:life_app/l10n/app_localizations.dart';

@immutable
class BackupProviderOptionsParseResult {
  const BackupProviderOptionsParseResult({
    required this.options,
    required this.status,
    required this.usedDefaultOptions,
    required this.rawItemCount,
    required this.appliedItemCount,
    required this.invalidItemCount,
    required this.duplicateItemCount,
  });

  final List<BackupProviderOption> options;
  final String status;
  final bool usedDefaultOptions;
  final int rawItemCount;
  final int appliedItemCount;
  final int invalidItemCount;
  final int duplicateItemCount;
}

@immutable
class BackupProviderOption {
  const BackupProviderOption({
    required this.value,
    required this.labelKey,
    this.descriptionKey,
  });

  factory BackupProviderOption.fromJson(Map<String, dynamic> raw) {
    final value = raw['value'];
    final labelKey = raw['label_key'] ?? raw['labelKey'];
    final descriptionKey = raw['description_key'] ?? raw['descriptionKey'];
    if (value is! String || value.trim().isEmpty) {
      throw const FormatException('Missing backup provider value');
    }
    if (labelKey is! String || labelKey.trim().isEmpty) {
      throw const FormatException('Missing backup provider label key');
    }
    final normalizedValue = normalizeBackupProviderValue(value);
    final normalizedDescription =
        descriptionKey is String && descriptionKey.trim().isNotEmpty
            ? descriptionKey.trim()
            : null;
    return BackupProviderOption(
      value: normalizedValue,
      labelKey: labelKey.trim(),
      descriptionKey: normalizedDescription,
    );
  }

  final String value;
  final String labelKey;
  final String? descriptionKey;

  String label(AppLocalizations l10n) => l10n.tr(labelKey);

  String? description(AppLocalizations l10n) {
    final key = descriptionKey;
    if (key == null) {
      return null;
    }
    return l10n.tr(key, {'provider': label(l10n)});
  }
}

const defaultBackupProviderOptions = <BackupProviderOption>[
  BackupProviderOption(
    value: 'auto',
    labelKey: 'backup_provider_auto',
    descriptionKey: 'backup_provider_auto_description',
  ),
  BackupProviderOption(
    value: 'Life App Vault',
    labelKey: 'backup_provider_vault',
    descriptionKey: 'backup_provider_vault_description',
  ),
  BackupProviderOption(
    value: 'Google Drive',
    labelKey: 'backup_provider_google_drive',
  ),
  BackupProviderOption(
    value: 'iCloud Drive',
    labelKey: 'backup_provider_icloud_drive',
  ),
  BackupProviderOption(
    value: 'Device-only',
    labelKey: 'backup_provider_device',
    descriptionKey: 'backup_provider_device_description',
  ),
  BackupProviderOption(
    value: 'other',
    labelKey: 'backup_provider_other',
    descriptionKey: 'backup_provider_other_description',
  ),
];

BackupProviderOptionsParseResult parseBackupProviderOptions(String? rawJson) {
  if (rawJson == null || rawJson.trim().isEmpty) {
    return BackupProviderOptionsParseResult(
      options: List<BackupProviderOption>.unmodifiable(
        defaultBackupProviderOptions,
      ),
      status: 'missing',
      usedDefaultOptions: true,
      rawItemCount: 0,
      appliedItemCount: defaultBackupProviderOptions.length,
      invalidItemCount: 0,
      duplicateItemCount: 0,
    );
  }
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is! List) {
      return BackupProviderOptionsParseResult(
        options: List<BackupProviderOption>.unmodifiable(
          defaultBackupProviderOptions,
        ),
        status: 'invalid_shape',
        usedDefaultOptions: true,
        rawItemCount: 0,
        appliedItemCount: defaultBackupProviderOptions.length,
        invalidItemCount: 0,
        duplicateItemCount: 0,
      );
    }
    final parsed = <BackupProviderOption>[];
    final seen = <String>{};
    var invalidCount = 0;
    var duplicateCount = 0;
    for (final item in decoded) {
      if (item is! Map) {
        invalidCount += 1;
        continue;
      }
      BackupProviderOption option;
      try {
        option = BackupProviderOption.fromJson(
          Map<String, dynamic>.from(item),
        );
      } catch (_) {
        invalidCount += 1;
        continue;
      }
      if (seen.add(option.value)) {
        parsed.add(option);
      } else {
        duplicateCount += 1;
      }
    }
    if (parsed.isEmpty) {
      return BackupProviderOptionsParseResult(
        options: List<BackupProviderOption>.unmodifiable(
          defaultBackupProviderOptions,
        ),
        status: 'no_valid_rows',
        usedDefaultOptions: true,
        rawItemCount: decoded.length,
        appliedItemCount: defaultBackupProviderOptions.length,
        invalidItemCount: invalidCount,
        duplicateItemCount: duplicateCount,
      );
    }
    return BackupProviderOptionsParseResult(
      options: List<BackupProviderOption>.unmodifiable(parsed),
      status: invalidCount > 0 || duplicateCount > 0
          ? 'parsed_with_drops'
          : 'parsed',
      usedDefaultOptions: false,
      rawItemCount: decoded.length,
      appliedItemCount: parsed.length,
      invalidItemCount: invalidCount,
      duplicateItemCount: duplicateCount,
    );
  } catch (_) {
    return BackupProviderOptionsParseResult(
      options: List<BackupProviderOption>.unmodifiable(
        defaultBackupProviderOptions,
      ),
      status: 'invalid_json',
      usedDefaultOptions: true,
      rawItemCount: 0,
      appliedItemCount: defaultBackupProviderOptions.length,
      invalidItemCount: 0,
      duplicateItemCount: 0,
    );
  }
}

List<BackupProviderOption> backupProviderOptionsFromJson(String? rawJson) {
  return parseBackupProviderOptions(rawJson).options;
}

String normalizeBackupProviderValue(String rawValue) {
  final raw = rawValue.trim();
  return switch (raw) {
    '자동' || 'Auto' => 'auto',
    '기타' || 'Dropbox' || 'OneDrive' => 'other',
    'Device-only export' => 'Device-only',
    _ => raw,
  };
}

String resolveBackupProviderSelection(
  String rawValue, {
  required List<BackupProviderOption> options,
}) {
  final normalized = normalizeBackupProviderValue(rawValue);
  for (final option in options) {
    if (option.value == normalized) {
      return normalized;
    }
  }
  if (options.isNotEmpty) {
    return options.first.value;
  }
  return normalized;
}

String? backupProviderLabelKeyForValue(
  String rawValue, {
  List<BackupProviderOption>? options,
}) {
  final normalized = normalizeBackupProviderValue(rawValue);
  final candidates = options == null || options.isEmpty
      ? defaultBackupProviderOptions
      : options;
  for (final option in candidates) {
    if (option.value == normalized) {
      return option.labelKey;
    }
  }
  return null;
}

String displayBackupProviderLabel(
  AppLocalizations l10n,
  String rawValue, {
  List<BackupProviderOption>? options,
}) {
  final key = backupProviderLabelKeyForValue(rawValue, options: options);
  if (key == null) {
    return rawValue;
  }
  return l10n.tr(key);
}
